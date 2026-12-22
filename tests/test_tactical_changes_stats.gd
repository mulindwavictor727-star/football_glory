extends GutTest

const TEST_MATCH_SCREEN_SCENE: PackedScene = preload("res://scenes/match_screen.tscn")


func _build_registry() -> DataRegistry:
	var registry: DataRegistry = DataRegistry.new()
	var res: LoadResultData = registry.load_all("res://data")
	assert_true(res.errors.is_empty())
	return registry


func _build_config(
	registry: DataRegistry, seed_val: int = 101, half_sec: float = 90.0
) -> MatchConfigData:
	var clubs: Array[ClubData] = registry.list_clubs()
	var home_club: ClubData = clubs[0]
	var away_club: ClubData = clubs[1]
	var home_setup: TacticalSetupData = null
	var away_setup: TacticalSetupData = null
	for tactic: TacticalSetupData in registry.tactics.values():
		if tactic.club_id == home_club.id and home_setup == null:
			home_setup = tactic
		elif tactic.club_id == away_club.id and away_setup == null:
			away_setup = tactic
	var tuning: MatchTuningData = registry.get_tuning().clone()
	tuning.half_duration_sec = half_sec
	var result: MatchConfigResultData = MatchConfigBuilder.new().build(
		home_club,
		home_setup,
		away_club,
		away_setup,
		tuning,
		seed_val,
		registry.get_formation(home_setup.formation_id),
		registry.get_formation(away_setup.formation_id)
	)
	assert_true(result.errors.is_empty())
	return result.config


# covers: AC-2
func test_tactical_change_validation_and_live_update() -> void:
	var registry: DataRegistry = _build_registry()
	var config: MatchConfigData = _build_config(registry, 42)
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())
	runner.start_match(config)

	var invalid_cmd: TacticalChangeCommand = TacticalChangeCommand.new()
	invalid_cmd.team_id = "invalid"
	invalid_cmd.new_setup = runner.get_active_setup("home")
	assert_false(runner.apply_tactical_change(invalid_cmd).is_empty())

	var swapped_cmd: TacticalChangeCommand = TacticalChangeCommand.new()
	swapped_cmd.team_id = "home"
	swapped_cmd.new_setup = runner.get_active_setup("home")
	swapped_cmd.new_setup.slots[1].player_id = swapped_cmd.new_setup.bench_player_ids[0]
	assert_false(runner.apply_tactical_change(swapped_cmd).is_empty())

	var valid_cmd: TacticalChangeCommand = TacticalChangeCommand.new()
	valid_cmd.team_id = "home"
	valid_cmd.new_setup = runner.get_active_setup("home")
	valid_cmd.new_setup.mentality = 5
	valid_cmd.new_setup.pressing_intensity = 5
	var alt_formation: FormationData = null
	for f: FormationData in registry.formations.values():
		if f.id != valid_cmd.new_setup.formation_id:
			alt_formation = f
			break
	if alt_formation != null:
		valid_cmd.new_setup.formation_id = alt_formation.id
	var errors: Array[String] = runner.apply_tactical_change(valid_cmd, alt_formation)
	assert_true(errors.is_empty())
	var active: TacticalSetupData = runner.get_active_setup("home")
	assert_eq(active.mentality, 5)
	assert_eq(active.pressing_intensity, 5)
	if alt_formation != null:
		assert_eq(active.formation_id, alt_formation.id)


# covers: AC-2, AC-3
func test_substitution_validation_and_stoppage_execution() -> void:
	var registry: DataRegistry = _build_registry()
	var config: MatchConfigData = _build_config(registry, 77, 15.0)
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())
	var sub_events: Array[MatchEventData] = []
	runner.event_emitted.connect(
		func(ev: MatchEventData) -> void:
			if ev.event_type == "substitution":
				sub_events.append(ev)
	)
	runner.start_match(config)
	var setup: TacticalSetupData = runner.get_active_setup("home")

	var bad_sub: SubstitutionCommand = SubstitutionCommand.new()
	bad_sub.team_id = "home"
	bad_sub.out_player_id = setup.slots[1].player_id
	bad_sub.in_player_id = setup.slots[2].player_id
	assert_false(runner.queue_substitution(bad_sub).is_empty())

	for i: int in range(1, 6):
		var cmd: SubstitutionCommand = SubstitutionCommand.new()
		cmd.team_id = "home"
		cmd.out_player_id = setup.slots[i].player_id
		cmd.in_player_id = setup.bench_player_ids[i - 1]
		assert_true(runner.queue_substitution(cmd).is_empty())

	var sixth_cmd: SubstitutionCommand = SubstitutionCommand.new()
	sixth_cmd.team_id = "home"
	sixth_cmd.out_player_id = setup.slots[6].player_id
	sixth_cmd.in_player_id = setup.bench_player_ids[5]
	assert_false(runner.queue_substitution(sixth_cmd).is_empty())

	assert_true(runner.cancel_pending_substitution("home", setup.slots[5].player_id))
	assert_eq(runner.get_match_state().pending_subs.size(), 4)

	for _tick: int in range(520):
		runner.step_tick()
		if runner.get_match_state().phase == "half_time":
			break

	var state: MatchStateData = runner.get_match_state()
	assert_eq(state.subs_used_home, 4)
	assert_eq(sub_events.size(), 4)
	assert_true(state.pending_subs.is_empty())
	var active_after: TacticalSetupData = runner.get_active_setup("home")
	assert_eq(active_after.slots[1].player_id, setup.bench_player_ids[0])
	for player: PlayerMatchData in state.players:
		if player.player_id == setup.bench_player_ids[0]:
			assert_almost_eq(player.stamina, 100.0, 0.01)


# covers: AC-3
func test_halftime_queued_sub_executes_on_resume_and_fulltime_drops_pending() -> void:
	var registry: DataRegistry = _build_registry()
	var config: MatchConfigData = _build_config(registry, 88, 10.0)
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())
	var sub_events: Array[MatchEventData] = []
	runner.event_emitted.connect(
		func(ev: MatchEventData) -> void:
			if ev.event_type == "substitution":
				sub_events.append(ev)
	)
	runner.start_match(config)
	for _tick: int in range(360):
		runner.step_tick()
		if runner.get_match_state().phase == "half_time":
			break
	assert_eq(runner.get_match_state().phase, "half_time")

	var setup: TacticalSetupData = runner.get_active_setup("home")
	var ht_sub: SubstitutionCommand = SubstitutionCommand.new()
	ht_sub.team_id = "home"
	ht_sub.out_player_id = setup.slots[1].player_id
	ht_sub.in_player_id = setup.bench_player_ids[0]
	assert_true(runner.queue_substitution(ht_sub).is_empty())
	assert_true(runner.resume_from_halftime())
	assert_eq(runner.get_match_state().subs_used_home, 1)
	assert_eq(sub_events.size(), 1)

	for _tick: int in range(600):
		runner.step_tick()
		if runner.get_match_state().phase == "second_half":
			break
	assert_eq(runner.get_match_state().phase, "second_half")
	runner.get_match_state().clock_seconds = config.tuning.half_duration_sec - (1.0 / 60.0)
	var ft_sub: SubstitutionCommand = SubstitutionCommand.new()
	ft_sub.team_id = "home"
	ft_sub.out_player_id = setup.slots[2].player_id
	ft_sub.in_player_id = setup.bench_player_ids[1]
	assert_true(runner.queue_substitution(ft_sub).is_empty())
	assert_eq(runner.get_match_state().pending_subs.size(), 1)
	runner.step_tick()
	assert_eq(runner.get_match_state().phase, "full_time")
	assert_true(runner.get_match_state().pending_subs.is_empty())
	assert_eq(runner.get_match_state().subs_used_home, 1)
	assert_false(runner.queue_substitution(ft_sub).is_empty())


# covers: AC-4
func test_away_ai_fatigue_substitution_after_minute_60() -> void:
	var registry: DataRegistry = _build_registry()
	var config: MatchConfigData = _build_config(registry, 99, 30.0)
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())
	runner.start_match(config)
	for _tick: int in range(1300):
		runner.step_tick()
		var cur: MatchStateData = runner.get_match_state()
		if cur.phase == "half_time":
			runner.resume_from_halftime()
		elif cur.phase == "second_half":
			var ratio: float = (
				(float(cur.half_number - 1) * config.tuning.half_duration_sec + cur.clock_seconds)
				/ (config.tuning.half_duration_sec * 2.0)
			)
			if ratio >= config.tuning.ai_sub_minute_ratio:
				break
	var state: MatchStateData = runner.get_match_state()
	assert_eq(state.phase, "second_half")
	for player: PlayerMatchData in state.players:
		if player.team_id == config.away_club_id and player.role_group != "GK":
			player.stamina = 25.0
			break
	# Step up to 3 ticks so a 10 Hz AI tick fires and queues the fatigue sub.
	for _tick: int in range(6):
		runner.step_tick()
		if not runner.get_match_state().pending_subs.is_empty():
			break
	var away_pending: int = 0
	for sub: SubstitutionCommand in runner.get_match_state().pending_subs:
		if sub != null and sub.team_id == "away":
			away_pending += 1
	assert_eq(away_pending, 1, "Away AI must queue a fatigue sub after minute 60")
	# Force a ball touchline exit so the queued substitution executes at a stoppage.
	var ball: BallSnapshotData = runner.get_match_state().ball
	ball.owner_player_id = ""
	ball.position = Vector2(config.tuning.pitch_width_m + 0.5, config.tuning.pitch_length_m * 0.5)
	ball.velocity = Vector2(8.0, 0.0)
	for _tick: int in range(10):
		runner.step_tick()
		if runner.get_match_state().subs_used_away >= 1:
			break
	assert_gte(runner.get_match_state().subs_used_away, 1)
	assert_lte(runner.get_match_state().subs_used_away, 5)


# covers: AC-5, AC-6
func test_per_player_stats_ratings_and_report_round_trip() -> void:
	var registry: DataRegistry = _build_registry()
	var config: MatchConfigData = _build_config(registry, 123, 30.0)
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())
	var ready_reports: Array[MatchReportData] = []
	runner.match_report_ready.connect(func(r: MatchReportData) -> void: ready_reports.append(r))
	runner.start_match(config)
	for _tick: int in range(2000):
		runner.step_tick()
		if runner.get_match_state().phase == "half_time":
			runner.resume_from_halftime()
		elif runner.get_match_state().phase == "full_time":
			break
	assert_eq(runner.get_match_state().phase, "full_time")
	assert_eq(ready_reports.size(), 1)
	var report: MatchReportData = ready_reports[0]
	assert_eq(report.player_ratings.size(), 22)
	for summary: PlayerMatchSummaryData in report.player_ratings:
		assert_gte(summary.passes_attempted, summary.passes_completed)
		assert_lte(summary.shots_on_target, summary.shots)
		assert_gt(summary.minutes_played, 0.0)
		assert_gte(summary.rating, 1.0)
		assert_lte(summary.rating, 10.0)

	var temp_root: String = "user://test_reports_%d" % Time.get_ticks_usec()
	var repo: SaveRepository = SaveRepository.new()
	repo.init(temp_root)
	var save_res: SaveResultData = repo.save_match_report(report)
	assert_true(save_res.ok)
	var list_res: LoadResultData = repo.list_match_reports()
	assert_true(list_res.errors.is_empty())
	assert_eq(list_res.items.size(), 1)
	var loaded: MatchReportData = list_res.items[0] as MatchReportData
	assert_eq(loaded.match_id, report.match_id)
	assert_eq(loaded.player_ratings.size(), 22)


# covers: AC-1, AC-6
func test_match_screen_drawer_pause_cancel_apply_and_save_report_guard() -> void:
	var screen: MatchScreen = TEST_MATCH_SCREEN_SCENE.instantiate() as MatchScreen
	screen.save_root_dir = "user://test_screen_reports_%d" % Time.get_ticks_usec()
	add_child_autofree(screen)
	await get_tree().process_frame

	assert_eq(screen._back_button.text, "Squad")
	screen._set_speed_index(2)
	screen._open_drawer("tactics")
	assert_true(screen._drawer.visible)
	assert_eq(screen._current_speed_index, 0)
	assert_true(screen._pause_button.disabled)

	var before_mentality: int = screen._match_runner.get_active_setup("home").mentality
	screen._drawer._on_slider_pressed("mentality", 5 if before_mentality != 5 else 1)
	screen._close_drawer()
	assert_false(screen._drawer.visible)
	assert_eq(screen._current_speed_index, 2)
	assert_eq(screen._match_runner.get_active_setup("home").mentality, before_mentality)

	screen._open_drawer("tactics")
	screen._drawer._on_slider_pressed("mentality", 5 if before_mentality != 5 else 1)
	screen._drawer._on_apply_pressed()
	assert_false(screen._drawer.visible)
	assert_eq(
		screen._match_runner.get_active_setup("home").mentality, 5 if before_mentality != 5 else 1
	)

	screen._on_save_report_pressed()
	assert_true(screen._save_report_button.disabled)
	assert_eq(screen._save_report_button.text, "Saved")
	await get_tree().process_frame


# covers: AC-7
func test_determinism_with_live_tactical_change_and_substitution() -> void:
	var registry: DataRegistry = _build_registry()
	var results: Array[MatchReportData] = []
	for _run: int in range(2):
		var config: MatchConfigData = _build_config(registry, 555, 25.0)
		var runner: MatchRunner = add_child_autofree(MatchRunner.new())
		runner.start_match(config)
		for tick: int in range(1600):
			runner.step_tick()
			if tick == 120:
				var cmd: TacticalChangeCommand = TacticalChangeCommand.new()
				cmd.team_id = "home"
				cmd.new_setup = runner.get_active_setup("home")
				cmd.new_setup.mentality = 5
				runner.apply_tactical_change(cmd)
				var sub: SubstitutionCommand = SubstitutionCommand.new()
				sub.team_id = "home"
				sub.out_player_id = cmd.new_setup.slots[1].player_id
				sub.in_player_id = cmd.new_setup.bench_player_ids[0]
				runner.queue_substitution(sub)
			if runner.get_match_state().phase == "half_time":
				runner.resume_from_halftime()
			elif runner.get_match_state().phase == "full_time":
				break
		results.append(runner.build_match_report())

	assert_eq(results[0].home_score, results[1].home_score)
	assert_eq(results[0].away_score, results[1].away_score)
	assert_eq(results[0].home_stats.passes, results[1].home_stats.passes)
	assert_eq(results[0].player_ratings.size(), results[1].player_ratings.size())
	for i: int in range(results[0].player_ratings.size()):
		assert_almost_eq(
			results[0].player_ratings[i].rating, results[1].player_ratings[i].rating, 0.0001
		)


# covers: AC-2
func test_tactical_change_errors_on_bad_formation_or_full_time() -> void:
	var registry: DataRegistry = _build_registry()
	var config: MatchConfigData = _build_config(registry, 212, 10.0)
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())
	runner.start_match(config)

	assert_false(runner.apply_tactical_change(null).is_empty())

	var empty_team: TacticalChangeCommand = TacticalChangeCommand.new()
	empty_team.team_id = ""
	empty_team.new_setup = runner.get_active_setup("home")
	assert_false(runner.apply_tactical_change(empty_team).is_empty())

	var mismatch_cmd: TacticalChangeCommand = TacticalChangeCommand.new()
	mismatch_cmd.team_id = "home"
	mismatch_cmd.new_setup = runner.get_active_setup("home")
	var wrong_form: FormationData = FormationData.new()
	wrong_form.id = "wrong_formation_id"
	assert_false(runner.apply_tactical_change(mismatch_cmd, wrong_form).is_empty())

	var short_form: FormationData = registry.get_formation(mismatch_cmd.new_setup.formation_id)
	var short_copy: FormationData = short_form.clone()
	short_copy.slots.remove_at(short_copy.slots.size() - 1)
	assert_false(runner.apply_tactical_change(mismatch_cmd, short_copy).is_empty())

	var slot1_id: String = mismatch_cmd.new_setup.slots[1].player_id
	var old_anchor: Vector2 = runner._engine._brains[slot1_id].anchor_position
	var custom_cmd: TacticalChangeCommand = TacticalChangeCommand.new()
	custom_cmd.team_id = "home"
	custom_cmd.new_setup = runner.get_active_setup("home")
	custom_cmd.new_setup.slots[1].has_custom_anchor = true
	custom_cmd.new_setup.slots[1].custom_anchor = Vector2(0.18, 0.72)
	assert_true(runner.apply_tactical_change(custom_cmd).is_empty())
	var new_anchor: Vector2 = runner._engine._brains[slot1_id].anchor_position
	assert_ne(new_anchor, old_anchor)

	runner.get_match_state().phase = "full_time"
	assert_false(runner.apply_tactical_change(custom_cmd).is_empty())


# covers: AC-2, AC-3
func test_substitution_errors_for_duplicate_pending_and_references_rewritten() -> void:
	var registry: DataRegistry = _build_registry()
	var config: MatchConfigData = _build_config(registry, 313, 20.0)
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())
	runner.start_match(config)
	var setup: TacticalSetupData = runner.get_active_setup("home")

	var first: SubstitutionCommand = SubstitutionCommand.new()
	first.team_id = "home"
	first.out_player_id = setup.slots[1].player_id
	first.in_player_id = setup.bench_player_ids[0]
	assert_true(runner.queue_substitution(first).is_empty())

	var dup_out: SubstitutionCommand = SubstitutionCommand.new()
	dup_out.team_id = "home"
	dup_out.out_player_id = setup.slots[1].player_id
	dup_out.in_player_id = setup.bench_player_ids[1]
	assert_false(runner.queue_substitution(dup_out).is_empty())

	var dup_in: SubstitutionCommand = SubstitutionCommand.new()
	dup_in.team_id = "home"
	dup_in.out_player_id = setup.slots[2].player_id
	dup_in.in_player_id = setup.bench_player_ids[0]
	assert_false(runner.queue_substitution(dup_in).is_empty())

	assert_false(runner.cancel_pending_substitution("home", "nonexistent_player"))

	var state: MatchStateData = runner.get_match_state()
	state.ball.owner_player_id = first.out_player_id
	state.ball.last_touch_player_id = first.out_player_id
	state.set_piece.taker_player_id = first.out_player_id
	var events: Array[MatchEventData] = []
	runner._engine._execute_pending_substitutions(events)
	assert_eq(events.size(), 1)
	assert_eq(events[0].event_type, "substitution")
	assert_eq(events[0].primary_player_id, first.in_player_id)
	assert_eq(events[0].secondary_player_id, first.out_player_id)
	assert_eq(state.ball.owner_player_id, first.in_player_id)
	assert_eq(state.ball.last_touch_player_id, first.in_player_id)
	assert_eq(state.set_piece.taker_player_id, first.in_player_id)
	assert_false(runner.cancel_pending_substitution("home", first.out_player_id))
	assert_false(runner.get_active_setup("home").bench_player_ids.has(first.out_player_id))


# covers: AC-4
func test_away_ai_fatigue_sub_tie_break_and_five_sub_cap() -> void:
	var registry: DataRegistry = _build_registry()
	var config: MatchConfigData = _build_config(registry, 777, 30.0)
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())
	runner.start_match(config)
	var state: MatchStateData = runner.get_match_state()
	state.phase = "second_half"
	runner._engine._flow._half_number = 2
	state.half_number = 2
	state.clock_seconds = 15.0

	var first_out: PlayerMatchData = null
	var second_out: PlayerMatchData = null
	for player: PlayerMatchData in state.players:
		if player.team_id == config.away_club_id and player.role_group != "GK":
			player.stamina = 20.0
			if first_out == null:
				first_out = player
			elif second_out == null:
				second_out = player

	runner._engine._maybe_queue_away_fatigue_sub()
	assert_eq(state.pending_subs.size(), 1)
	assert_eq(state.pending_subs[0].out_player_id, first_out.player_id)
	var in_roster: PlayerData = runner._engine._find_roster_player(
		state.pending_subs[0].in_player_id
	)
	assert_not_null(in_roster)
	assert_ne(in_roster.natural_position, "GK")

	# Cap prevents queuing once used + pending reaches max_substitutions.
	state.subs_used_away = config.tuning.max_substitutions - 1
	runner._engine._maybe_queue_away_fatigue_sub()
	assert_eq(state.pending_subs.size(), 1)


# covers: AC-5
func test_stats_tracker_assist_chain_clears_self_pass_and_rating_bounds() -> void:
	var registry: DataRegistry = _build_registry()
	var config: MatchConfigData = _build_config(registry, 444, 60.0)
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())
	runner.start_match(config)
	var tracker: MatchStatsTracker = runner._engine._stats_tracker
	var state: MatchStateData = runner.get_match_state()

	var away_gk: PlayerMatchData = null
	var home_p1: PlayerMatchData = null
	var home_p2: PlayerMatchData = null
	for player: PlayerMatchData in state.players:
		if player.team_id == config.home_club_id and player.role_group != "GK":
			if home_p1 == null:
				home_p1 = player
			elif home_p2 == null:
				home_p2 = player
		elif player.team_id == config.away_club_id and player.role_group == "GK":
			away_gk = player

	tracker.record_pass_completed(home_p1.player_id, home_p1.player_id, config.home_club_id)
	tracker.record_pass_completed(home_p1.player_id, home_p2.player_id, config.home_club_id)
	tracker.record_goal(config.home_club_id, home_p2.player_id, state.players)

	tracker.record_pass_completed(home_p1.player_id, home_p2.player_id, config.home_club_id)
	tracker.record_tackle(away_gk.player_id)
	tracker.record_goal(config.home_club_id, home_p2.player_id, state.players)

	tracker.record_pass_completed(home_p1.player_id, home_p2.player_id, config.home_club_id)
	tracker.record_save(away_gk.player_id)
	tracker.record_goal(config.home_club_id, home_p2.player_id, state.players)

	for _i: int in range(25):
		tracker.record_goal(config.home_club_id, home_p2.player_id, state.players)

	tracker.update_ratings(state)
	var p1_sum: PlayerMatchSummaryData = tracker._summaries_by_id[home_p1.player_id]
	var p2_sum: PlayerMatchSummaryData = tracker._summaries_by_id[home_p2.player_id]
	var agk_sum: PlayerMatchSummaryData = tracker._summaries_by_id[away_gk.player_id]
	assert_eq(p1_sum.passes_completed, 3)
	assert_eq(p1_sum.assists, 1)
	assert_almost_eq(p2_sum.rating, 10.0, 0.0001)
	assert_almost_eq(agk_sum.rating, 1.0, 0.0001)

	state.phase = "half_time"
	tracker.accumulate_minutes(state, 60.0, 10.0)
	assert_almost_eq(p1_sum.minutes_played, 0.0, 0.0001)
	state.phase = "corner"
	tracker.accumulate_minutes(state, 60.0, 12.0)
	assert_almost_eq(p1_sum.minutes_played, 9.0, 0.0001)


# covers: AC-1, AC-6
func test_drawer_hotkeys_flags_gk_lock_halftime_overlay_and_report_validation() -> void:
	var screen: MatchScreen = TEST_MATCH_SCREEN_SCENE.instantiate() as MatchScreen
	screen.save_root_dir = "user://test_drawer_gaps_%d" % Time.get_ticks_usec()
	add_child_autofree(screen)
	await get_tree().process_frame

	screen._set_speed_index(3)
	screen._stats_chip_button.pressed.emit()
	assert_true(screen._drawer.visible)
	assert_eq(screen._drawer.get_active_tab(), "stats")
	assert_eq(screen._current_speed_index, 0)

	var pause_ev: InputEventAction = InputEventAction.new()
	pause_ev.action = "match_toggle_pause"
	pause_ev.pressed = true
	screen._unhandled_input(pause_ev)
	assert_eq(screen._current_speed_index, 0)

	var speed_ev: InputEventAction = InputEventAction.new()
	speed_ev.action = "match_speed_2"
	speed_ev.pressed = true
	screen._unhandled_input(speed_ev)
	assert_eq(screen._current_speed_index, 0)

	screen._drawer.open_tab("tactics")
	var slot0_before: bool = screen._drawer._draft_setup.slots[0].has_custom_anchor
	screen._drawer._on_pitch_anchor_changed(0, Vector2(0.5, 0.5))
	assert_eq(screen._drawer._draft_setup.slots[0].has_custom_anchor, slot0_before)

	screen._drawer._on_pitch_slot_selected(1)
	screen._drawer._draft_setup.slots[1].stay_back = false
	screen._drawer._draft_setup.slots[1].get_forward = false
	screen._drawer._on_flag_pressed("stay_back")
	assert_true(screen._drawer._draft_setup.slots[1].stay_back)
	screen._drawer._on_flag_pressed("get_forward")
	assert_true(screen._drawer._draft_setup.slots[1].get_forward)
	assert_false(screen._drawer._draft_setup.slots[1].stay_back)

	screen._drawer._draft_setup.mentality = 99
	screen._drawer._on_apply_pressed()
	assert_true(screen._drawer.visible)
	assert_false(screen._drawer._tactics_error_label.text.is_empty())

	screen._drawer._cancel_button.pressed.emit()
	assert_false(screen._drawer.visible)
	assert_eq(screen._current_speed_index, 3)

	var corner_ev: MatchEventData = MatchEventData.new()
	corner_ev.event_type = "corner"
	corner_ev.team_id = screen._config.home_club_id
	screen._on_event_emitted(corner_ev)
	assert_eq(int(screen._set_piece_counts.get("home_corner", 0)), 1)
	screen._launch_config(screen._config)
	assert_true(screen._set_piece_counts.is_empty())

	screen._match_runner.get_match_state().phase = "half_time"
	screen._update_overlays(screen._match_runner.get_match_state())
	screen._halftime_tactics_button.pressed.emit()
	assert_true(screen._drawer.visible)
	assert_true(screen._halftime_overlay.visible)
	screen._close_drawer()

	assert_eq(screen._match_runner.build_match_report().played_at_utc, "")
	var bad_cfg: MatchConfigData = screen._config
	bad_cfg.match_id = "../bad/id"
	screen._launch_config(bad_cfg)
	screen._save_report_button.pressed.emit()
	assert_false(screen._save_report_button.disabled)
	assert_false(screen._save_report_status.text.is_empty())
	await get_tree().process_frame


# covers: AC-1, AC-3
func test_drawer_subs_same_frame_rows_and_fulltime_button_lock() -> void:
	var screen: MatchScreen = TEST_MATCH_SCREEN_SCENE.instantiate() as MatchScreen
	add_child_autofree(screen)
	await get_tree().process_frame

	screen._open_drawer("subs")
	var on_pitch_btns: Array[Node] = screen._drawer._on_pitch_box.get_children()
	var bench_btns: Array[Node] = screen._drawer._bench_box.get_children()
	assert_eq(on_pitch_btns.size(), 11, "Subs tab should show 11 on pitch players immediately")

	(on_pitch_btns[1] as ActionButton).pressed.emit()
	(bench_btns[0] as ActionButton).pressed.emit()
	screen._drawer._queue_sub_button.pressed.emit()
	assert_eq(
		screen._drawer._pending_subs_box.get_child_count(),
		1,
		"Queueing one sub should render exactly one pending row in the same frame"
	)
	screen._close_drawer()

	screen._match_runner.get_match_state().phase = "full_time"
	screen._open_drawer("subs")
	await get_tree().process_frame
	var ft_out: ActionButton = screen._drawer._on_pitch_box.get_child(1) as ActionButton
	var ft_in: ActionButton = screen._drawer._bench_box.get_child(0) as ActionButton
	ft_out.pressed.emit()
	ft_in.pressed.emit()
	assert_true(
		screen._drawer._queue_sub_button.disabled,
		"Queue Substitution button must stay disabled at full_time after clicking players"
	)


func test_sub_removes_incoming_from_bench_allows_tactics_and_assigns_event_ids() -> void:
	var registry: DataRegistry = _build_registry()
	var config: MatchConfigData = _build_config(registry, 91, 10.0)
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())
	var sub_events: Array[MatchEventData] = []
	runner.event_emitted.connect(
		func(ev: MatchEventData) -> void:
			if ev.event_type == "substitution":
				sub_events.append(ev)
	)
	runner.start_match(config)
	var initial_setup: TacticalSetupData = runner.get_active_setup("home")
	var out_id_1: String = initial_setup.slots[1].player_id
	var in_id_1: String = initial_setup.bench_player_ids[0]
	var out_id_2: String = initial_setup.slots[2].player_id
	var in_id_2: String = initial_setup.bench_player_ids[1]

	var cmd_1: SubstitutionCommand = SubstitutionCommand.new()
	cmd_1.team_id = "home"
	cmd_1.out_player_id = out_id_1
	cmd_1.in_player_id = in_id_1
	var cmd_2: SubstitutionCommand = SubstitutionCommand.new()
	cmd_2.team_id = "home"
	cmd_2.out_player_id = out_id_2
	cmd_2.in_player_id = in_id_2
	assert_true(runner.queue_substitution(cmd_1).is_empty())
	assert_true(runner.queue_substitution(cmd_2).is_empty())

	for _tick: int in range(360):
		runner.step_tick()
		if runner.get_match_state().phase == "half_time":
			break
	assert_eq(sub_events.size(), 2)
	assert_gt(sub_events[0].event_id, 0)
	assert_gt(sub_events[1].event_id, sub_events[0].event_id)

	var active_after: TacticalSetupData = runner.get_active_setup("home")
	assert_false(active_after.bench_player_ids.has(in_id_1))
	assert_false(active_after.bench_player_ids.has(out_id_1))
	assert_false(active_after.bench_player_ids.has(in_id_2))
	assert_false(active_after.bench_player_ids.has(out_id_2))

	var tac_cmd: TacticalChangeCommand = TacticalChangeCommand.new()
	tac_cmd.team_id = "home"
	tac_cmd.new_setup = active_after.clone()
	tac_cmd.new_setup.mentality = 4
	assert_true(runner.apply_tactical_change(tac_cmd).is_empty())
	assert_eq(runner.get_active_setup("home").mentality, 4)


func test_sub_during_set_piece_setup_runs_before_restart_completes() -> void:
	var registry: DataRegistry = _build_registry()
	var config: MatchConfigData = _build_config(registry, 102, 90.0)
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())
	runner.start_match(config)
	var engine: MatchEngine = runner._engine
	var state: MatchStateData = runner.get_match_state()
	var setup: TacticalSetupData = runner.get_active_setup("home")
	var old_taker: String = setup.slots[1].player_id
	var new_taker: String = setup.bench_player_ids[0]

	state.phase = "throw_in"
	state.set_piece.active = true
	state.set_piece.restart_type = "throw_in"
	state.set_piece.team_id = config.home_club_id
	state.set_piece.taker_player_id = old_taker
	state.set_piece.spot_pos = Vector2(0.0, 40.0)
	state.set_piece.substate = "ready"
	state.set_piece.setup_elapsed_sec = config.tuning.set_piece_setup_timeout_sec
	state.set_piece.ready_elapsed_sec = config.tuning.set_piece_ready_delay_sec

	var sub: SubstitutionCommand = SubstitutionCommand.new()
	sub.team_id = "home"
	sub.out_player_id = old_taker
	sub.in_player_id = new_taker
	assert_true(runner.queue_substitution(sub).is_empty())

	var events: Array[MatchEventData] = engine.step_tick(1.0 / 30.0, false)
	var sub_idx: int = -1
	var restart_idx: int = -1
	var restart_event: MatchEventData = null
	for i: int in range(events.size()):
		if events[i].event_type == "substitution":
			sub_idx = i
		elif events[i].event_type == "throw_in":
			restart_idx = i
			restart_event = events[i]
	assert_ne(sub_idx, -1)
	assert_ne(restart_idx, -1)
	assert_lt(sub_idx, restart_idx)
	assert_eq(restart_event.primary_player_id, new_taker)


func test_non_session_restarts_reset_state_and_close_drawer() -> void:
	var screen: MatchScreen = TEST_MATCH_SCREEN_SCENE.instantiate() as MatchScreen
	add_child_autofree(screen)
	await get_tree().process_frame

	var corner_ev: MatchEventData = MatchEventData.new()
	corner_ev.event_type = "corner"
	corner_ev.team_id = screen._config.home_club_id
	screen._on_event_emitted(corner_ev)
	screen._used_home_bench_ids["used_test"] = true
	screen._save_report_button.disabled = true
	screen._open_drawer("tactics")
	assert_true(screen._drawer.visible)

	screen._on_restart_pressed()
	assert_false(screen._drawer.visible)
	assert_true(screen._set_piece_counts.is_empty())
	assert_true(screen._used_home_bench_ids.is_empty())
	await get_tree().process_frame
	assert_false(screen._save_report_button.disabled)

	screen._on_event_emitted(corner_ev)
	screen._used_home_bench_ids["used_test"] = true
	screen._open_drawer("stats")
	screen._on_swap_club_pressed()
	assert_false(screen._drawer.visible)
	assert_true(screen._set_piece_counts.is_empty())
	assert_true(screen._used_home_bench_ids.is_empty())
	await get_tree().process_frame


func test_drawer_selection_highlights_redraw_with_set_variant() -> void:
	var screen: MatchScreen = TEST_MATCH_SCREEN_SCENE.instantiate() as MatchScreen
	add_child_autofree(screen)
	await get_tree().process_frame

	screen._open_drawer("tactics")
	var tactics_tab: ActionButton = screen._drawer._tab_buttons["tactics"]
	var subs_tab: ActionButton = screen._drawer._tab_buttons["subs"]
	var tactics_style_before: StyleBoxFlat = (
		tactics_tab.get_theme_stylebox("normal") as StyleBoxFlat
	)
	screen._drawer.open_tab("subs")
	var tactics_style_after: StyleBoxFlat = tactics_tab.get_theme_stylebox("normal") as StyleBoxFlat
	var subs_style_after: StyleBoxFlat = subs_tab.get_theme_stylebox("normal") as StyleBoxFlat
	assert_ne(tactics_style_before.bg_color, tactics_style_after.bg_color)
	assert_eq(subs_style_after.bg_color, subs_tab.accent_color)

	screen._drawer.open_tab("tactics")
	var pills: Array = screen._drawer._slider_pills["mentality"]
	var new_val: int = 1 if screen._drawer._draft_setup.mentality != 1 else 5
	(pills[new_val - 1] as ActionButton).pressed.emit()
	var selected_style: StyleBoxFlat = (
		(pills[new_val - 1] as ActionButton).get_theme_stylebox("normal") as StyleBoxFlat
	)
	assert_eq(selected_style.bg_color, (pills[new_val - 1] as ActionButton).accent_color)

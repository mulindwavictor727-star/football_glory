extends GutTest

## Headless GUT tests for Spec 0010: AI Debug Overlay and Diagnostic Logs.

const MATCH_SCREEN_SCENE: PackedScene = preload("res://scenes/match_screen.tscn")

var _registry: DataRegistry = null


func before_each() -> void:
	_registry = DataRegistry.new()
	var result: LoadResultData = _registry.load_all("res://data")
	assert_true(result.errors.is_empty(), "Expected clean data load")


func _build_config(seed_value: int = 42, half_sec: float = 90.0) -> MatchConfigData:
	var clubs: Array[ClubData] = _registry.list_clubs()
	var home: ClubData = clubs[0]
	var away: ClubData = clubs[1]
	var home_setup: TacticalSetupData = _find_tactic_for_club(home.id)
	var away_setup: TacticalSetupData = _find_tactic_for_club(away.id)
	var tuning: MatchTuningData = _registry.get_tuning().clone()
	tuning.half_duration_sec = half_sec
	var built: MatchConfigResultData = MatchConfigBuilder.new().build(
		home,
		home_setup,
		away,
		away_setup,
		tuning,
		seed_value,
		_registry.get_formation(home_setup.formation_id),
		_registry.get_formation(away_setup.formation_id)
	)
	assert_true(built.errors.is_empty(), "Expected clean config build")
	return built.config


func _find_tactic_for_club(club_id: String) -> TacticalSetupData:
	for id: Variant in _registry.tactics:
		var setup: TacticalSetupData = _registry.tactics[id]
		if setup.club_id == club_id:
			return setup
	return null


# covers: AC-1
func test_debug_models_serialize_vectors_as_xy_dicts() -> void:
	var trace: AiDebugTraceData = AiDebugTraceData.new()
	trace.utility_scores = {"pass": 42.5}
	trace.winning_score = 42.5
	trace.candidate_passes = [
		{
			"target_player_id": "p2",
			"target_pos": Vector2(12.5, 34.0),
			"score": 42.5,
			"lane_danger": 1,
			"in_cone": true,
			"from_memory": false,
		}
	]
	var trace_dict: Dictionary = trace.to_dict()
	var pass_dict: Dictionary = trace_dict["candidate_passes"][0]
	assert_eq(pass_dict["target_pos"], {"x": 12.5, "y": 34.0})

	var player: PlayerAiDebugData = PlayerAiDebugData.new()
	player.position = Vector2(10.0, 20.0)
	player.facing_dir = Vector2(0.0, -1.0)
	player.target_position = Vector2(30.0, 40.0)
	var player_dict: Dictionary = player.to_dict()
	assert_eq(player_dict["position"], {"x": 10.0, "y": 20.0})
	assert_eq(player_dict["facing_dir"], {"x": 0.0, "y": -1.0})
	assert_eq(player_dict["target_position"], {"x": 30.0, "y": 40.0})

	var team: TeamTacticsDebugData = TeamTacticsDebugData.new()
	team.team_id = "home"
	team.cover_targets = {"p1": Vector2(5.0, 6.0)}
	team.dynamic_anchors = {"p1": Vector2(7.0, 8.0)}
	team.overlap_target = Vector2(9.0, 10.0)
	team.third_man_target = Vector2(11.0, 12.0)
	var team_dict: Dictionary = team.to_dict()
	assert_eq(team_dict["cover_targets"]["p1"], {"x": 5.0, "y": 6.0})
	assert_eq(team_dict["dynamic_anchors"]["p1"], {"x": 7.0, "y": 8.0})
	assert_eq(team_dict["overlap_target"], {"x": 9.0, "y": 10.0})
	assert_eq(team_dict["third_man_target"], {"x": 11.0, "y": 12.0})


# covers: AC-2
func test_debug_capture_preserves_determinism() -> void:
	var config_a: MatchConfigData = _build_config(777, 90.0)
	var config_b: MatchConfigData = _build_config(777, 90.0)

	var runner_off: MatchRunner = add_child_autofree(MatchRunner.new())
	var runner_on: MatchRunner = add_child_autofree(MatchRunner.new())
	runner_off.set_debug_capture_enabled(false)
	runner_on.set_debug_capture_enabled(true)

	var events_off: Array[Dictionary] = []
	var events_on: Array[Dictionary] = []
	runner_off.event_emitted.connect(
		func(e: MatchEventData) -> void: events_off.append(e.to_dict())
	)
	runner_on.event_emitted.connect(func(e: MatchEventData) -> void: events_on.append(e.to_dict()))

	runner_off.start_match(config_a)
	runner_on.start_match(config_b)
	assert_null(runner_off.get_ai_debug_snapshot(), "Off runner must return null snapshot")

	for _i: int in range(900):
		runner_off.step_tick()
		runner_on.step_tick()

	var state_off: Dictionary = _state_snapshot(runner_off.get_match_state())
	var state_on: Dictionary = _state_snapshot(runner_on.get_match_state())
	assert_eq(JSON.stringify(state_off), JSON.stringify(state_on))
	assert_eq(JSON.stringify(events_off), JSON.stringify(events_on))


func _state_snapshot(state: MatchStateData) -> Dictionary:
	var players: Array[Dictionary] = []
	for p: PlayerMatchData in state.players:
		players.append(p.to_dict())
	return {
		"tick_index": state.tick_index,
		"phase": state.phase,
		"half_number": state.half_number,
		"clock_seconds": state.clock_seconds,
		"home_score": state.home_score,
		"away_score": state.away_score,
		"possession_team_id": state.possession_team_id,
		"ball": state.ball.to_dict() if state.ball != null else {},
		"players": players,
		"home_stats": state.home_stats.to_dict() if state.home_stats != null else {},
		"away_stats": state.away_stats.to_dict() if state.away_stats != null else {},
	}


# covers: AC-3
func test_snapshot_populates_all_22_players_gk_and_teams() -> void:
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())
	runner.set_debug_capture_enabled(true)
	runner.start_match(_build_config(101, 90.0))

	for _i: int in range(6):
		runner.step_tick()

	var snap: AiDebugSnapshotData = runner.get_ai_debug_snapshot()
	assert_not_null(snap)
	assert_eq(snap.players.size(), 22)
	assert_eq(snap.teams.size(), 2)
	assert_gt(snap.ai_tick_index, 0)

	var saw_gk_scores: bool = false
	for p: PlayerAiDebugData in snap.players:
		assert_false(p.player_id.is_empty())
		assert_gt(p.vision_range_m, 0.0)
		assert_gt(p.vision_cone_half_deg, 0.0)
		assert_gt(p.awareness_radius_m, 0.0)
		if p.utility_scores.has("gk_guard"):
			saw_gk_scores = true
	assert_true(saw_gk_scores, "Expected goalkeeper trace entry in snapshot")


# covers: AC-4
func test_diagnostic_logger_circular_buffer_overflow() -> void:
	var logger: DiagnosticLogger = DiagnosticLogger.new(2000)
	for i: int in range(2050):
		logger.record_fields(i, 1, float(i), "system", "info", "", "", "msg_%d" % i)

	var entries: Array[DiagnosticLogEntryData] = logger.get_entries()
	assert_eq(entries.size(), 2000)
	assert_eq(logger.get_dropped_count(), 50)
	assert_eq(logger.get_total_captured(), 2050)
	assert_eq(entries[0].seq, 51)
	assert_eq(entries[entries.size() - 1].seq, 2050)


# covers: AC-4, AC-6
func test_runner_logs_validation_and_preserves_capture_across_restart() -> void:
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())
	runner.set_debug_capture_enabled(true)
	runner.start_match(null)
	assert_push_error("MatchRunner.start_match requires a MatchConfigData")
	var null_entries: Array[DiagnosticLogEntryData] = runner.get_diagnostic_entries()
	assert_eq(null_entries.size(), 1)
	assert_eq(null_entries[0].category, "validation")
	assert_eq(null_entries[0].level, "error")

	runner.start_match(_build_config(55, 90.0))
	assert_true(runner.is_debug_capture_enabled(), "Capture flag must persist across start_match")
	var start_entries: Array[DiagnosticLogEntryData] = runner.get_diagnostic_entries()
	assert_eq(start_entries.size(), 1)
	assert_eq(start_entries[0].message, "start_match")

	var errors: Array[String] = runner.apply_tactical_change(null)
	assert_false(errors.is_empty())
	var after_err: Array[DiagnosticLogEntryData] = runner.get_diagnostic_entries()
	assert_eq(after_err[after_err.size() - 1].category, "validation")
	assert_eq(after_err[after_err.size() - 1].level, "warning")


# covers: AC-5
func test_jsonl_export_and_slug_validation() -> void:
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())
	runner.set_debug_capture_enabled(true)
	var cfg: MatchConfigData = _build_config(33, 90.0)
	cfg.match_id = "diag_test_match"
	runner.start_match(cfg)
	for _i: int in range(3):
		runner.step_tick()

	var jsonl: String = runner.build_diagnostic_jsonl("2026-12-22 18:00:00")
	var lines: PackedStringArray = jsonl.split("\n", false)
	assert_gte(lines.size(), 2)
	var header_parsed: Variant = JSON.parse_string(lines[0])
	assert_true(header_parsed is Dictionary)
	var header: Dictionary = header_parsed
	assert_eq(int(header["schema_version"]), 1)
	assert_eq(str(header["match_id"]), "diag_test_match")
	assert_eq(str(header["exported_utc"]), "2026-12-22 18:00:00")
	assert_true(str(header["tuning_version"]).contains(":v"))

	var temp_root: String = "user://test_diag_logs_%d" % Time.get_ticks_usec()
	var repo: SaveRepository = SaveRepository.new()
	repo.init(temp_root)

	var bad_result: SaveResultData = repo.save_diagnostic_log("../bad", jsonl)
	assert_false(bad_result.ok)
	assert_false(bad_result.errors.is_empty())

	var empty_result: SaveResultData = repo.save_diagnostic_log("diag_test_match", "")
	assert_false(empty_result.ok)

	var ok_result: SaveResultData = repo.save_diagnostic_log("diag_test_match", jsonl)
	assert_true(ok_result.ok)
	assert_true(FileAccess.file_exists(ok_result.saved_path))
	DirAccess.remove_absolute(ok_result.saved_path)
	DirAccess.remove_absolute(temp_root.path_join("logs"))
	DirAccess.remove_absolute(temp_root.path_join("reports"))
	DirAccess.remove_absolute(temp_root.path_join("tactics"))
	DirAccess.remove_absolute(temp_root)


# covers: AC-6, AC-7
func test_match_screen_debug_toggle_and_inspector_sub_notice() -> void:
	var screen: MatchScreen = MATCH_SCREEN_SCENE.instantiate()
	add_child_autofree(screen)

	var runner: MatchRunner = screen.get_node("MatchRunner") as MatchRunner
	var panel: DebugOverlayPanel = screen.get_node("DebugOverlayPanel") as DebugOverlayPanel
	assert_not_null(panel)
	assert_false(panel.is_bar_visible())
	assert_false(runner.is_debug_capture_enabled())

	screen._toggle_debug_overlay()
	assert_true(panel.is_bar_visible())
	assert_true(runner.is_debug_capture_enabled())

	for _i: int in range(3):
		runner.step_tick()

	var snap: AiDebugSnapshotData = runner.get_ai_debug_snapshot()
	assert_not_null(snap)
	var first_id: String = snap.players[0].player_id
	screen._on_debug_player_selected(first_id)
	assert_true(panel.is_inspector_visible())

	# Simulate the selected player leaving the snapshot after a substitution.
	screen._on_debug_player_selected("missing_subbed_out_id")
	assert_true(panel.is_inspector_visible())
	assert_eq(panel.get_inspector_body_text(), "Substituted off")

	# Closing with Log AI unpinned turns capture off.
	screen._toggle_debug_overlay()
	assert_false(panel.is_bar_visible())
	assert_false(runner.is_debug_capture_enabled())


# covers: AC-4
func test_ai_change_entries_respect_capture_flag_and_logger_resets_cleanly() -> void:
	var runner_off: MatchRunner = add_child_autofree(MatchRunner.new())
	runner_off.set_debug_capture_enabled(false)
	runner_off.start_match(_build_config(202, 90.0))
	for _i: int in range(30):
		runner_off.step_tick()
	for entry: DiagnosticLogEntryData in runner_off.get_diagnostic_entries():
		assert_ne(entry.category, "ai_change", "Capture off must not emit ai_change entries")

	var runner_on: MatchRunner = add_child_autofree(MatchRunner.new())
	runner_on.set_debug_capture_enabled(true)
	runner_on.start_match(_build_config(202, 90.0))
	for _i: int in range(30):
		runner_on.step_tick()
	var saw_ai_change: bool = false
	for entry: DiagnosticLogEntryData in runner_on.get_diagnostic_entries():
		if entry.category == "ai_change":
			saw_ai_change = true
			break
	assert_true(saw_ai_change, "Expected ai_change entries when capture is enabled")

	runner_on.start_match(_build_config(203, 90.0))
	var reset_entries: Array[DiagnosticLogEntryData] = runner_on.get_diagnostic_entries()
	assert_eq(reset_entries.size(), 1)
	assert_eq(reset_entries[0].seq, 1)
	assert_eq(runner_on.get_diagnostic_dropped_count(), 0)
	assert_eq(runner_on.get_diagnostic_total_captured(), 1)


# covers: AC-4, AC-5
func test_export_error_recording_and_strict_slug_rejections() -> void:
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())
	assert_eq(runner.build_diagnostic_jsonl(), "")

	var cfg: MatchConfigData = _build_config(88, 90.0)
	cfg.match_id = "slug_edge_match"
	runner.start_match(cfg)
	runner.record_export_error("export_log_failed: disk full")

	var jsonl: String = runner.build_diagnostic_jsonl()
	var lines: PackedStringArray = jsonl.split("\n", false)
	var header: Dictionary = JSON.parse_string(lines[0])
	assert_eq(str(header["exported_utc"]), "")
	assert_eq(int(header["dropped_count"]), 0)
	assert_eq(int(header["total_captured"]), 2)

	var entries: Array[DiagnosticLogEntryData] = runner.get_diagnostic_entries()
	var last_entry: DiagnosticLogEntryData = entries[entries.size() - 1]
	assert_eq(last_entry.category, "system")
	assert_eq(last_entry.level, "error")

	var temp_root: String = "user://test_diag_slugs_%d" % Time.get_ticks_usec()
	var repo: SaveRepository = SaveRepository.new()
	repo.init(temp_root)
	var bad_ids: Array[String] = ["", "UPPER", "has space", "../escape", "a".repeat(65)]
	for bad_id: String in bad_ids:
		var res: SaveResultData = repo.save_diagnostic_log(bad_id, jsonl)
		assert_false(res.ok, "Expected slug rejection for '%s'" % bad_id)
		assert_false(res.errors.is_empty())
	DirAccess.remove_absolute(temp_root.path_join("logs"))
	DirAccess.remove_absolute(temp_root.path_join("reports"))
	DirAccess.remove_absolute(temp_root.path_join("tactics"))
	DirAccess.remove_absolute(temp_root)


# covers: AC-6
func test_log_ai_pin_and_line_edit_focus_guard() -> void:
	var screen: MatchScreen = MATCH_SCREEN_SCENE.instantiate()
	add_child_autofree(screen)
	await get_tree().process_frame

	var runner: MatchRunner = screen.get_node("MatchRunner") as MatchRunner
	var panel: DebugOverlayPanel = screen.get_node("DebugOverlayPanel") as DebugOverlayPanel
	var seed_input: LineEdit = screen.find_child("SeedInput", true, false) as LineEdit
	assert_not_null(seed_input)

	var d_key: InputEventKey = InputEventKey.new()
	d_key.keycode = KEY_D
	d_key.pressed = true

	seed_input.grab_focus()
	await get_tree().process_frame
	screen._unhandled_input(d_key)
	assert_false(panel.is_bar_visible(), "D must be ignored while LineEdit has focus")
	seed_input.release_focus()
	await get_tree().process_frame

	screen._unhandled_input(d_key)
	assert_true(panel.is_bar_visible())
	assert_true(runner.is_debug_capture_enabled())

	screen._toggle_log_ai_pin()
	screen._toggle_debug_overlay()
	assert_false(panel.is_bar_visible())
	assert_true(runner.is_debug_capture_enabled(), "Pin must keep capture enabled when closed")

	screen._toggle_debug_overlay()
	screen._toggle_log_ai_pin()
	screen._toggle_debug_overlay()
	assert_false(runner.is_debug_capture_enabled(), "Unpinned close must disable capture")


# covers: AC-7
func test_debug_overlay_visibility_and_pitch_hit_testing() -> void:
	var screen: MatchScreen = MATCH_SCREEN_SCENE.instantiate()
	add_child_autofree(screen)
	await get_tree().process_frame

	var runner: MatchRunner = screen.get_node("MatchRunner") as MatchRunner
	var pitch: PitchView = screen.get_node("PitchView") as PitchView
	var overlay: DebugOverlayView = screen.get_node("DebugOverlayView") as DebugOverlayView
	assert_not_null(overlay)

	overlay.apply_debug_state(null, pitch, {"states": true}, "")
	assert_false(overlay.visible)

	runner.set_debug_capture_enabled(true)
	for _i: int in range(6):
		runner.step_tick()
	var snap: AiDebugSnapshotData = runner.get_ai_debug_snapshot()
	assert_not_null(snap)
	overlay.apply_debug_state(snap, pitch, {"states": true}, "")
	assert_true(overlay.visible)

	var first_player: PlayerAiDebugData = snap.players[0]
	var hit_pos: Vector2 = pitch.meter_to_local(first_player.position)
	assert_eq(pitch.pick_player_id_at(hit_pos), first_player.player_id)
	assert_eq(pitch.pick_player_id_at(Vector2(-500.0, -500.0)), "")


# Regression coverage for PR #9 review findings:
# mouse passthrough to DebugOverlayView and keeping overlay hidden during replay.
func test_pr9_mouse_passthrough_and_replay_hides_debug_overlay() -> void:
	var screen: MatchScreen = MATCH_SCREEN_SCENE.instantiate()
	add_child_autofree(screen)
	await get_tree().process_frame

	# Finding 1: root and full-screen non-interactive wrappers ignore mouse events.
	assert_eq(screen.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	for node_name: String in [
		"Background",
		"ScoreboardBar",
		"GoalBannerBar",
		"MatchBarWrap",
		"ReplayBannerWrap",
		"ReplayTransportWrap",
	]:
		var ctrl: Control = screen.get_node(node_name) as Control
		assert_not_null(ctrl, "Expected wrapper node %s" % node_name)
		assert_eq(ctrl.mouse_filter, Control.MOUSE_FILTER_IGNORE, node_name)

	# Finding 6: toggling a debug layer during replay keeps overlay hidden until replay exits.
	var overlay: DebugOverlayView = screen.get_node("DebugOverlayView") as DebugOverlayView
	var runner: MatchRunner = screen.get_node("MatchRunner") as MatchRunner
	screen._toggle_debug_overlay()
	for _i: int in range(6):
		runner.step_tick()
	assert_true(overlay.visible)

	var clip: HighlightClipData = HighlightClipData.new()
	clip.clip_id = 1
	clip.scorer_name = "Test Scorer"
	clip.match_minute = 10
	clip.home_score = 1
	clip.away_score = 0
	clip.trigger_tick_index = 1
	clip.frames.append(HighlightFrameData.from_match_state(runner.get_match_state()))

	screen._start_replay(clip, true)
	assert_false(overlay.visible)
	var prev_lanes: bool = bool(screen._debug_layers.get("lanes", true))
	screen._toggle_debug_layer("lanes")
	assert_eq(bool(screen._debug_layers.get("lanes", true)), not prev_lanes)
	assert_false(overlay.visible, "Layer chip toggle during replay must not show live overlay")

	screen._exit_replay()
	assert_true(overlay.visible, "Overlay must restore when replay exits")
	assert_eq(bool(screen._debug_layers.get("lanes", true)), not prev_lanes)

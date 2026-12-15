extends GutTest


# covers: AC-1
func test_match_flow_emits_kickoff_halftime_and_fulltime_events() -> void:
	var state: MatchStateData = MatchStateData.new()
	var flow: MatchFlow = MatchFlow.new()
	flow.initialize(state)

	var events: Array[MatchEventData] = flow.step(state, 1.0 / 30.0, 0.1)
	assert_eq(state.phase, "kickoff_ready")
	assert_true(events.is_empty())

	events = flow.step(state, 1.0 / 30.0, 0.1)
	assert_eq(state.phase, "first_half")
	assert_eq(events.size(), 1)
	assert_eq(events[0].event_type, "kickoff")

	events = flow.step(state, 0.1, 0.1)
	assert_eq(state.phase, "half_time")
	assert_eq(events[0].event_type, "half_time")
	assert_true(flow.resume_from_halftime(state))
	assert_eq(state.phase, "kickoff_ready")
	assert_eq(state.clock_seconds, 0.0)

	flow.step(state, 1.0 / 30.0, 0.1)
	events = flow.step(state, 0.1, 0.1)
	assert_eq(state.phase, "full_time")
	assert_eq(events[0].event_type, "full_time")


# covers: AC-1, AC-3
func test_match_flow_holds_goal_phase_for_two_seconds() -> void:
	var state: MatchStateData = MatchStateData.new()
	var flow: MatchFlow = MatchFlow.new()
	flow.initialize(state)
	state.phase = "first_half"
	state.ball = BallSnapshotData.new()
	state.ball.position = Vector2(34.0, 0.0)

	var goal_event: MatchEventData = flow.register_goal(state, "home", "home_9")
	assert_eq(goal_event.event_type, "goal")
	assert_eq(goal_event.primary_player_id, "home_9")
	assert_eq(state.phase, "goal_scored")

	flow.step(state, 1.0, 300.0)
	assert_eq(state.phase, "goal_scored")
	flow.step(state, 1.0, 300.0)
	assert_eq(state.phase, "kickoff_ready")


# covers: AC-3
func test_ball_drag_slows_ball_and_touchline_exit_triggers_throw_in() -> void:
	var config: MatchConfigData = _make_config()
	var physics: BallPhysics = BallPhysics.new()
	var ball: BallSnapshotData = BallSnapshotData.new()
	ball.position = Vector2(50.0, 50.0)
	ball.velocity = Vector2(10.0, 0.0)
	physics.step(ball, [], config, 1, 1.0)
	assert_lt(ball.velocity.length(), 10.0)

	ball.position = Vector2(67.9, 40.0)
	ball.velocity = Vector2(10.0, 0.0)
	ball.last_touch_team_id = config.home_club_id
	var res: Dictionary = physics.step_with_result(ball, [], config, 1, 0.02)
	assert_eq(str(res.get("exit_type", "")), "throw_in")
	assert_eq(str(res.get("restart_team_id", "")), config.away_club_id)
	assert_eq(res.get("spot_pos", Vector2.ZERO), Vector2(config.tuning.pitch_width_m, 40.0))

	ball.position = Vector2(67.9, 40.0)
	ball.velocity = Vector2(10.0, 0.0)
	var scoring_team: String = physics.step(ball, [], config, 1, 0.02)
	assert_eq(scoring_team, "")


# covers: AC-3
func test_ball_outside_goal_mouth_triggers_endline_restart() -> void:
	var config: MatchConfigData = _make_config()
	var physics: BallPhysics = BallPhysics.new()
	var ball: BallSnapshotData = BallSnapshotData.new()
	ball.position = Vector2(10.0, -0.1)
	ball.velocity = Vector2(0.0, -10.0)
	ball.last_touch_team_id = config.home_club_id

	var res: Dictionary = physics.step_with_result(ball, [], config, 1, 0.02)
	assert_eq(str(res.get("exit_type", "")), "goal_kick")
	assert_eq(str(res.get("restart_team_id", "")), config.away_club_id)

	ball.position = Vector2(10.0, -0.1)
	ball.velocity = Vector2(0.0, -10.0)
	var scoring_team: String = physics.step(ball, [], config, 1, 0.02)
	assert_eq(scoring_team, "")


# covers: AC-3
func test_ball_crossing_goal_line_awards_goal_to_attacking_team() -> void:
	var config: MatchConfigData = _make_config()
	var physics: BallPhysics = BallPhysics.new()
	var ball: BallSnapshotData = BallSnapshotData.new()
	ball.position = Vector2(34.0, 0.1)
	ball.velocity = Vector2(0.0, -10.0)

	var scoring_team: String = physics.step(ball, [], config, 1, 0.02)

	assert_eq(scoring_team, "home")
	assert_lt(ball.position.y, 0.0)


# covers: AC-3
func test_ball_capture_ties_use_slot_index_then_player_id() -> void:
	var config: MatchConfigData = _make_config()
	config.tuning.ball_drag = 0.0
	config.home_setup.slots = [
		_make_slot(2, "home_b"),
		_make_slot(1, "home_a"),
	]
	var first_player: PlayerMatchData = _make_player("home_b", "home")
	var second_player: PlayerMatchData = _make_player("home_a", "home")
	first_player.position = Vector2(30.0, 40.0)
	second_player.position = Vector2(30.0, 40.0)
	var ball: BallSnapshotData = BallSnapshotData.new()
	ball.position = Vector2(30.0, 40.0)

	BallPhysics.new().step(ball, [first_player, second_player], config, 1, 1.0 / 30.0)

	assert_eq(ball.owner_player_id, "home_a")


# covers: AC-4
func test_player_steer_creates_twenty_two_players_in_their_own_half() -> void:
	var config: MatchConfigData = _make_builtin_config()
	var players: Array[PlayerMatchData] = PlayerSteer.new().create_players(config, 1)
	var halfway_line: float = config.tuning.pitch_length_m * 0.5

	assert_eq(players.size(), 22)
	for player: PlayerMatchData in players:
		if player.team_id == config.home_club_id:
			assert_gte(player.position.y, halfway_line)
		else:
			assert_lte(player.position.y, halfway_line)

	var home_goalkeeper: PlayerMatchData = _find_player(players, "harbor_1")
	var away_goalkeeper: PlayerMatchData = _find_player(players, "redwood_1")
	assert_eq(home_goalkeeper.role_group, "GK")
	assert_eq(away_goalkeeper.role_group, "GK")


# covers: AC-4
func test_player_steer_formation_anchors_reach_opposing_half() -> void:
	var config: MatchConfigData = _make_builtin_config()
	var steer: PlayerSteer = PlayerSteer.new()
	var players: Array[PlayerMatchData] = steer.create_players(config, 1)
	var halfway_line: float = config.tuning.pitch_length_m * 0.5

	var home_st: PlayerMatchData = null
	var away_st: PlayerMatchData = null
	for player: PlayerMatchData in players:
		if player.role_group == "FWD":
			if player.team_id == config.home_club_id and home_st == null:
				home_st = player
			elif player.team_id == config.away_club_id and away_st == null:
				away_st = player
	assert_not_null(home_st)
	assert_not_null(away_st)
	var home_anchor: Vector2 = steer.formation_anchor(home_st.player_id, config, 1)
	var away_anchor: Vector2 = steer.formation_anchor(away_st.player_id, config, 1)
	assert_lt(home_anchor.y, halfway_line)
	assert_gt(away_anchor.y, halfway_line)


# covers: AC-4
func test_goalkeeper_tracks_ball_and_advances_with_team_possession() -> void:
	var config: MatchConfigData = _make_builtin_config()
	var players: Array[PlayerMatchData] = PlayerSteer.new().create_players(config, 1)
	var goalkeeper: PlayerMatchData = _find_player(players, "harbor_1")
	goalkeeper.position = Vector2(34.0, 100.0)
	var ball: BallSnapshotData = BallSnapshotData.new()
	ball.position = Vector2(0.0, 0.0)
	ball.owner_player_id = "harbor_11"

	var logic: GoalkeeperLogic = GoalkeeperLogic.new()
	logic.update_targets(players, ball, config, 1)
	logic.step_movement(players, config, 1.0)

	assert_lt(goalkeeper.position.x, 34.0)
	assert_lt(goalkeeper.position.y, 100.0)
	assert_eq(goalkeeper.state, "goalkeeper")


# covers: AC-5
func test_ai_kick_releases_ball_with_visible_kick_state() -> void:
	var config: MatchConfigData = _make_builtin_config()
	var engine: MatchEngine = MatchEngine.new()
	var state: MatchStateData = engine.start_match(config, MatchRng.new(config.master_seed))
	state.phase = "first_half"
	var owner: PlayerMatchData = _find_player(state.players, "harbor_11")
	owner.position = Vector2(34.0, 20.0)
	state.ball.owner_player_id = owner.player_id
	state.ball.position = owner.position
	state.ball.kick_cooldown_ticks = 0

	var kicked: bool = false
	var guard: int = 0
	while guard < 300 and not kicked:
		guard += 1
		engine.step_tick(1.0 / 30.0, guard % 3 == 0)
		if state.ball.owner_player_id.is_empty():
			kicked = true

	assert_true(kicked, "Ball carrier must release the ball through an AI decision")
	assert_gt(state.ball.velocity.length(), 0.0)


# covers: AC-5
func test_goalkeeper_distribution_shows_kick_state() -> void:
	var config: MatchConfigData = _make_builtin_config()
	var engine: MatchEngine = MatchEngine.new()
	var state: MatchStateData = engine.start_match(config, MatchRng.new(config.master_seed))
	state.phase = "first_half"
	var keeper: PlayerMatchData = _find_player(state.players, "harbor_1")
	keeper.position = Vector2(34.0, 100.0)
	state.ball.owner_player_id = keeper.player_id
	state.ball.position = keeper.position
	state.ball.kick_cooldown_ticks = 0

	var kicked: bool = false
	var guard: int = 0
	while guard < 300 and not kicked:
		guard += 1
		engine.step_tick(1.0 / 30.0, guard % 3 == 0)
		if keeper.state == "kick":
			kicked = true

	assert_true(kicked, "Goalkeeper distribution must expose the kick state")
	assert_ne(state.ball.owner_player_id, keeper.player_id)


# covers: AC-1
func test_full_headless_match_runs_from_kickoff_to_full_time() -> void:
	var config: MatchConfigData = _make_builtin_config()
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())
	var event_types: Array[String] = []
	runner.event_emitted.connect(
		func(event: MatchEventData) -> void: event_types.append(event.event_type)
	)
	runner.start_match(config)

	var saw_half_time: bool = false
	var saw_second_half: bool = false
	var sampled_first_half: bool = false
	var first_half_home_mean_y: float = 0.0
	var second_half_home_mean_y: float = 0.0
	var guard: int = 0
	while guard < 60000:
		guard += 1
		var state: MatchStateData = runner.get_match_state()
		if state.phase == "half_time":
			saw_half_time = true
			runner.resume_from_halftime()
		elif state.phase == "first_half" and not sampled_first_half:
			sampled_first_half = true
			first_half_home_mean_y = _mean_team_y(state, config.home_club_id)
		elif state.phase == "second_half":
			saw_second_half = true
			if second_half_home_mean_y == 0.0:
				second_half_home_mean_y = _mean_team_y(state, config.home_club_id)
		runner.step_tick()
		if runner.get_match_state().phase == "full_time":
			break

	var final_state: MatchStateData = runner.get_match_state()
	assert_eq(final_state.phase, "full_time")
	assert_true(saw_half_time, "Match must pass through half_time")
	assert_true(saw_second_half, "Match must reach second_half")
	assert_eq(final_state.players.size(), 22)
	assert_true(event_types.has("kickoff"))
	assert_true(event_types.has("half_time"))
	assert_true(event_types.has("full_time"))
	assert_gt(final_state.clock_seconds, 0.0)
	assert_lt(second_half_home_mean_y, first_half_home_mean_y)


# covers: AC-2
func test_identical_seed_produces_identical_match_state() -> void:
	var config_a: MatchConfigData = _make_builtin_config()
	var config_b: MatchConfigData = _make_builtin_config()
	config_b.master_seed = config_a.master_seed
	var runner_a: MatchRunner = add_child_autofree(MatchRunner.new())
	var runner_b: MatchRunner = add_child_autofree(MatchRunner.new())
	var events_a: Array[String] = []
	var events_b: Array[String] = []
	runner_a.event_emitted.connect(
		func(event: MatchEventData) -> void: events_a.append(event.event_type)
	)
	runner_b.event_emitted.connect(
		func(event: MatchEventData) -> void: events_b.append(event.event_type)
	)
	runner_a.start_match(config_a)
	runner_b.start_match(config_b)

	for _i in range(900):
		runner_a.step_tick()
		runner_b.step_tick()

	_assert_states_identical(runner_a.get_match_state(), runner_b.get_match_state())
	assert_eq(events_a, events_b)


# covers: AC-6
func test_pitch_view_binds_player_tokens_and_ball_inside_pitch_rect() -> void:
	var config: MatchConfigData = _make_builtin_config()
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())
	runner.start_match(config)
	for _i in range(30):
		runner.step_tick()

	var pitch_view: PitchView = add_child_autofree(PitchView.new())
	pitch_view.apply_state(runner.get_match_state(), config)

	var pitch_rect: Rect2 = pitch_view.pitch_rect()
	assert_gt(pitch_rect.size.x, 0.0)
	assert_gt(pitch_rect.size.y, 0.0)

	var token_count: int = 0
	for child: Node in pitch_view.get_children():
		if child is PlayerTokenView:
			token_count += 1
			var token: PlayerTokenView = child as PlayerTokenView
			assert_true(
				pitch_rect.grow(40.0).has_point(token.position),
				"Token %s must sit inside the fitted pitch rect" % token.name
			)
		elif child is BallView:
			assert_true(pitch_rect.grow(40.0).has_point(child.position))
	assert_eq(token_count, 22)


# covers: AC-6
func test_pitch_view_end_markings_align_with_pitch_rect() -> void:
	var config: MatchConfigData = _make_builtin_config()
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())
	runner.start_match(config)
	var pitch_view: PitchView = add_child_autofree(PitchView.new())
	pitch_view.apply_state(runner.get_match_state(), config)
	var rect: Rect2 = pitch_view.pitch_rect()

	var top: Dictionary = pitch_view.end_markings_rects(-1.0)
	assert_almost_eq((top["penalty_box"] as Rect2).position.y, rect.position.y, 0.01)
	assert_almost_eq((top["goal_box"] as Rect2).position.y, rect.position.y, 0.01)
	assert_almost_eq((top["goal_mouth"] as Rect2).end.y, rect.position.y, 0.01)

	var bottom: Dictionary = pitch_view.end_markings_rects(1.0)
	assert_almost_eq((bottom["penalty_box"] as Rect2).end.y, rect.end.y, 0.01)
	assert_almost_eq((bottom["goal_box"] as Rect2).end.y, rect.end.y, 0.01)
	assert_almost_eq((bottom["goal_mouth"] as Rect2).position.y, rect.end.y, 0.01)


func _assert_states_identical(first: MatchStateData, second: MatchStateData) -> void:
	assert_eq(first.tick_index, second.tick_index)
	assert_eq(first.phase, second.phase)
	assert_almost_eq(first.clock_seconds, second.clock_seconds, 0.0001)
	assert_eq(first.home_score, second.home_score)
	assert_eq(first.away_score, second.away_score)
	assert_eq(first.ball.position, second.ball.position)
	assert_eq(first.ball.velocity, second.ball.velocity)
	assert_eq(first.ball.owner_player_id, second.ball.owner_player_id)
	assert_eq(first.players.size(), second.players.size())
	for index: int in range(first.players.size()):
		var player_a: PlayerMatchData = first.players[index]
		var player_b: PlayerMatchData = second.players[index]
		assert_eq(player_a.player_id, player_b.player_id)
		assert_eq(player_a.position, player_b.position)
		assert_eq(player_a.velocity, player_b.velocity)
		assert_eq(player_a.stamina, player_b.stamina)
		assert_eq(player_a.state, player_b.state)


func _make_config() -> MatchConfigData:
	var config: MatchConfigData = MatchConfigData.new()
	config.home_club_id = "home"
	config.away_club_id = "away"
	config.tuning.pitch_width_m = 68.0
	config.tuning.pitch_length_m = 105.0
	config.tuning.goal_width_m = 7.32
	config.tuning.ball_drag = 0.85
	config.tuning.ball_bounce = 0.78
	config.tuning.ball_capture_radius_m = 1.35
	config.tuning.ball_max_control_speed_mps = 16.0
	return config


func _make_builtin_config() -> MatchConfigData:
	var registry: DataRegistry = DataRegistry.new()
	var loaded: LoadResultData = registry.load_all("res://data")
	assert_eq(loaded.errors, [])
	var home_setup: TacticalSetupData = registry.get_tactic("harbor_fc_442")
	var away_setup: TacticalSetupData = registry.get_tactic("redwood_athletic_433")
	var result: MatchConfigResultData = MatchConfigBuilder.new().build(
		registry.get_club("harbor_fc"),
		home_setup,
		registry.get_club("redwood_athletic"),
		away_setup,
		registry.get_tuning(),
		2026,
		registry.get_formation(home_setup.formation_id),
		registry.get_formation(away_setup.formation_id)
	)
	assert_eq(result.errors, [])
	return result.config


func _make_slot(slot_index: int, player_id: String) -> TacticalSlotData:
	var slot: TacticalSlotData = TacticalSlotData.new()
	slot.slot_index = slot_index
	slot.player_id = player_id
	return slot


func _make_player(player_id: String, team_id: String) -> PlayerMatchData:
	var player: PlayerMatchData = PlayerMatchData.new()
	player.player_id = player_id
	player.team_id = team_id
	return player


func _find_player(players: Array[PlayerMatchData], player_id: String) -> PlayerMatchData:
	for player: PlayerMatchData in players:
		if player.player_id == player_id:
			return player
	return null


func _mean_team_y(state: MatchStateData, team_id: String) -> float:
	var total_y: float = 0.0
	var count: int = 0
	for player: PlayerMatchData in state.players:
		if player.team_id == team_id:
			total_y += player.position.y
			count += 1
	return total_y / float(count) if count > 0 else 0.0

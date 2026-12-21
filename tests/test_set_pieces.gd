extends GutTest

## Covers spec 0007: Essential Set Piece Restarts (throw ins, corners, goal kicks,
## last touch attribution, setup shapes, timeout safeguard, half clock expiry,
## MatchScreen phase labels, deterministic replay, and fast multi seed sweep).

const FIXED_DT: float = 1.0 / 30.0


func _load_builtin_config(seed_value: int = 1) -> MatchConfigData:
	var registry: DataRegistry = DataRegistry.new()
	var loaded: LoadResultData = registry.load_all("res://data")
	assert_eq(loaded.errors, [], "Built in data must load without errors")
	var builder: MatchConfigBuilder = MatchConfigBuilder.new()
	var res: MatchConfigResultData = builder.build(
		registry.get_club("harbor_fc"),
		registry.get_tactic("harbor_fc_442"),
		registry.get_club("coastal_united"),
		registry.get_tactic("coastal_united_352"),
		registry.get_tuning(),
		seed_value
	)
	assert_eq(res.errors, [], "MatchConfigBuilder must succeed")
	return res.config


func _run_match_ticks(config: MatchConfigData, seed_value: int, max_ticks: int) -> Dictionary:
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())
	config.master_seed = seed_value
	var events: Array[Dictionary] = []
	runner.event_emitted.connect(
		func(ev: MatchEventData) -> void:
			(
				events
				. append(
					{
						"tick": ev.tick_index,
						"type": ev.event_type,
						"team": ev.team_id,
						"player": ev.primary_player_id,
						"pos": ev.pitch_pos,
					}
				)
			)
	)
	runner.start_match(config)
	var set_piece_counts: Dictionary = {"throw_in": 0, "corner": 0, "goal_kick": 0}
	var max_setup_sec: float = 0.0
	var last_phase: String = ""
	for _i: int in range(max_ticks):
		var st: MatchStateData = runner.get_match_state()
		if st.phase == "half_time":
			runner.resume_from_halftime()
		elif st.phase == "full_time":
			break
		runner.step_tick(FIXED_DT)
		st = runner.get_match_state()
		if st.phase != last_phase and set_piece_counts.has(st.phase):
			set_piece_counts[st.phase] += 1
		last_phase = st.phase
		if st.set_piece != null and st.set_piece.active:
			max_setup_sec = maxf(max_setup_sec, st.set_piece.setup_elapsed_sec)

	var final_state: MatchStateData = runner.get_match_state()
	return {
		"state": final_state,
		"events": events,
		"counts": set_piece_counts,
		"max_setup_sec": max_setup_sec,
	}


# covers: AC-5
func test_tuning_set_piece_fields_roundtrip_and_validate() -> void:
	var tuning: MatchTuningData = MatchTuningData.new()
	(
		tuning
		. from_dict(
			{
				"set_piece_setup_timeout_sec": 7.5,
				"set_piece_ready_delay_sec": 0.5,
				"throw_in_speed_mps": 13.0,
				"corner_kick_speed_mps": 18.0,
				"goal_kick_speed_mps": 21.0,
				"corner_opponent_clearance_m": 9.15,
				"throw_in_opponent_clearance_m": 2.5,
				"goal_kick_spot_offset_m": 6.0,
			}
		)
	)
	var dict: Dictionary = tuning.to_dict()
	for key: String in [
		"set_piece_setup_timeout_sec",
		"set_piece_ready_delay_sec",
		"throw_in_speed_mps",
		"corner_kick_speed_mps",
		"goal_kick_speed_mps",
		"corner_opponent_clearance_m",
		"throw_in_opponent_clearance_m",
		"goal_kick_spot_offset_m",
	]:
		assert_true(dict.has(key), "to_dict must include " + key)
	assert_almost_eq(float(dict["set_piece_setup_timeout_sec"]), 7.5, 0.001)
	assert_almost_eq(float(dict["goal_kick_spot_offset_m"]), 6.0, 0.001)

	var defaults: MatchTuningData = MatchTuningData.new().from_dict({})
	assert_almost_eq(defaults.set_piece_setup_timeout_sec, 6.0, 0.001)
	assert_almost_eq(defaults.set_piece_ready_delay_sec, 0.45, 0.001)

	var registry: DataRegistry = DataRegistry.new()
	var bad_timeout: MatchTuningData = MatchTuningData.new().from_dict(
		{"id": "bad", "set_piece_setup_timeout_sec": 0.0}
	)
	assert_false(
		registry._validate_tuning(bad_timeout).is_empty(),
		"Zero set_piece_setup_timeout_sec must fail validation"
	)
	var bad_offset: MatchTuningData = MatchTuningData.new().from_dict(
		{"id": "bad", "goal_kick_spot_offset_m": 20.0}
	)
	assert_false(
		registry._validate_tuning(bad_offset).is_empty(),
		"goal_kick_spot_offset_m > 16.5 must fail validation"
	)


# covers: AC-1
func test_ball_physics_touchline_exit_awards_throw_in_and_preserves_step() -> void:
	var config: MatchConfigData = _load_builtin_config(1)
	var physics: BallPhysics = BallPhysics.new()
	var players: Array[PlayerMatchData] = []
	var ball: BallSnapshotData = BallSnapshotData.new()
	ball.position = Vector2(0.1, 52.5)
	ball.velocity = Vector2(-10.0, 0.0)
	ball.last_touch_team_id = config.home_club.id

	var res: Dictionary = physics.step_with_result(ball, players, config, 1, FIXED_DT)
	assert_eq(res.get("scoring_team_id", ""), "")
	assert_eq(res.get("exit_type", ""), "throw_in")
	assert_eq(res.get("restart_team_id", ""), config.away_club.id)
	assert_almost_eq(res.get("spot_pos", Vector2.ZERO).x, 0.0, 0.01)

	# Empty last_touch_team_id falls back to defending team, so opponent gets throw_in
	var ball_empty: BallSnapshotData = BallSnapshotData.new()
	ball_empty.position = Vector2(config.tuning.pitch_width_m - 0.1, 20.0)
	ball_empty.velocity = Vector2(10.0, 0.0)
	ball_empty.last_touch_team_id = ""
	var res_empty: Dictionary = physics.step_with_result(ball_empty, players, config, 1, FIXED_DT)
	assert_eq(res_empty.get("exit_type", ""), "throw_in")
	assert_ne(res_empty.get("restart_team_id", ""), "")

	# Backward-compatible step() wrapper still returns scoring_team_id for goals
	var goal_ball: BallSnapshotData = BallSnapshotData.new()
	goal_ball.position = Vector2(config.tuning.pitch_width_m * 0.5, 0.1)
	goal_ball.velocity = Vector2(0.0, -10.0)
	var scorer: String = physics.step(goal_ball, players, config, 1, FIXED_DT)
	var expected_scorer: String = (
		config.home_club.id
		if MatchSides.defending_goal_y(config.away_club.id, config, 1) == 0.0
		else config.away_club.id
	)
	assert_eq(scorer, expected_scorer, "Goal inside mouth must score before exit check")


# covers: AC-1
func test_ball_physics_endline_exit_awards_corner_or_goal_kick() -> void:
	var config: MatchConfigData = _load_builtin_config(1)
	var physics: BallPhysics = BallPhysics.new()
	var players: Array[PlayerMatchData] = []
	var home_def_y: float = MatchSides.defending_goal_y(config.home_club.id, config, 1)
	var dir_y: float = -1.0 if home_def_y == 0.0 else 1.0
	var edge_y: float = 0.1 if home_def_y == 0.0 else config.tuning.pitch_length_m - 0.1

	# Defender last touch over own endline -> corner for attacking team
	var corner_ball: BallSnapshotData = BallSnapshotData.new()
	corner_ball.position = Vector2(12.0, edge_y)
	corner_ball.velocity = Vector2(0.0, dir_y * 10.0)
	corner_ball.last_touch_team_id = config.home_club.id
	var corner_res: Dictionary = physics.step_with_result(corner_ball, players, config, 1, FIXED_DT)
	assert_eq(corner_res.get("exit_type", ""), "corner")
	assert_eq(corner_res.get("restart_team_id", ""), config.away_club.id)
	assert_almost_eq(corner_res.get("spot_pos", Vector2.ZERO).x, 0.0, 0.01)

	# Attacker last touch over defending endline -> goal_kick for defending team
	var gk_ball: BallSnapshotData = BallSnapshotData.new()
	gk_ball.position = Vector2(12.0, edge_y)
	gk_ball.velocity = Vector2(0.0, dir_y * 10.0)
	gk_ball.last_touch_team_id = config.away_club.id
	var gk_res: Dictionary = physics.step_with_result(gk_ball, players, config, 1, FIXED_DT)
	assert_eq(gk_res.get("exit_type", ""), "goal_kick")
	assert_eq(gk_res.get("restart_team_id", ""), config.home_club.id)
	assert_almost_eq(
		gk_res.get("spot_pos", Vector2.ZERO).x, config.tuning.pitch_width_m * 0.5, 0.01
	)


# covers: AC-2
func test_match_flow_set_piece_transitions_and_half_clock_expiry() -> void:
	var config: MatchConfigData = _load_builtin_config(1)
	var flow: MatchFlow = MatchFlow.new()
	var state: MatchStateData = MatchStateData.new()
	state.ball = BallSnapshotData.new()
	flow.initialize(state)
	state.phase = "first_half"
	assert_not_null(state.set_piece, "MatchFlow.initialize must create set_piece state")
	assert_eq(state.half_number, 1)

	var spot: Vector2 = Vector2(0.0, 40.0)
	flow.begin_set_piece(state, "throw_in", config.home_club.id, "p1", spot)
	assert_eq(state.phase, "throw_in")
	assert_true(state.set_piece.active)
	assert_eq(state.set_piece.substate, "moving")
	assert_eq(state.ball.position, spot)

	var ev: MatchEventData = flow.complete_set_piece(state)
	assert_not_null(ev)
	assert_eq(ev.event_type, "throw_in")
	assert_eq(ev.primary_player_id, "p1")
	assert_false(state.set_piece.active)
	assert_eq(state.phase, "first_half")

	# Clock expiry during set piece setup transitions directly to half_time
	flow.begin_set_piece(state, "corner", config.away_club.id, "p2", Vector2.ZERO)
	state.clock_seconds = config.tuning.half_duration_sec - 0.01
	flow.step(state, FIXED_DT, config.tuning.half_duration_sec)
	assert_eq(state.phase, "half_time")
	assert_false(state.set_piece.active)


# covers: AC-3
func test_set_piece_logic_taker_selection_and_opponent_clearance() -> void:
	var config: MatchConfigData = _load_builtin_config(1)
	var engine: MatchEngine = MatchEngine.new()
	var rng: MatchRng = MatchRng.new(1)
	var state: MatchStateData = engine.start_match(config, rng)
	state.phase = "first_half"

	var logic: SetPieceLogic = SetPieceLogic.new()
	var spot: Vector2 = Vector2(0.0, 52.5)
	state.set_piece.active = true
	state.set_piece.restart_type = "throw_in"
	state.set_piece.team_id = config.home_club.id
	state.set_piece.spot_pos = spot
	var targets: Dictionary = logic.prepare_restart(
		state,
		config,
		1,
		{"exit_type": "throw_in", "restart_team_id": config.home_club.id, "spot_pos": spot}
	)
	assert_ne(state.set_piece.taker_player_id, "", "Throw in must assign a taker")
	assert_eq(targets.get(state.set_piece.taker_player_id, Vector2.ZERO), spot)
	for p: PlayerMatchData in state.players:
		if p.team_id != config.home_club.id:
			var opp_target: Vector2 = targets.get(p.player_id, p.position)
			assert_gte(
				opp_target.distance_to(spot),
				config.tuning.throw_in_opponent_clearance_m - 0.05,
				"Opponents must clear throw in spot"
			)

	# Goal kick must select GK and keep opponents outside penalty area
	var gk_spot: Vector2 = Vector2(
		config.tuning.pitch_width_m * 0.5, config.tuning.goal_kick_spot_offset_m
	)
	state.set_piece.restart_type = "goal_kick"
	state.set_piece.spot_pos = gk_spot
	var gk_targets: Dictionary = (
		logic
		. prepare_restart(
			state,
			config,
			1,
			{
				"exit_type": "goal_kick",
				"restart_team_id": config.home_club.id,
				"spot_pos": gk_spot,
			}
		)
	)
	var gk_taker: PlayerMatchData = null
	for p: PlayerMatchData in state.players:
		if p.player_id == state.set_piece.taker_player_id:
			gk_taker = p
			break
	assert_not_null(gk_taker)
	assert_eq(gk_taker.role_group, "GK", "Goal kick must select goalkeeper")
	var box_half_w: float = 20.16
	var center_x: float = config.tuning.pitch_width_m * 0.5
	var defended_goal_y: float = MatchSides.defending_goal_y(config.home_club.id, config, 1)
	var length: float = config.tuning.pitch_length_m
	for p: PlayerMatchData in state.players:
		if p.team_id != config.home_club.id:
			var t: Vector2 = gk_targets.get(p.player_id, p.position)
			var in_y_band: bool = t.y < 16.45 if defended_goal_y == 0.0 else t.y > length - 16.45
			var in_box: bool = absf(t.x - center_x) < box_half_w - 0.05 and in_y_band
			assert_false(in_box, "Opponents must stay outside penalty area on goal kick")


# covers: AC-3
func test_corner_attacker_positioning_and_gk_goal_kick_approach() -> void:
	var config: MatchConfigData = _load_builtin_config(1)
	var engine: MatchEngine = MatchEngine.new()
	var rng: MatchRng = MatchRng.new(1)
	var state: MatchStateData = engine.start_match(config, rng)
	state.phase = "first_half"

	var logic: SetPieceLogic = SetPieceLogic.new()
	var corner_spot: Vector2 = Vector2(config.tuning.pitch_width_m, 0.0)
	state.set_piece.active = true
	state.set_piece.restart_type = "corner"
	state.set_piece.team_id = config.home_club.id
	state.set_piece.spot_pos = corner_spot
	state.phase = "corner"
	var corner_targets: Dictionary = logic.prepare_restart(
		state,
		config,
		1,
		{"exit_type": "corner", "restart_team_id": config.home_club.id, "spot_pos": corner_spot},
		rng
	)
	var moved_into_box: int = 0
	var center_x: float = config.tuning.pitch_width_m * 0.5
	for p: PlayerMatchData in state.players:
		if p.team_id == config.home_club.id and p.player_id != state.set_piece.taker_player_id:
			var t: Vector2 = corner_targets.get(p.player_id, p.position)
			if absf(t.x - center_x) <= 12.0 and t.y <= 16.5:
				moved_into_box += 1
	assert_gt(moved_into_box, 0, "Attacking teammates must move into the box on corners")

	# Verify GoalkeeperLogic moves GK toward goal-kick spot_pos when brain_overrides are passed
	var gk_logic: GoalkeeperLogic = GoalkeeperLogic.new()
	var gk_player: PlayerMatchData = null
	for p: PlayerMatchData in state.players:
		if p.team_id == config.home_club.id and p.role_group == "GK":
			gk_player = p
			break
	assert_not_null(gk_player)
	var gk_spot: Vector2 = Vector2(center_x, config.tuning.pitch_length_m - 5.5)
	gk_player.position = Vector2(center_x + 4.0, config.tuning.pitch_length_m - 1.5)
	var start_dist: float = gk_player.position.distance_to(gk_spot)
	var gk_brain: PlayerBrainState = PlayerBrainState.new()
	gk_brain.reset(gk_spot)
	gk_brain.target_position = gk_spot
	gk_logic.step_movement(state.players, config, 0.25, {gk_player.player_id: gk_brain})
	assert_lt(
		gk_player.position.distance_to(gk_spot),
		start_dist,
		"GK must steer toward goal-kick spot_pos"
	)


# covers: AC-1
func test_simultaneous_xy_exit_prefers_endline() -> void:
	var config: MatchConfigData = _load_builtin_config(1)
	var physics: BallPhysics = BallPhysics.new()
	var ball: BallSnapshotData = BallSnapshotData.new()
	ball.position = Vector2(-0.5, -0.5)
	ball.velocity = Vector2(-5.0, -5.0)
	ball.last_touch_team_id = config.away_club.id
	var res: Dictionary = physics.step_with_result(ball, [], config, 1, 0.02)
	assert_eq(str(res.get("exit_type", "")), "corner")


# covers: AC-4
func test_set_piece_execution_timeout_safeguard_and_resume() -> void:
	var config: MatchConfigData = _load_builtin_config(1)
	var engine: MatchEngine = MatchEngine.new()
	var rng: MatchRng = MatchRng.new(2)
	var state: MatchStateData = engine.start_match(config, rng)
	state.phase = "first_half"

	var spot: Vector2 = Vector2(0.0, 52.5)
	var logic: SetPieceLogic = SetPieceLogic.new()
	state.set_piece.active = true
	state.set_piece.restart_type = "throw_in"
	state.set_piece.team_id = config.home_club.id
	state.set_piece.spot_pos = spot
	state.phase = "throw_in"
	logic.prepare_restart(
		state,
		config,
		1,
		{"exit_type": "throw_in", "restart_team_id": config.home_club.id, "spot_pos": spot}
	)
	# Force taker far away and expire timeout + ready delay
	for p: PlayerMatchData in state.players:
		if p.player_id == state.set_piece.taker_player_id:
			p.position = Vector2(40.0, 52.5)
			break
	state.set_piece.setup_elapsed_sec = config.tuning.set_piece_setup_timeout_sec
	state.set_piece.ready_elapsed_sec = config.tuning.set_piece_ready_delay_sec

	var executed: bool = logic.step_setup(state, {}, config, 1, FIXED_DT, rng)
	assert_true(executed, "Timeout safeguard must snap taker and execute restart")
	assert_gt(state.ball.velocity.length(), 0.0, "Restart must launch the ball")
	assert_gt(state.ball.kick_cooldown_ticks, 0, "Restart must apply kick cooldown")
	assert_gt(state.ball.position.x, 0.0, "Inward offset must keep ball inside touchline")


# covers: AC-6
func test_match_screen_phase_labels_for_set_pieces() -> void:
	var match_scene: PackedScene = load("res://scenes/match_screen.tscn")
	var screen: MatchScreen = add_child_autofree(match_scene.instantiate() as MatchScreen)
	await get_tree().process_frame
	assert_not_null(screen)
	assert_eq(screen._phase_text("throw_in"), "THROW IN")
	assert_eq(screen._phase_text("corner"), "CORNER")
	assert_eq(screen._phase_text("goal_kick"), "GOAL KICK")


# covers: AC-6, AC-7
func test_set_pieces_deterministic_replay_and_fast_sweep() -> void:
	var config_a: MatchConfigData = _load_builtin_config(7)
	var config_b: MatchConfigData = _load_builtin_config(7)
	var run_a: Dictionary = _run_match_ticks(config_a, 7, 1200)
	var run_b: Dictionary = _run_match_ticks(config_b, 7, 1200)
	var st_a: MatchStateData = run_a["state"]
	var st_b: MatchStateData = run_b["state"]
	assert_eq(st_a.ball.position, st_b.ball.position, "Replay ball position must match")
	assert_eq(st_a.phase, st_b.phase, "Replay phase must match")
	assert_eq(run_a["events"], run_b["events"], "Replay events must be bit identical")

	# Fast multi seed sweep (half_duration_sec = 120.0) across 2 seeds with zero deadlocks
	for seed_val: int in [1, 7]:
		var sweep_cfg: MatchConfigData = _load_builtin_config(seed_val)
		sweep_cfg.tuning.half_duration_sec = 120.0
		var res: Dictionary = _run_match_ticks(sweep_cfg, seed_val, 9500)
		var final_st: MatchStateData = res["state"]
		assert_eq(final_st.phase, "full_time", "Seed %d must reach full_time" % seed_val)
		assert_lte(
			float(res["max_setup_sec"]),
			(
				sweep_cfg.tuning.set_piece_setup_timeout_sec
				+ sweep_cfg.tuning.set_piece_ready_delay_sec
				+ 0.2
			),
			"Seed %d must never deadlock in set piece setup" % seed_val
		)


# covers: AC-3
func test_set_piece_opponent_clearance_preserves_valid_positions_and_gk() -> void:
	var config: MatchConfigData = _load_builtin_config(1)
	var engine: MatchEngine = MatchEngine.new()
	var state: MatchStateData = engine.start_match(config, MatchRng.new(1))
	state.phase = "first_half"
	var logic: SetPieceLogic = SetPieceLogic.new()
	var spot: Vector2 = Vector2(0.0, 52.5)
	var opp_gk: PlayerMatchData = null
	var far_def: PlayerMatchData = null
	var close_def: PlayerMatchData = null
	for p: PlayerMatchData in state.players:
		if p.team_id != config.away_club.id:
			continue
		if p.role_group == "GK":
			opp_gk = p
		elif far_def == null:
			far_def = p
		elif close_def == null:
			close_def = p
	opp_gk.position = Vector2(34.0, 103.0)
	far_def.position = Vector2(30.0, 52.5)
	close_def.position = Vector2(1.0, 52.5)
	state.set_piece.active = true
	state.set_piece.restart_type = "throw_in"
	state.set_piece.team_id = config.home_club.id
	state.set_piece.spot_pos = spot
	var targets: Dictionary = logic.prepare_restart(
		state,
		config,
		1,
		{"exit_type": "throw_in", "restart_team_id": config.home_club.id, "spot_pos": spot}
	)
	assert_eq(targets[opp_gk.player_id], opp_gk.position, "Opponent GK must stay near goal")
	assert_eq(
		targets[far_def.player_id], far_def.position, "Valid defender position must be preserved"
	)
	assert_gte(
		(targets[close_def.player_id] as Vector2).distance_to(spot),
		config.tuning.throw_in_opponent_clearance_m - 0.01,
		"Close opponent must be pushed to required clearance"
	)


# covers: AC-3
func test_set_piece_uses_slot_position_code_for_fb_taker_and_wing_target() -> void:
	var config: MatchConfigData = _load_builtin_config(1)
	var engine: MatchEngine = MatchEngine.new()
	var state: MatchStateData = engine.start_match(config, MatchRng.new(1))
	state.phase = "first_half"
	var fb_id: String = ""
	var cb_id: String = ""
	for slot: TacticalSlotData in config.home_setup.slots:
		if slot.position_code == "FB" and fb_id.is_empty():
			fb_id = slot.player_id
		elif slot.position_code == "CB" and cb_id.is_empty():
			cb_id = slot.player_id
	assert_ne(fb_id, "", "Builtin setup must have an FB slot")
	assert_ne(cb_id, "", "Builtin setup must have a CB slot")
	var spot: Vector2 = Vector2(0.0, 52.5)
	for p: PlayerMatchData in state.players:
		if p.team_id != config.home_club.id:
			continue
		if p.player_id == fb_id:
			p.position = Vector2(8.0, 52.5)
		elif p.player_id == cb_id:
			p.position = Vector2(3.0, 52.5)
		elif p.role_group != "GK":
			p.position = Vector2(30.0, 52.5)
	var logic: SetPieceLogic = SetPieceLogic.new()
	state.set_piece.active = true
	state.set_piece.restart_type = "throw_in"
	state.set_piece.team_id = config.home_club.id
	state.set_piece.spot_pos = spot
	logic.prepare_restart(
		state,
		config,
		1,
		{"exit_type": "throw_in", "restart_team_id": config.home_club.id, "spot_pos": spot}
	)
	assert_eq(
		state.set_piece.taker_player_id, fb_id, "Same-flank FB must take throw-in over closer CB"
	)

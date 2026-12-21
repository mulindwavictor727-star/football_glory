extends GutTest

## Covers spec 0005 execution layer: FSM kick outcomes, kick error scaling,
## stagger freeze in PlayerSteer, engine brain reset, goalkeeper save guards,
## tackle cooldowns, stamina-driven speed, and primary presser capping.


# covers: AC-4
func test_fsm_pass_releases_ball_and_registers_pending_pass() -> void:
	var config: MatchConfigData = _make_config()
	config.home_club.players = [_make_roster_player("passer", {"passing": 80})]
	var passer: PlayerMatchData = _make_player("passer", "home")
	passer.position = Vector2(34.0, 50.0)
	var receiver: PlayerMatchData = _make_player("recv", "home")
	receiver.position = Vector2(34.0, 40.0)
	var state: MatchStateData = _make_state([passer, receiver])
	state.ball.owner_player_id = passer.player_id
	state.ball.position = passer.position
	var brain: PlayerBrainState = PlayerBrainState.new()
	brain.reset(passer.position)
	var fsm: PlayerFsm = PlayerFsm.new()
	fsm.set_brains({"passer": brain, "recv": PlayerBrainState.new()})
	var decision: Dictionary = {
		"intent": "pass",
		"target_pos": receiver.position,
		"target_player_id": "recv",
		"score": 50.0,
	}

	fsm.apply_decision(passer, brain, decision, state, config, MatchRng.new(5))

	assert_eq(state.ball.owner_player_id, "", "Pass must release possession")
	var expected_speed: float = clampf(
		(
			PlayerFsm.PASS_ARRIVAL_SPEED_MPS
			+ config.tuning.ball_drag * passer.position.distance_to(receiver.position)
		),
		config.tuning.kick_speed_pass_mps,
		PlayerFsm.MAX_LONG_PASS_SPEED_MPS
	)
	assert_almost_eq(state.ball.velocity.length(), expected_speed, 0.5)
	assert_lt(state.ball.velocity.y, -5.0, "Pass should travel toward the receiver")
	assert_eq(state.ball.kick_cooldown_ticks, config.tuning.kick_cooldown_ticks)
	assert_eq(state.home_stats.passes, 1)
	var pending: Variant = state.ext.get("pending_pass", null)
	assert_true(pending is Dictionary)
	assert_eq(str((pending as Dictionary).get("target_id", "")), "recv")
	assert_eq(brain.fsm_state, "pass")


# covers: AC-4
func test_fsm_shoot_counts_shot_and_shots_on_target() -> void:
	var config: MatchConfigData = _make_config()
	config.home_club.players = [_make_roster_player("shooter", {"shooting": 90})]
	var shooter: PlayerMatchData = _make_player("shooter", "home")
	shooter.position = Vector2(34.0, 18.0)
	shooter.facing_dir = Vector2(0.0, -1.0)
	var state: MatchStateData = _make_state([shooter])
	state.ball.owner_player_id = shooter.player_id
	state.ball.position = shooter.position
	var brain: PlayerBrainState = PlayerBrainState.new()
	brain.reset(shooter.position)
	brain.target_position = Vector2(34.0, 0.0)
	var fsm: PlayerFsm = PlayerFsm.new()
	fsm.set_brains({"shooter": brain})
	var decision: Dictionary = {
		"intent": "shoot",
		"target_pos": Vector2(34.0, 0.0),
		"target_player_id": "",
		"score": 60.0,
	}

	fsm.apply_decision(shooter, brain, decision, state, config, MatchRng.new(9))

	assert_eq(state.ball.owner_player_id, "")
	assert_eq(state.home_stats.shots, 1)
	assert_eq(state.home_stats.shots_on_target, 1)
	assert_almost_eq(state.ball.velocity.length(), config.tuning.kick_speed_shot_mps, 0.5)


# covers: AC-4
func test_fsm_kick_error_grows_for_low_skill_and_low_stamina() -> void:
	var weak_mean: float = _mean_pass_kick_error({"passing": 10}, 20.0, 21)
	var strong_mean: float = _mean_pass_kick_error({"passing": 95, "composure": 90}, 100.0, 21)
	assert_gt(weak_mean, strong_mean * 3.0, "Weak, tired kicker must miss aim far more")


# covers: AC-4
func test_steer_freezes_staggered_player_until_cooldown_ends() -> void:
	var config: MatchConfigData = _make_builtin_config()
	var steer: PlayerSteer = PlayerSteer.new()
	var players: Array[PlayerMatchData] = steer.create_players(config, 1)
	var brains: Dictionary = {}
	var staggered: PlayerMatchData = null
	for player: PlayerMatchData in players:
		var brain: PlayerBrainState = PlayerBrainState.new()
		brain.reset(player.position)
		brains[player.player_id] = brain
		if (
			staggered == null
			and player.team_id == config.home_club_id
			and player.role_group != "GK"
		):
			staggered = player
	assert_not_null(staggered)
	var brain: PlayerBrainState = brains[staggered.player_id]
	brain.stagger_ticks = 4
	brain.fsm_state = "press"
	brain.target_position = staggered.position + Vector2(30.0, 0.0)
	var start_pos: Vector2 = staggered.position

	for _i in range(4):
		steer.step_movement(players, brains, config, 1.0 / 30.0)

	assert_eq(staggered.position, start_pos, "Staggered player must not move")
	assert_eq(brain.stagger_ticks, 0)
	assert_eq(staggered.state, "press", "Display state should return to the FSM state")

	steer.step_movement(players, brains, config, 1.0 / 30.0)
	assert_ne(staggered.position, start_pos, "Movement resumes once stagger ends")


# covers: AC-1
func test_engine_clears_intents_and_resets_positions_on_halftime_resume() -> void:
	var config: MatchConfigData = _make_builtin_config()
	var engine: MatchEngine = MatchEngine.new()
	var state: MatchStateData = engine.start_match(config, MatchRng.new(config.master_seed))
	for tick: int in range(1, 16):
		engine.step_tick(1.0 / 30.0, tick % 3 == 0)
	var live_intents: int = 0
	for player: PlayerMatchData in state.players:
		if not player.intent.is_empty():
			live_intents += 1
	assert_gt(live_intents, 0, "AI ticks must populate intents before half time")

	state.clock_seconds = config.tuning.half_duration_sec - 0.001
	engine.step_tick(1.0 / 30.0, false)
	assert_eq(state.phase, "half_time")
	assert_true(engine.resume_from_halftime())

	for player: PlayerMatchData in state.players:
		assert_eq(player.intent, "", "Kickoff reset must clear stale intents")
	assert_eq(state.phase, "kickoff_ready")


# covers: AC-5
func test_engine_ignores_shots_that_are_slow_or_out_of_reach() -> void:
	var config: MatchConfigData = _make_builtin_config()
	var engine: MatchEngine = MatchEngine.new()
	var state: MatchStateData = engine.start_match(config, MatchRng.new(4))
	state.phase = "first_half"
	var gk: PlayerMatchData = null
	for player: PlayerMatchData in state.players:
		if player.role_group == "GK" and player.team_id == config.home_club_id:
			gk = player
	assert_not_null(gk)

	gk.position = Vector2(34.0, 100.0)
	state.ball.position = Vector2(34.0, 99.6)
	state.ball.velocity = Vector2(0.0, 5.0)
	state.ball.owner_player_id = ""
	engine.step_tick(1.0 / 30.0, false)
	assert_eq(state.home_stats.saves, 0, "Slow balls must not trigger saves")
	assert_eq(
		state.ball.owner_player_id,
		gk.player_id,
		"A slow ball near the keeper is collected, not saved"
	)

	state.ball.position = Vector2(20.0, 99.0)
	state.ball.owner_player_id = ""
	var to_goal: Vector2 = Vector2(34.0, 105.0) - state.ball.position
	state.ball.velocity = to_goal.normalized() * 20.0
	engine.step_tick(1.0 / 30.0, false)
	assert_eq(state.home_stats.saves, 0, "Balls outside save reach must not trigger saves")
	assert_eq(state.ball.owner_player_id, "")


# covers: AC-5
func test_engine_goalkeeper_save_rolls_on_fast_shot_before_capture() -> void:
	var config: MatchConfigData = _make_builtin_config()
	var engine: MatchEngine = MatchEngine.new()
	var state: MatchStateData = engine.start_match(config, MatchRng.new(4))
	state.phase = "first_half"
	var gk: PlayerMatchData = null
	for player: PlayerMatchData in state.players:
		if player.role_group == "GK" and player.team_id == config.home_club_id:
			gk = player
	assert_not_null(gk)

	# A 20 m/s shot exceeds ball_max_control_speed_mps, so radius capture
	# cannot resolve it; only the goalkeeper save roll decides the outcome.
	var saved: bool = false
	for _attempt in range(12):
		gk.position = Vector2(34.0, 102.0)
		state.ball.position = Vector2(34.0, 100.0)
		state.ball.velocity = Vector2(0.0, 20.0)
		state.ball.owner_player_id = ""
		engine._gk_save_resolved = false
		engine.step_tick(1.0 / 30.0, false)
		if state.home_stats.saves > 0 or state.ball.owner_player_id == gk.player_id:
			saved = true
			break

	assert_true(saved, "Fast shot near the keeper must produce a save or catch")
	assert_gt(state.home_stats.saves, 0, "Save outcome must increment the saves stat")


# covers: AC-1
func test_engine_resets_player_brains_after_goal_kickoff() -> void:
	var config: MatchConfigData = _make_builtin_config()
	var engine: MatchEngine = MatchEngine.new()
	var state: MatchStateData = engine.start_match(config, MatchRng.new(config.master_seed))
	state.phase = "first_half"
	var dirty_brain: PlayerBrainState = null
	for player: PlayerMatchData in state.players:
		var brain: PlayerBrainState = engine._brains.get(player.player_id)
		if brain != null and dirty_brain == null and player.role_group != "GK":
			dirty_brain = brain
	assert_not_null(dirty_brain)
	dirty_brain.stagger_ticks = 9
	dirty_brain.tackle_cooldown_ticks = 9
	dirty_brain.action_cooldown_ticks = 9
	dirty_brain.current_intent = "press"
	dirty_brain.fsm_state = "press"
	dirty_brain.target_position = Vector2(1.0, 1.0)

	# Score directly into the y = 0 goal mouth (home attacks up in half 1).
	state.ball.position = Vector2(34.0, 0.4)
	state.ball.velocity = Vector2(0.0, -25.0)
	state.ball.owner_player_id = ""
	var events: Array[MatchEventData] = engine.step_tick(1.0 / 30.0, false)
	assert_eq(state.phase, "goal_scored")
	assert_true(events.any(func(e: MatchEventData) -> bool: return e.event_type == "goal"))

	var guard: int = 0
	while guard < 120 and state.phase != "kickoff_ready":
		guard += 1
		engine.step_tick(1.0 / 30.0, false)
	assert_eq(state.phase, "kickoff_ready")

	for brain: PlayerBrainState in engine._brains.values():
		assert_eq(brain.stagger_ticks, 0)
		assert_eq(brain.tackle_cooldown_ticks, 0)
		assert_eq(brain.action_cooldown_ticks, 0)
		assert_eq(brain.current_intent, "")
		assert_eq(brain.fsm_state, "hold_shape")


# covers: AC-3
func test_off_ball_players_do_not_converge_on_loose_ball() -> void:
	var config: MatchConfigData = _make_builtin_config()
	var engine: MatchEngine = MatchEngine.new()
	var state: MatchStateData = engine.start_match(config, MatchRng.new(config.master_seed))
	state.phase = "first_half"
	state.ball.owner_player_id = ""
	state.ball.position = Vector2(16.0, 38.0)
	engine.step_tick(1.0 / 30.0, true)

	var ball_targets_home: int = 0
	var ball_targets_away: int = 0
	for player: PlayerMatchData in state.players:
		if player.role_group == "GK":
			continue
		if player.target_position.distance_to(state.ball.position) <= 2.0:
			if player.team_id == config.home_club_id:
				ball_targets_home += 1
			else:
				ball_targets_away += 1

	assert_lte(ball_targets_home, 1, "At most one home outfielder may target a loose ball")
	assert_lte(ball_targets_away, 1, "At most one away outfielder may target a loose ball")


# covers: AC-2, AC-3
func test_engine_caps_pressers_to_primary_plus_cover_per_team() -> void:
	var config: MatchConfigData = _make_builtin_config()
	var engine: MatchEngine = MatchEngine.new()
	var state: MatchStateData = engine.start_match(config, MatchRng.new(config.master_seed))
	state.phase = "first_half"

	var total_presses: int = 0
	var guard: int = 0
	var max_allowed: int = 1 + config.tuning.press_support_cap
	while guard < 300:
		guard += 1
		engine.step_tick(1.0 / 30.0, guard % 3 == 0)
		if guard % 3 != 0:
			continue
		var press_home: int = 0
		var press_away: int = 0
		for player: PlayerMatchData in state.players:
			if player.intent != "press":
				continue
			if player.team_id == config.home_club_id:
				press_home += 1
			else:
				press_away += 1
		assert_lte(
			press_home,
			max_allowed,
			"At most 1 primary + press_support_cap cover pressers per team per AI tick"
		)
		assert_lte(
			press_away,
			max_allowed,
			"At most 1 primary + press_support_cap cover pressers per team per AI tick"
		)
		total_presses += press_home + press_away

	assert_gt(total_presses, 0, "Some pressing must occur")


# covers: AC-4
func test_stamina_drains_while_sprinting_and_recovers_while_holding() -> void:
	var config: MatchConfigData = _make_builtin_config()
	var steer: PlayerSteer = PlayerSteer.new()
	var players: Array[PlayerMatchData] = steer.create_players(config, 1)
	var brains: Dictionary = {}
	var sprinter: PlayerMatchData = null
	for player: PlayerMatchData in players:
		if player.role_group == "GK":
			continue
		var brain: PlayerBrainState = PlayerBrainState.new()
		brain.reset(player.position)
		brains[player.player_id] = brain
		if sprinter == null and player.team_id == config.home_club_id:
			sprinter = player
	assert_not_null(sprinter)

	var brain: PlayerBrainState = brains[sprinter.player_id]
	brain.fsm_state = "press"
	brain.target_position = sprinter.position + Vector2(30.0, 0.0)
	var start_stamina: float = sprinter.stamina
	for _i in range(60):
		steer.step_movement(players, brains, config, 1.0 / 30.0)
	assert_lt(sprinter.stamina, start_stamina, "Sprinting must drain stamina")

	var drained: float = sprinter.stamina
	brain.fsm_state = "hold_shape"
	brain.target_position = sprinter.position
	for _i in range(120):
		steer.step_movement(players, brains, config, 1.0 / 30.0)
	assert_gt(sprinter.stamina, drained, "Holding shape must recover stamina")


# covers: AC-1
func test_perception_teammates_alone_do_not_raise_pressure() -> void:
	var config: MatchConfigData = _make_config()
	config.home_club.players = [_make_roster_player("home_p1", {"vision": 60})]
	var player: PlayerMatchData = _make_player("home_p1", "home")
	player.position = Vector2(34.0, 50.0)
	player.facing_dir = Vector2(1.0, 0.0)
	var teammate_a: PlayerMatchData = _make_player("home_p2", "home")
	teammate_a.position = Vector2(38.0, 50.0)
	var teammate_b: PlayerMatchData = _make_player("home_p3", "home")
	teammate_b.position = Vector2(30.0, 46.0)
	var state: MatchStateData = _make_state([player, teammate_a, teammate_b])
	var brain: PlayerBrainState = PlayerBrainState.new()
	brain.reset(player.position)

	var frame: PerceptionFrame = PlayerPerception.new().build_frame(player, brain, state, config)

	assert_eq(frame.visible_teammates.size(), 2)
	assert_eq(frame.visible_opponents.size(), 0)
	assert_eq(frame.pressure_score, 0.0, "Teammates must not count as pressure")
	assert_eq(frame.nearest_opponent_dist_m, 9999.0)


# covers: AC-5
func test_fsm_failed_tackle_still_sets_cooldown() -> void:
	var config: MatchConfigData = _make_config()
	var challenger: PlayerMatchData = _make_player("tackler", "home")
	challenger.position = Vector2(40.0, 50.0)
	var carrier: PlayerMatchData = _make_player("carrier", "away")
	carrier.position = Vector2(41.0, 50.0)
	var state: MatchStateData = _make_state([challenger, carrier])
	state.ball.owner_player_id = carrier.player_id
	state.ball.position = carrier.position
	var brain: PlayerBrainState = PlayerBrainState.new()
	brain.reset(challenger.position)
	var fsm: PlayerFsm = PlayerFsm.new()
	fsm.set_brains({"tackler": brain, "carrier": PlayerBrainState.new()})
	var decision: Dictionary = {
		"intent": "press",
		"target_pos": carrier.position,
		"target_player_id": "",
		"score": 50.0,
	}

	# Missing roster data forces the duel to fail deterministically.
	fsm.apply_decision(challenger, brain, decision, state, config, MatchRng.new(11))

	assert_eq(state.ball.owner_player_id, "carrier", "Failed duel keeps possession")
	assert_eq(
		brain.tackle_cooldown_ticks,
		config.tuning.tackle_cooldown_ticks,
		"Failed tackles must still start the cooldown"
	)
	assert_eq(state.home_stats.tackles, 0)

	var tackles_before: int = state.home_stats.tackles
	fsm.apply_decision(challenger, brain, decision, state, config, MatchRng.new(11))
	assert_eq(
		state.home_stats.tackles, tackles_before, "Cooldown must block an immediate second attempt"
	)


# covers: AC-5
func test_fsm_goalkeeper_carrier_cannot_be_tackled() -> void:
	var config: MatchConfigData = _make_config()
	config.away_club.players = [
		_make_roster_player("gk", {"reflexes": 90, "handling": 90, "distribution": 60})
	]
	var keeper: PlayerMatchData = _make_player("gk", "away")
	keeper.role_group = "GK"
	keeper.position = Vector2(34.0, 8.0)
	var challenger: PlayerMatchData = _make_player("tackler", "home")
	challenger.position = Vector2(34.0, 9.5)
	var state: MatchStateData = _make_state([keeper, challenger])
	state.ball.owner_player_id = keeper.player_id
	state.ball.position = keeper.position
	var keeper_brain: PlayerBrainState = PlayerBrainState.new()
	keeper_brain.reset(keeper.position)
	var brain: PlayerBrainState = PlayerBrainState.new()
	brain.reset(challenger.position)
	var fsm: PlayerFsm = PlayerFsm.new()
	fsm.set_brains({"gk": keeper_brain, "tackler": brain})
	var decision: Dictionary = {
		"intent": "press",
		"target_pos": keeper.position,
		"target_player_id": "",
		"score": 50.0,
	}
	var rng: MatchRng = MatchRng.new(21)

	for _i in range(10):
		brain.tackle_cooldown_ticks = maxi(brain.tackle_cooldown_ticks - 1, 0)
		fsm.apply_decision(challenger, brain, decision, state, config, rng)

	assert_eq(state.ball.owner_player_id, "gk", "Goalkeeper possession is untackleable")
	assert_eq(state.home_stats.tackles, 0)


# covers: AC-4
func test_steer_low_stamina_reduces_sprint_speed() -> void:
	var config: MatchConfigData = _make_builtin_config()
	var steer: PlayerSteer = PlayerSteer.new()
	var players: Array[PlayerMatchData] = steer.create_players(config, 1)
	var brains: Dictionary = {}
	var runner: PlayerMatchData = null
	for player: PlayerMatchData in players:
		var brain: PlayerBrainState = PlayerBrainState.new()
		brain.reset(player.position)
		brains[player.player_id] = brain
		if runner == null and player.team_id == config.home_club_id and player.role_group != "GK":
			runner = player
	assert_not_null(runner)
	var brain: PlayerBrainState = brains[runner.player_id]
	brain.fsm_state = "press"
	brain.target_position = runner.position + Vector2(0.0, -20.0)

	runner.stamina = 100.0
	var start_pos: Vector2 = runner.position
	steer.step_movement(players, brains, config, 1.0 / 30.0)
	var fresh_displacement: float = runner.position.distance_to(start_pos)

	runner.position = start_pos
	runner.stamina = 10.0
	steer.step_movement(players, brains, config, 1.0 / 30.0)
	var tired_displacement: float = runner.position.distance_to(start_pos)

	assert_gt(fresh_displacement, 0.0)
	assert_lt(
		tired_displacement,
		fresh_displacement * 0.85,
		"Low stamina must visibly slow sprint movement"
	)


# covers: AC-3, AC-5
func test_engine_rebound_shot_resets_gk_save_resolved_and_credits_shooter() -> void:
	var config: MatchConfigData = _make_config()
	config.home_club.players = [_make_roster_player("home_gk", {"reflexes": 95, "handling": 95})]
	config.away_club.players = [
		_make_roster_player("away_shooter", {"shooting": 90}),
		_make_roster_player("away_decoy", {"shooting": 50}),
	]
	var engine: MatchEngine = MatchEngine.new()
	var state: MatchStateData = _make_state([])
	var gk: PlayerMatchData = _make_player("home_gk", "home")
	gk.role_group = "GK"
	gk.position = Vector2(34.0, 103.0)
	var shooter: PlayerMatchData = _make_player("away_shooter", "away")
	shooter.position = Vector2(34.0, 95.0)
	var decoy: PlayerMatchData = _make_player("away_decoy", "away")
	decoy.position = Vector2(34.0, 104.0)
	state.players = [gk, shooter, decoy]
	state.phase = "first_half"
	state.ball.owner_player_id = shooter.player_id
	state.ball.position = shooter.position
	engine._config = config
	engine._state = state
	engine._rng = MatchRng.new(12)
	engine._gk_save_resolved = true
	engine._resolved_kick_seq = 0

	var brain: PlayerBrainState = PlayerBrainState.new()
	brain.reset(shooter.position)
	engine._brains = {
		"home_gk": PlayerBrainState.new(),
		"away_shooter": brain,
		"away_decoy": PlayerBrainState.new(),
	}
	engine._player_fsm.set_brains(engine._brains)
	engine._player_fsm.apply_decision(
		shooter,
		brain,
		{
			"intent": "shoot",
			"target_pos": Vector2(34.0, 105.0),
			"target_player_id": "",
			"score": 90.0
		},
		state,
		config,
		engine._rng
	)
	state.ball.position = Vector2(34.0, 102.0)
	state.ball.velocity = Vector2(0.0, 25.0)
	engine._try_goalkeeper_saves()
	assert_eq(
		engine._resolved_kick_seq,
		int(state.ext.get("kick_seq", 0)),
		"New shot kick must reset GK save resolution and trigger a save check"
	)
	state.ball.owner_player_id = ""
	state.ball.last_touch_player_id = shooter.player_id
	assert_eq(
		engine._resolve_scorer_id("away"),
		shooter.player_id,
		"Goal scorer must be the shooter who last touched the ball, not a closer teammate"
	)


func _mean_pass_kick_error(attrs: Dictionary, stamina: float, kicks: int) -> float:
	var config: MatchConfigData = _make_config()
	config.home_club.players = [_make_roster_player("kicker", attrs)]
	var kicker: PlayerMatchData = _make_player("kicker", "home")
	kicker.position = Vector2(34.0, 50.0)
	kicker.stamina = stamina
	var receiver: PlayerMatchData = _make_player("recv", "home")
	receiver.position = Vector2(34.0, 40.0)
	var state: MatchStateData = _make_state([kicker, receiver])
	var brain: PlayerBrainState = PlayerBrainState.new()
	brain.reset(kicker.position)
	var fsm: PlayerFsm = PlayerFsm.new()
	fsm.set_brains({"kicker": brain, "recv": PlayerBrainState.new()})
	var rng: MatchRng = MatchRng.new(77)
	var expected: Vector2 = (receiver.position - kicker.position).normalized()
	var total_error: float = 0.0
	var decision: Dictionary = {
		"intent": "pass",
		"target_pos": receiver.position,
		"target_player_id": "recv",
		"score": 0.0,
	}
	for _i in range(kicks):
		state.ball.owner_player_id = kicker.player_id
		state.ball.position = kicker.position
		state.ball.kick_cooldown_ticks = 0
		fsm.apply_decision(kicker, brain, decision, state, config, rng)
		total_error += absf(state.ball.velocity.normalized().angle_to(expected))
	return total_error / float(kicks)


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


func _make_state(players: Array[PlayerMatchData]) -> MatchStateData:
	var state: MatchStateData = MatchStateData.new()
	state.phase = "first_half"
	state.players = players
	state.ball = BallSnapshotData.new()
	state.ball.position = Vector2(34.0, 50.0)
	state.home_stats = TeamMatchStatsData.new()
	state.away_stats = TeamMatchStatsData.new()
	return state


func _make_player(player_id: String, team_id: String) -> PlayerMatchData:
	var player: PlayerMatchData = PlayerMatchData.new()
	player.player_id = player_id
	player.team_id = team_id
	return player


func _make_roster_player(player_id: String, attrs: Dictionary) -> PlayerData:
	var gk_keys: Array[String] = ["reflexes", "handling", "distribution"]
	var personality_keys: Array[String] = [
		"creative",
		"aggressive",
		"cautious",
		"team_oriented",
		"determined",
		"composed",
		"tactical_awareness",
	]
	var outfield: Dictionary = {}
	var gk: Dictionary = {}
	var personality: Dictionary = {}
	for key: String in attrs:
		if key in gk_keys:
			gk[key] = attrs[key]
		elif key in personality_keys:
			personality[key] = attrs[key]
		else:
			outfield[key] = attrs[key]
	return (
		PlayerData
		. new()
		. from_dict(
			{
				"id": player_id,
				"shirt_number": 9,
				"outfield_attrs": outfield,
				"gk_attrs": gk,
				"personality": personality,
			}
		)
	)

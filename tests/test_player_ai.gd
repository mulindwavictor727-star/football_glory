extends GutTest

## Covers spec 0005: perception, UtilityAi, FSM, duels, stamina, and seeded
## match balance for autonomous player AI.


# covers: AC-1
func test_perception_cone_and_awareness_bubble() -> void:
	var config: MatchConfigData = _make_config()
	var player: PlayerMatchData = _make_player("home_p1", "home")
	player.position = Vector2(30.0, 50.0)
	player.facing_dir = Vector2(1.0, 0.0)
	var in_cone: PlayerMatchData = _make_player("away_a", "away")
	in_cone.position = Vector2(40.0, 50.0)
	var behind_far: PlayerMatchData = _make_player("away_b", "away")
	behind_far.position = Vector2(20.0, 50.0)
	var behind_close: PlayerMatchData = _make_player("away_c", "away")
	behind_close.position = Vector2(27.0, 50.0)
	var state: MatchStateData = _make_state([player, in_cone, behind_far, behind_close])
	var brain: PlayerBrainState = PlayerBrainState.new()
	brain.reset(player.position)

	var frame: PerceptionFrame = PlayerPerception.new().build_frame(player, brain, state, config)

	assert_true(_frame_has(frame.visible_opponents, "away_a"), "Cone opponent must be visible")
	assert_true(_frame_has(frame.visible_opponents, "away_c"), "Bubble opponent must be visible")
	assert_false(
		_frame_has(frame.visible_opponents, "away_b"), "Hidden opponent must not be visible"
	)
	assert_almost_eq(frame.nearest_opponent_dist_m, 3.0, 0.001)


# covers: AC-1
func test_perception_vision_attribute_scales_visible_range() -> void:
	var config: MatchConfigData = _make_config()
	config.home_club.players = [_make_roster_player("home_p1", {"vision": 95})]
	var player: PlayerMatchData = _make_player("home_p1", "home")
	player.position = Vector2(30.0, 50.0)
	player.facing_dir = Vector2(1.0, 0.0)
	var far_opponent: PlayerMatchData = _make_player("away_a", "away")
	far_opponent.position = Vector2(58.0, 50.0)
	var state: MatchStateData = _make_state([player, far_opponent])
	var brain: PlayerBrainState = PlayerBrainState.new()
	brain.reset(player.position)

	var frame: PerceptionFrame = PlayerPerception.new().build_frame(player, brain, state, config)
	assert_true(_frame_has(frame.visible_opponents, "away_a"), "High vision must see 28m")

	config.home_club.players[0].outfield_attrs.vision = 5
	brain.reset(player.position)
	frame = PlayerPerception.new().build_frame(player, brain, state, config)
	assert_false(_frame_has(frame.visible_opponents, "away_a"), "Low vision must not see 28m")


# covers: AC-1
func test_perception_ball_memory_decays_after_memory_window() -> void:
	var config: MatchConfigData = _make_config()
	var player: PlayerMatchData = _make_player("home_p1", "home")
	player.position = Vector2(30.0, 50.0)
	player.facing_dir = Vector2(1.0, 0.0)
	var state: MatchStateData = _make_state([player])
	state.ball.position = Vector2(40.0, 50.0)
	var brain: PlayerBrainState = PlayerBrainState.new()
	brain.reset(player.position)
	var perception: PlayerPerception = PlayerPerception.new()

	var frame: PerceptionFrame = perception.build_frame(player, brain, state, config)
	assert_true(frame.ball_visible)
	assert_eq(frame.known_ball_pos, Vector2(40.0, 50.0))
	assert_eq(brain.ball_memory_age_sec, 0.0)

	state.ball.position = Vector2(20.0, 90.0)
	state.ball.velocity = Vector2(0.0, -8.0)
	var ticks_needed: int = int(config.tuning.memory_decay_sec * config.tuning.ai_tick_hz) + 2
	for _i in range(ticks_needed):
		frame = perception.build_frame(player, brain, state, config)

	assert_false(frame.ball_visible, "Ball behind player must leave vision")
	assert_gt(brain.ball_memory_age_sec, config.tuning.memory_decay_sec)
	assert_ne(frame.known_ball_pos, state.ball.position, "Stale memory must not track live ball")


# covers: AC-2
func test_utility_ai_prefers_shoot_for_clinical_finisher_in_range() -> void:
	var config: MatchConfigData = _make_config()
	config.home_club.players = [
		_make_roster_player(
			"home_p1", {"shooting": 95, "dribbling": 15, "ball_control": 15, "composure": 85}
		)
	]
	var shooter: PlayerMatchData = _make_player("home_p1", "home")
	shooter.position = Vector2(34.0, 18.0)
	shooter.facing_dir = Vector2(0.0, -1.0)
	var state: MatchStateData = _make_state([shooter])
	state.ball.owner_player_id = shooter.player_id
	var brain: PlayerBrainState = PlayerBrainState.new()
	brain.reset(shooter.position)
	var frame: PerceptionFrame = PerceptionFrame.new()
	frame.known_ball_pos = state.ball.position
	frame.open_space_dir = Vector2(0.0, -1.0)

	var decision: Dictionary = UtilityAi.new().choose_action(
		shooter, config.home_club.players[0], brain, frame, state, config, false
	)

	assert_eq(decision["intent"], "shoot")
	assert_almost_eq(float((decision["target_pos"] as Vector2).y), 0.0, 0.001)


# covers: AC-2
func test_utility_ai_pressured_carrier_prefers_open_pass() -> void:
	var config: MatchConfigData = _make_config()
	config.home_club.players = [
		_make_roster_player("home_p1", {"passing": 85, "vision": 75, "shooting": 30}),
		_make_roster_player("home_p2", {}),
	]
	config.away_club.players = [_make_roster_player("away_p1", {})]
	var carrier: PlayerMatchData = _make_player("home_p1", "home")
	carrier.position = Vector2(34.0, 70.0)
	carrier.facing_dir = Vector2(0.0, -1.0)
	var receiver: PlayerMatchData = _make_player("home_p2", "home")
	receiver.position = Vector2(36.0, 52.0)
	var state: MatchStateData = _make_state([carrier, receiver])
	state.ball.owner_player_id = carrier.player_id
	var brain: PlayerBrainState = PlayerBrainState.new()
	brain.reset(carrier.position)
	var frame: PerceptionFrame = PerceptionFrame.new()
	frame.known_ball_pos = state.ball.position
	frame.pressure_score = 3.0
	frame.open_space_dir = Vector2(0.0, -1.0)
	frame.visible_teammates = [receiver]

	var decision: Dictionary = UtilityAi.new().choose_action(
		carrier, config.home_club.players[0], brain, frame, state, config, false
	)

	assert_eq(decision["intent"], "pass")
	assert_eq(decision["target_player_id"], "home_p2")


# covers: AC-2, AC-3
func test_utility_ai_hysteresis_and_commit_cooldown_prevent_oscillation() -> void:
	var config: MatchConfigData = _make_config()
	var defender: PlayerMatchData = _make_player("home_p1", "home")
	defender.position = Vector2(34.0, 60.0)
	defender.facing_dir = Vector2(0.0, -1.0)
	var opponent: PlayerMatchData = _make_player("away_p1", "away")
	opponent.position = Vector2(34.0, 10.0)
	var state: MatchStateData = _make_state([defender, opponent])
	state.ball.owner_player_id = opponent.player_id
	state.ball.position = opponent.position
	var brain: PlayerBrainState = PlayerBrainState.new()
	brain.reset(defender.position)
	brain.current_intent = "hold_shape"
	var roster: PlayerData = _make_roster_player("home_p1", {})
	var frame: PerceptionFrame = PerceptionFrame.new()
	frame.known_ball_pos = state.ball.position
	frame.open_space_dir = Vector2(0.0, -1.0)
	frame.visible_opponents = [opponent]

	var utility: UtilityAi = UtilityAi.new()
	var first: Dictionary = utility.choose_action(
		defender, roster, brain, frame, state, config, false
	)
	assert_eq(first["intent"], "hold_shape", "Hysteresis must keep the current intent")

	brain.action_cooldown_ticks = 3
	var second: Dictionary = utility.choose_action(
		defender, roster, brain, frame, state, config, false
	)
	assert_eq(second["intent"], "hold_shape", "Commit cooldown must block flips")

	brain.current_intent = ""
	brain.action_cooldown_ticks = 0
	var third: Dictionary = utility.choose_action(
		defender, roster, brain, frame, state, config, false
	)
	assert_eq(third["intent"], "mark", "Fresh decision must pick the best intent")


# covers: AC-5
func test_duel_resolver_tackle_probability_tracks_attributes() -> void:
	var config: MatchConfigData = _make_config()
	var strong_data: PlayerData = _make_roster_player(
		"strong", {"tackling": 95, "strength": 90, "composure": 80}
	)
	var weak_data: PlayerData = _make_roster_player(
		"weak", {"dribbling": 95, "ball_control": 90, "composure": 85, "strength": 85}
	)
	var challenger: PlayerMatchData = _make_player("strong", "home")
	var carrier: PlayerMatchData = _make_player("weak", "away")
	var rng: MatchRng = MatchRng.new(7)
	var wins: int = 0
	var attempts: int = 60
	for _i in range(attempts):
		if DuelResolver.new().resolve_tackle(
			challenger, carrier, strong_data, weak_data, config.tuning, rng
		):
			wins += 1
	var win_rate: float = float(wins) / float(attempts)
	assert_gt(win_rate, 0.3, "Strong tackler should win a meaningful share of duels")
	assert_lt(win_rate, 0.95, "Even a strong tackler must sometimes lose")


# covers: AC-5
func test_fsm_tackle_transfers_possession_and_staggers_carrier() -> void:
	var config: MatchConfigData = _make_config()
	config.tuning.stagger_cooldown_ticks = 18
	config.tuning.tackle_cooldown_ticks = 15
	config.home_club.players = [
		_make_roster_player("tackler", {"tackling": 99, "strength": 99, "composure": 99})
	]
	config.away_club.players = [
		_make_roster_player(
			"carrier", {"dribbling": 1, "ball_control": 1, "composure": 1, "strength": 1}
		)
	]
	var challenger: PlayerMatchData = _make_player("tackler", "home")
	challenger.position = Vector2(40.0, 50.0)
	var carrier: PlayerMatchData = _make_player("carrier", "away")
	carrier.position = Vector2(41.0, 50.0)
	var state: MatchStateData = _make_state([challenger, carrier])
	state.ball.owner_player_id = carrier.player_id
	state.ball.position = carrier.position
	var challenger_brain: PlayerBrainState = PlayerBrainState.new()
	challenger_brain.reset(challenger.position)
	var carrier_brain: PlayerBrainState = PlayerBrainState.new()
	carrier_brain.reset(carrier.position)
	var brains: Dictionary = {
		"tackler": challenger_brain,
		"carrier": carrier_brain,
	}
	var fsm: PlayerFsm = PlayerFsm.new()
	fsm.set_brains(brains)
	var decision: Dictionary = {
		"intent": "press",
		"target_pos": carrier.position,
		"target_player_id": "",
		"score": 50.0,
	}

	var won: bool = false
	var rng: MatchRng = MatchRng.new(11)
	var guard: int = 0
	while guard < 40 and not won:
		guard += 1
		challenger_brain.tackle_cooldown_ticks = maxi(challenger_brain.tackle_cooldown_ticks - 1, 0)
		fsm.apply_decision(challenger, challenger_brain, decision, state, config, rng)
		won = state.ball.owner_player_id == "tackler"

	assert_true(won, "Dominant tackler must eventually win the duel")
	assert_eq(carrier_brain.stagger_ticks, config.tuning.stagger_cooldown_ticks)
	assert_eq(carrier.state, "stagger")
	assert_eq(
		carrier_brain.fsm_state,
		"hold_shape",
		"Staggered carrier must return to a neutral FSM state after recovery"
	)
	assert_eq(state.home_stats.tackles, 1)
	assert_eq(challenger_brain.tackle_cooldown_ticks, config.tuning.tackle_cooldown_ticks)


# covers: AC-5
func test_duel_resolver_gk_save_outcomes() -> void:
	var config: MatchConfigData = _make_config()
	var gk_data: PlayerData = _make_roster_player(
		"gk", {"reflexes": 90, "handling": 90, "distribution": 60}
	)
	var gk: PlayerMatchData = _make_player("gk", "home")
	gk.role_group = "GK"
	gk.position = Vector2(34.0, 101.0)
	var ball: BallSnapshotData = BallSnapshotData.new()
	ball.position = Vector2(34.0, 99.0)
	ball.velocity = Vector2(0.0, -20.0)
	var rng: MatchRng = MatchRng.new(3)

	var saves: int = 0
	var goals: int = 0
	for _i in range(50):
		var outcome: String = DuelResolver.new().resolve_gk_save(
			gk, gk_data, ball, config.tuning, rng
		)
		if outcome == "catch" or outcome == "parry":
			saves += 1
		elif outcome == "none":
			goals += 1
		else:
			fail_test("Unexpected gk save outcome: " + outcome)

	assert_gt(saves, goals, "Strong GK must save more shots than concede")

	ball.velocity = Vector2(0.0, -2.0)
	assert_eq(
		DuelResolver.new().resolve_gk_save(gk, gk_data, ball, config.tuning, rng),
		"none",
		"Slow balls must not trigger shot saves"
	)
	ball.velocity = Vector2(0.0, -20.0)
	ball.position = Vector2(60.0, 60.0)
	assert_eq(
		DuelResolver.new().resolve_gk_save(gk, gk_data, ball, config.tuning, rng),
		"none",
		"Balls outside save reach must not trigger saves"
	)


# covers: AC-6
func test_tuning_and_snapshot_fields_roundtrip() -> void:
	var tuning: MatchTuningData = MatchTuningData.new()
	(
		tuning
		. from_dict(
			{
				"vision_range_base_m": 20.0,
				"vision_range_max_m": 40.0,
				"vision_cone_half_deg": 70.0,
				"awareness_radius_m": 7.0,
				"memory_decay_sec": 4.0,
				"stamina_drain_rate": 2.5,
				"stamina_recovery_rate": 1.2,
				"tackle_cooldown_ticks": 20,
				"stagger_cooldown_ticks": 24,
				"gk_save_reach_m": 2.6,
			}
		)
	)
	var dict: Dictionary = tuning.to_dict()
	for key: String in [
		"vision_range_base_m",
		"vision_range_max_m",
		"vision_cone_half_deg",
		"awareness_radius_m",
		"memory_decay_sec",
		"stamina_drain_rate",
		"stamina_recovery_rate",
		"tackle_cooldown_ticks",
		"stagger_cooldown_ticks",
		"gk_save_reach_m",
	]:
		assert_true(dict.has(key), "to_dict must include " + key)

	var snapshot: PlayerMatchData = PlayerMatchData.new()
	snapshot.intent = "press"
	snapshot.target_position = Vector2(12.0, 34.0)
	var restored: PlayerMatchData = PlayerMatchData.new().from_dict(snapshot.to_dict())
	assert_eq(restored.intent, "press")
	assert_eq(restored.target_position, Vector2(12.0, 34.0))


# covers: AC-7
func test_seeded_match_balance_and_attribute_contrast() -> void:
	var config: MatchConfigData = _make_builtin_config()
	var baseline: Dictionary = _run_full_match(config, 2026)

	var total_goals: int = int(baseline["home_score"]) + int(baseline["away_score"])
	var total_shots: int = int(baseline["home_shots"]) + int(baseline["away_shots"])
	var total_passes: int = int(baseline["home_passes"]) + int(baseline["away_passes"])
	var total_completed: int = (
		int(baseline["home_passes_completed"]) + int(baseline["away_passes_completed"])
	)
	assert_eq(baseline["phase"], "full_time", "Match must reach full time without deadlock")
	assert_gte(total_goals, 1, "Match should produce at least one goal")
	assert_lte(total_goals, 10, "Match should not be a goal fest")
	assert_gte(total_shots, 8, "Match should produce shots")
	assert_lte(total_shots, 60, "Match should not be a shot fest")
	if total_passes > 0:
		var completion: float = float(total_completed) / float(total_passes) * 100.0
		assert_true(
			completion >= 45.0 and completion <= 95.0,
			"Pass completion should look football like, got %f" % completion
		)

	var boosted: MatchConfigData = _make_builtin_config()
	_boost_home_attrs(boosted, 30)
	var boosted_result: Dictionary = _run_full_match(boosted, 2026)
	var baseline_completion: float = _pass_completion(baseline, config.home_club_id)
	var boosted_completion: float = _pass_completion(boosted_result, boosted.home_club_id)
	var baseline_conversion: float = _shot_conversion(baseline, config.home_club_id)
	var boosted_conversion: float = _shot_conversion(boosted_result, boosted.home_club_id)
	assert_true(
		(
			absf(boosted_completion - baseline_completion) > 0.5
			or absf(boosted_conversion - baseline_conversion) > 0.001
			or int(boosted_result["home_tackles"]) != int(baseline["home_tackles"])
		),
		"Stronger squad must measurably change match output"
	)


# covers: AC-1
func test_perception_tracks_teammates_pressure_and_nearest_opponent() -> void:
	var config: MatchConfigData = _make_config()
	config.home_club.players = [_make_roster_player("home_p1", {"vision": 60})]
	var player: PlayerMatchData = _make_player("home_p1", "home")
	player.position = Vector2(34.0, 50.0)
	player.facing_dir = Vector2(1.0, 0.0)
	var teammate: PlayerMatchData = _make_player("home_p2", "home")
	teammate.position = Vector2(38.0, 50.0)
	var near_opponent: PlayerMatchData = _make_player("away_a", "away")
	near_opponent.position = Vector2(44.0, 50.0)
	var hidden_opponent: PlayerMatchData = _make_player("away_b", "away")
	hidden_opponent.position = Vector2(20.0, 90.0)
	var state: MatchStateData = _make_state([player, teammate, near_opponent, hidden_opponent])
	var brain: PlayerBrainState = PlayerBrainState.new()
	brain.reset(player.position)

	var frame: PerceptionFrame = PlayerPerception.new().build_frame(player, brain, state, config)

	assert_true(_frame_has(frame.visible_teammates, "home_p2"))
	assert_true(_frame_has(frame.visible_opponents, "away_a"))
	assert_false(_frame_has(frame.visible_opponents, "away_b"))
	assert_almost_eq(frame.nearest_opponent_dist_m, 10.0, 0.001)
	assert_gt(frame.pressure_score, 0.0, "Visible opponents must raise pressure")


# covers: AC-1
func test_perception_known_ball_pos_leads_last_seen_by_velocity() -> void:
	var config: MatchConfigData = _make_config()
	var player: PlayerMatchData = _make_player("home_p1", "home")
	player.position = Vector2(30.0, 50.0)
	player.facing_dir = Vector2(1.0, 0.0)
	var state: MatchStateData = _make_state([player])
	state.ball.position = Vector2(40.0, 50.0)
	state.ball.velocity = Vector2(0.0, -8.0)
	var brain: PlayerBrainState = PlayerBrainState.new()
	brain.reset(player.position)
	var perception: PlayerPerception = PlayerPerception.new()
	perception.build_frame(player, brain, state, config)

	state.ball.position = Vector2(20.0, 90.0)
	var ticks_needed: int = int(config.tuning.memory_decay_sec * config.tuning.ai_tick_hz) + 2
	var frame: PerceptionFrame = PerceptionFrame.new()
	for _i in range(ticks_needed):
		frame = perception.build_frame(player, brain, state, config)

	assert_false(frame.ball_visible)
	assert_almost_eq(frame.known_ball_pos.x, 40.0, 0.001)
	var expected_lead: float = minf(
		config.tuning.memory_decay_sec, PlayerPerception.BALL_MEMORY_LEAD_CAP_SEC
	)
	assert_almost_eq(
		frame.known_ball_pos.y,
		50.0 - 8.0 * expected_lead,
		0.001,
		"Ball memory lead must be capped so chasers do not run to stale positions"
	)


# covers: AC-2
func test_utility_ai_returns_hold_shape_fallback_for_null_inputs() -> void:
	var decision: Dictionary = UtilityAi.new().choose_action(
		null, null, null, null, null, null, false
	)
	assert_eq(decision["intent"], "hold_shape")
	assert_eq(decision["score"], 0.0)


# covers: AC-3
func test_utility_ai_primary_presser_chases_loose_ball() -> void:
	var config: MatchConfigData = _make_config()
	var defender: PlayerMatchData = _make_player("home_p1", "home")
	defender.position = Vector2(34.0, 60.0)
	defender.facing_dir = Vector2(0.0, -1.0)
	var state: MatchStateData = _make_state([defender])
	state.ball.position = Vector2(34.0, 55.0)
	var brain: PlayerBrainState = PlayerBrainState.new()
	brain.reset(defender.position)
	var frame: PerceptionFrame = PerceptionFrame.new()
	frame.known_ball_pos = state.ball.position
	frame.open_space_dir = Vector2(0.0, -1.0)

	var decision: Dictionary = UtilityAi.new().choose_action(
		defender, _make_roster_player("home_p1", {}), brain, frame, state, config, true
	)

	assert_eq(decision["intent"], "press")
	assert_eq(decision["target_pos"], state.ball.position)


# covers: AC-3
func test_utility_ai_attacking_teammate_supports_instead_of_pressing() -> void:
	var config: MatchConfigData = _make_config()
	var carrier: PlayerMatchData = _make_player("home_p1", "home")
	carrier.position = Vector2(34.0, 50.0)
	var supporter: PlayerMatchData = _make_player("home_p2", "home")
	supporter.position = Vector2(34.0, 60.0)
	supporter.facing_dir = Vector2(0.0, -1.0)
	var opponent: PlayerMatchData = _make_player("away_p1", "away")
	opponent.position = Vector2(30.0, 55.0)
	var state: MatchStateData = _make_state([carrier, supporter, opponent])
	state.ball.owner_player_id = carrier.player_id
	state.ball.position = carrier.position
	var brain: PlayerBrainState = PlayerBrainState.new()
	brain.reset(supporter.position)
	var frame: PerceptionFrame = PerceptionFrame.new()
	frame.known_ball_pos = state.ball.position
	frame.open_space_dir = Vector2(0.0, -1.0)
	frame.visible_opponents = [opponent]

	var decision: Dictionary = UtilityAi.new().choose_action(
		supporter, _make_roster_player("home_p2", {}), brain, frame, state, config, true
	)

	assert_eq(decision["intent"], "support")
	assert_ne(decision["intent"], "press")
	assert_ne(decision["intent"], "mark")


# covers: AC-2
func test_utility_ai_goalkeeper_distributes_short_to_open_receiver() -> void:
	var config: MatchConfigData = _make_config()
	var gk: PlayerMatchData = _make_player("gk", "home")
	gk.role_group = "GK"
	gk.position = Vector2(34.0, 101.0)
	var receiver: PlayerMatchData = _make_player("recv", "home")
	receiver.position = Vector2(44.0, 95.0)
	var state: MatchStateData = _make_state([gk, receiver])
	state.ball.owner_player_id = gk.player_id
	state.ball.position = gk.position
	var brain: PlayerBrainState = PlayerBrainState.new()
	brain.reset(gk.position)
	var frame: PerceptionFrame = PerceptionFrame.new()
	frame.known_ball_pos = state.ball.position
	frame.visible_teammates = [receiver]

	var decision: Dictionary = UtilityAi.new().choose_action(
		gk,
		_make_roster_player("gk", {"reflexes": 70, "handling": 70, "distribution": 80}),
		brain,
		frame,
		state,
		config,
		false
	)

	assert_eq(decision["intent"], "distribute_short")
	assert_eq(decision["target_player_id"], "recv")


# covers: AC-2
func test_utility_ai_goalkeeper_clears_when_pressured_or_receiverless() -> void:
	var config: MatchConfigData = _make_config()
	var gk: PlayerMatchData = _make_player("gk", "home")
	gk.role_group = "GK"
	gk.position = Vector2(34.0, 101.0)
	var receiver: PlayerMatchData = _make_player("recv", "home")
	receiver.position = Vector2(44.0, 95.0)
	var state: MatchStateData = _make_state([gk, receiver])
	state.ball.owner_player_id = gk.player_id
	state.ball.position = gk.position
	var brain: PlayerBrainState = PlayerBrainState.new()
	brain.reset(gk.position)
	var roster: PlayerData = _make_roster_player(
		"gk", {"reflexes": 70, "handling": 70, "distribution": 80}
	)
	var utility: UtilityAi = UtilityAi.new()

	var pressured_frame: PerceptionFrame = PerceptionFrame.new()
	pressured_frame.known_ball_pos = state.ball.position
	pressured_frame.pressure_score = 2.0
	pressured_frame.visible_teammates = [receiver]
	var pressured: Dictionary = utility.choose_action(
		gk, roster, brain, pressured_frame, state, config, false
	)
	assert_eq(pressured["intent"], "distribute_clear")

	var empty_frame: PerceptionFrame = PerceptionFrame.new()
	empty_frame.known_ball_pos = state.ball.position
	var no_receiver: Dictionary = utility.choose_action(
		gk, roster, brain, empty_frame, state, config, false
	)
	assert_eq(no_receiver["intent"], "distribute_clear")


# covers: AC-2
func test_utility_ai_second_half_pass_rewards_forward_receiver() -> void:
	var config: MatchConfigData = _make_config()
	config.home_club.players = [
		_make_roster_player("home_p1", {"passing": 85, "vision": 75}),
		_make_roster_player("home_fwd", {}),
		_make_roster_player("home_back", {}),
	]
	var carrier: PlayerMatchData = _make_player("home_p1", "home")
	carrier.position = Vector2(34.0, 50.0)
	carrier.facing_dir = Vector2(0.0, -1.0)
	var forward_receiver: PlayerMatchData = _make_player("home_fwd", "home")
	var backward_receiver: PlayerMatchData = _make_player("home_back", "home")
	var state: MatchStateData = _make_state([carrier, forward_receiver, backward_receiver])
	state.ball.owner_player_id = carrier.player_id
	state.ball.position = carrier.position
	var brain: PlayerBrainState = PlayerBrainState.new()
	brain.reset(carrier.position)
	var utility: UtilityAi = UtilityAi.new()
	var roster: PlayerData = config.home_club.players[0]

	# Half 1: home attacks toward y = 0, so the lower receiver is forward.
	forward_receiver.position = Vector2(36.0, 38.0)
	backward_receiver.position = Vector2(36.0, 62.0)
	var frame: PerceptionFrame = PerceptionFrame.new()
	frame.known_ball_pos = state.ball.position
	frame.visible_teammates = [forward_receiver, backward_receiver]
	frame.open_space_dir = Vector2(0.0, -1.0)
	var first_half: Dictionary = utility.choose_action(
		carrier, roster, brain, frame, state, config, false
	)
	assert_eq(first_half["intent"], "pass")
	assert_eq(
		first_half["target_player_id"],
		"home_fwd",
		"Half 1 must prefer the receiver toward the opponent goal"
	)

	# Half 2: teams swap ends, so the higher receiver is now forward.
	state.phase = "second_half"
	forward_receiver.position = Vector2(36.0, 62.0)
	backward_receiver.position = Vector2(36.0, 38.0)
	var second_half: Dictionary = utility.choose_action(
		carrier, roster, brain, frame, state, config, false
	)
	assert_eq(second_half["intent"], "pass")
	assert_eq(
		second_half["target_player_id"],
		"home_fwd",
		"Second half must reward passes toward the new attacking end"
	)


# covers: AC-2
func test_utility_ai_ignores_unseen_unremembered_teammates_and_uses_memory_pos() -> void:
	var config: MatchConfigData = _make_config()
	config.home_club.players = [
		_make_roster_player("home_p1", {"passing": 85, "vision": 85}),
		_make_roster_player("home_unseen", {}),
		_make_roster_player("home_mem", {}),
	]
	var carrier: PlayerMatchData = _make_player("home_p1", "home")
	carrier.position = Vector2(34.0, 50.0)
	carrier.facing_dir = Vector2(0.0, -1.0)
	var unseen: PlayerMatchData = _make_player("home_unseen", "home")
	unseen.position = Vector2(34.0, 40.0)
	var remembered: PlayerMatchData = _make_player("home_mem", "home")
	remembered.position = Vector2(58.0, 80.0)
	var state: MatchStateData = _make_state([carrier, unseen, remembered])
	state.ball.owner_player_id = carrier.player_id
	state.ball.position = carrier.position
	var brain: PlayerBrainState = PlayerBrainState.new()
	brain.reset(carrier.position)
	brain.memory_positions[remembered.player_id] = Vector2(34.0, 38.0)
	var frame: PerceptionFrame = PerceptionFrame.new()
	frame.known_ball_pos = state.ball.position
	frame.visible_teammates = []
	frame.open_space_dir = Vector2(0.0, -1.0)
	var utility: UtilityAi = UtilityAi.new()
	var decision: Dictionary = utility.choose_action(
		carrier, config.home_club.players[0], brain, frame, state, config, false
	)
	assert_eq(decision["intent"], "pass")
	assert_eq(
		decision["target_player_id"],
		"home_mem",
		"Carrier must not pass to unseen unremembered teammate"
	)
	assert_lt(
		(decision["target_pos"] as Vector2).y,
		50.0,
		"Pass to remembered teammate must target remembered position, not live position"
	)


func _run_full_match(config: MatchConfigData, seed: int) -> Dictionary:
	config.master_seed = seed
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())
	runner.start_match(config)
	var guard: int = 0
	while guard < 60000:
		guard += 1
		var state: MatchStateData = runner.get_match_state()
		if state.phase == "half_time":
			runner.resume_from_halftime()
		runner.step_tick()
		if runner.get_match_state().phase == "full_time":
			break
	var state: MatchStateData = runner.get_match_state()
	return {
		"phase": state.phase,
		"home_score": state.home_score,
		"away_score": state.away_score,
		"home_shots": state.home_stats.shots,
		"away_shots": state.away_stats.shots,
		"home_passes": state.home_stats.passes,
		"away_passes": state.away_stats.passes,
		"home_passes_completed": state.home_stats.passes_completed,
		"away_passes_completed": state.away_stats.passes_completed,
		"home_tackles": state.home_stats.tackles,
		"away_tackles": state.away_stats.tackles,
		"home_saves": state.home_stats.saves,
		"away_saves": state.away_stats.saves,
		"home_goals": state.home_stats.goals,
		"away_goals": state.away_stats.goals,
		"home_possession": state.home_stats.possession_percent,
		"away_possession": state.away_stats.possession_percent,
	}


func _pass_completion(result: Dictionary, team: String) -> float:
	var side: String = "home" if team == "harbor_fc" else "away"
	var passes: int = int(result[side + "_passes"])
	if passes <= 0:
		return 0.0
	return float(int(result[side + "_passes_completed"])) / float(passes) * 100.0


func _shot_conversion(result: Dictionary, team: String) -> float:
	var side: String = "home" if team == "harbor_fc" else "away"
	var shots: int = int(result[side + "_shots"])
	if shots <= 0:
		return 0.0
	return float(int(result[side + "_goals"])) / float(shots)


func _boost_home_attrs(config: MatchConfigData, amount: int) -> void:
	for roster_player: PlayerData in config.home_club.players:
		var attrs: OutfieldAttrsData = roster_player.outfield_attrs
		attrs.passing = mini(attrs.passing + amount, 99)
		attrs.shooting = mini(attrs.shooting + amount, 99)
		attrs.dribbling = mini(attrs.dribbling + amount, 99)
		attrs.ball_control = mini(attrs.ball_control + amount, 99)
		attrs.tackling = mini(attrs.tackling + amount, 99)
		attrs.positioning = mini(attrs.positioning + amount, 99)
		attrs.vision = mini(attrs.vision + amount, 99)
		attrs.pace = mini(attrs.pace + amount, 99)
		attrs.stamina = mini(attrs.stamina + amount, 99)
		attrs.strength = mini(attrs.strength + amount, 99)
		attrs.composure = mini(attrs.composure + amount, 99)
		roster_player.gk_attrs.reflexes = mini(roster_player.gk_attrs.reflexes + amount, 99)
		roster_player.gk_attrs.handling = mini(roster_player.gk_attrs.handling + amount, 99)
		roster_player.gk_attrs.distribution = mini(roster_player.gk_attrs.distribution + amount, 99)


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


func _frame_has(players: Array[PlayerMatchData], player_id: String) -> bool:
	for player: PlayerMatchData in players:
		if player.player_id == player_id:
			return true
	return false

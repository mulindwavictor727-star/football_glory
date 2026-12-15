extends GutTest

## Covers spec 0006: TeamTactics contexts, dynamic anchors, pressing triggers,
## overlaps, tactical_awareness scaling, and multi seed tactical separation.


# covers: AC-5
func test_tuning_tactical_fields_roundtrip_and_validate() -> void:
	var tuning: MatchTuningData = MatchTuningData.new()
	(
		tuning
		. from_dict(
			{
				"tactical_line_step_m": 7.5,
				"tactical_width_step_scale": 0.2,
				"tactical_compactness_step_scale": 0.15,
				"press_trigger_radius_m": 20.0,
				"press_support_cap": 3,
				"overlap_lead_m": 14.0,
			}
		)
	)
	var dict: Dictionary = tuning.to_dict()
	for key: String in [
		"tactical_line_step_m",
		"tactical_width_step_scale",
		"tactical_compactness_step_scale",
		"press_trigger_radius_m",
		"press_support_cap",
		"overlap_lead_m",
	]:
		assert_true(dict.has(key), "to_dict must include " + key)
	assert_eq(int(dict["press_support_cap"]), 3)

	var defaults: MatchTuningData = MatchTuningData.new().from_dict({})
	assert_eq(defaults.tactical_line_step_m, 6.0)
	assert_eq(defaults.press_support_cap, 2)

	var registry: DataRegistry = DataRegistry.new()
	var bad: MatchTuningData = MatchTuningData.new()
	bad.from_dict({"id": "bad", "tactical_width_step_scale": 0.5})
	assert_false(
		registry._validate_tuning(bad).is_empty(),
		"Width step scale above 0.30 must fail validation"
	)
	var bad_compact: MatchTuningData = MatchTuningData.new()
	bad_compact.from_dict({"id": "bad", "tactical_compactness_step_scale": -0.1})
	assert_false(
		registry._validate_tuning(bad_compact).is_empty(),
		"Negative compactness step scale must fail validation"
	)


# covers: AC-5
func test_builtin_tactics_include_compact_low_block_presets() -> void:
	var registry: DataRegistry = DataRegistry.new()
	var loaded: LoadResultData = registry.load_all("res://data")
	assert_eq(loaded.errors, [])
	for tactic_id: String in ["iron_vale_442", "redwood_athletic_433"]:
		var setup: TacticalSetupData = registry.get_tactic(tactic_id)
		assert_not_null(setup)
		assert_eq(setup.defensive_line, 2, tactic_id + " must play a low line")
		assert_eq(setup.mentality, 2, tactic_id + " must play a low mentality")
		for slot: TacticalSlotData in setup.slots:
			assert_false(
				slot.stay_back and slot.get_forward,
				(
					"%s slot %d must not combine stay_back with get_forward"
					% [tactic_id, slot.slot_index]
				)
			)


# covers: AC-1
func test_team_tactics_sliders_shift_dynamic_anchors() -> void:
	var config: MatchConfigData = _builtin_config("harbor_fc_442", "redwood_athletic_433")
	var parts: Array = _players_and_brains(config)
	var players: Array[PlayerMatchData] = parts[0]
	var brains: Dictionary = parts[1]
	var state: MatchStateData = _state_for(players, Vector2(34.0, 52.5), "", "", "first_half")
	var tactics: TeamTactics = TeamTactics.new()
	var home_id: String = config.home_club_id

	config.home_setup.defensive_line = 1
	config.home_setup.mentality = 1
	config.home_setup.attacking_width = 1
	config.home_setup.compactness = 1
	var low: TeamTacticsContext = tactics.build_context(home_id, state, config, brains)

	config.home_setup.defensive_line = 5
	config.home_setup.mentality = 5
	config.home_setup.attacking_width = 5
	config.home_setup.compactness = 1
	var high: TeamTacticsContext = tactics.build_context(home_id, state, config, brains)

	var low_def_y: float = _mean_def_anchor_y(low, players, home_id)
	var high_def_y: float = _mean_def_anchor_y(high, players, home_id)
	assert_lt(
		high_def_y,
		low_def_y - 6.0,
		"High line and mentality must push defensive anchors toward the opponent goal"
	)
	assert_gt(
		_mean_width(high, players, home_id),
		_mean_width(low, players, home_id) + 1.0,
		"High attacking width must spread anchors toward the touchlines"
	)

	var gk_id: String = ""
	for player: PlayerMatchData in players:
		if player.team_id == home_id and player.role_group == "GK":
			gk_id = player.player_id
	assert_ne(gk_id, "")
	var gk_brain: PlayerBrainState = brains[gk_id]
	var gk_anchor: Vector2 = high.dynamic_anchors[gk_id]
	assert_almost_eq(gk_anchor.x, gk_brain.anchor_position.x, 0.001)
	assert_almost_eq(gk_anchor.y, gk_brain.anchor_position.y, 0.001)


# covers: AC-1
func test_team_tactics_resets_anchors_outside_active_play() -> void:
	var config: MatchConfigData = _builtin_config("harbor_fc_442", "redwood_athletic_433")
	var parts: Array = _players_and_brains(config)
	var players: Array[PlayerMatchData] = parts[0]
	var brains: Dictionary = parts[1]
	var state: MatchStateData = _state_for(players, Vector2(34.0, 52.5), "", "", "kickoff_ready")
	var context: TeamTacticsContext = TeamTactics.new().build_context(
		config.home_club_id, state, config, brains
	)
	assert_eq(context.phase, "reset")
	for player: PlayerMatchData in players:
		if player.team_id != config.home_club_id:
			continue
		var brain: PlayerBrainState = brains[player.player_id]
		var anchor: Vector2 = context.dynamic_anchors[player.player_id]
		assert_almost_eq(anchor.x, brain.anchor_position.x, 0.001)
		assert_almost_eq(anchor.y, brain.anchor_position.y, 0.001)


# covers: AC-2
func test_team_tactics_pressing_trigger_assigns_presser_and_cover() -> void:
	var config: MatchConfigData = _builtin_config("harbor_fc_442", "redwood_athletic_433")
	config.home_setup.pressing_intensity = 5
	var parts: Array = _players_and_brains(config)
	var players: Array[PlayerMatchData] = parts[0]
	var brains: Dictionary = parts[1]
	var away_player: PlayerMatchData = _first_team_player(players, config.away_club_id)
	var state: MatchStateData = _state_for(
		players, Vector2(6.0, 78.0), away_player.player_id, away_player.team_id
	)
	var context: TeamTacticsContext = TeamTactics.new().build_context(
		config.home_club_id, state, config, brains
	)
	assert_true(context.pressing_trigger_active)
	assert_ne(context.primary_presser_id, "")
	assert_gt(context.cover_targets.size(), 0)
	assert_lte(
		context.cover_targets.size(),
		config.tuning.press_support_cap,
		"Cover pressers must respect the support cap"
	)
	assert_false(context.cover_targets.has(context.primary_presser_id))

	for player: PlayerMatchData in players:
		if player.team_id == config.home_club_id and player.role_group != "GK":
			player.stamina = 10.0
	var exhausted: TeamTacticsContext = TeamTactics.new().build_context(
		config.home_club_id, state, config, brains
	)
	assert_ne(exhausted.primary_presser_id, "", "An exhausted squad must still field a presser")

	config.home_setup.pressing_intensity = 1
	var low_press: TeamTacticsContext = TeamTactics.new().build_context(
		config.home_club_id, state, config, brains
	)
	assert_false(low_press.pressing_trigger_active)
	assert_eq(low_press.cover_targets.size(), 0)


# covers: AC-2
func test_utility_ai_dampens_pressing_when_stamina_is_low() -> void:
	var config: MatchConfigData = _make_config()
	var defender: PlayerMatchData = _make_player("home_p1", "home")
	defender.position = Vector2(34.0, 60.0)
	var state: MatchStateData = _state_for([defender], Vector2(34.0, 58.0))
	state.ball.owner_player_id = ""
	state.ball.last_touch_team_id = "away"
	var brain: PlayerBrainState = PlayerBrainState.new()
	brain.reset(defender.position)
	var frame: PerceptionFrame = PerceptionFrame.new()
	frame.known_ball_pos = state.ball.position
	frame.open_space_dir = Vector2(0.0, -1.0)
	var roster: PlayerData = _make_roster_player("home_p1", {"tackling": 80})
	var utility: UtilityAi = UtilityAi.new()

	defender.stamina = 100.0
	var fresh: Dictionary = utility.choose_action(
		defender, roster, brain, frame, state, config, true
	)
	defender.stamina = 10.0
	var tired: Dictionary = utility.choose_action(
		defender, roster, brain, frame, state, config, true
	)
	assert_eq(fresh["intent"], "press")
	assert_lt(
		float(tired["score"]), float(fresh["score"]), "Low stamina must dampen the pressing score"
	)


# covers: AC-3
func test_team_tactics_assigns_overlap_and_third_man_runs() -> void:
	var config: MatchConfigData = _builtin_config("harbor_fc_442", "redwood_athletic_433")
	config.home_setup.attacking_width = 5
	var parts: Array = _players_and_brains(config)
	var players: Array[PlayerMatchData] = parts[0]
	var brains: Dictionary = parts[1]
	var carrier: PlayerMatchData = _slot_player(config, players, "ST", config.home_club_id)
	carrier.position = Vector2(20.0, 40.0)
	var state: MatchStateData = _state_for(
		players, carrier.position, carrier.player_id, carrier.team_id
	)
	var context: TeamTacticsContext = TeamTactics.new().build_context(
		config.home_club_id, state, config, brains
	)
	assert_eq(context.phase, "attack")
	assert_ne(context.overlap_runner_id, "", "Wide run must be assigned")
	assert_ne(context.overlap_runner_id, carrier.player_id)
	assert_lt(
		context.overlap_target.y,
		carrier.position.y,
		"Overlap target must lead toward the opponent goal"
	)
	assert_ne(context.third_man_runner_id, "", "Third man run must be assigned")
	assert_lt(context.third_man_target.y, carrier.position.y)

	config.home_setup.attacking_width = 2
	var narrow: TeamTacticsContext = TeamTactics.new().build_context(
		config.home_club_id, state, config, brains
	)
	assert_eq(narrow.overlap_runner_id, "", "Overlaps must require attacking_width >= 3")

	config.home_setup.attacking_width = 5
	for slot: TacticalSlotData in config.home_setup.slots:
		if slot.position_code in ["FB", "W"]:
			slot.stay_back = true
			slot.get_forward = true
	var suppressed: TeamTacticsContext = TeamTactics.new().build_context(
		config.home_club_id, state, config, brains
	)
	assert_eq(
		suppressed.overlap_runner_id, "", "stay_back must take strict precedence over get_forward"
	)


# covers: AC-4
func test_utility_ai_scales_anchor_adherence_by_tactical_awareness() -> void:
	var config: MatchConfigData = _make_config()
	var defender: PlayerMatchData = _make_player("home_p1", "home")
	defender.position = Vector2(30.0, 70.0)
	var opponent: PlayerMatchData = _make_player("away_p1", "away")
	opponent.position = Vector2(34.0, 30.0)
	var state: MatchStateData = _state_for([defender, opponent], Vector2(34.0, 30.0))
	state.ball.owner_player_id = opponent.player_id
	state.ball.last_touch_team_id = "away"
	var brain: PlayerBrainState = PlayerBrainState.new()
	brain.reset(Vector2(30.0, 70.0))
	var frame: PerceptionFrame = PerceptionFrame.new()
	frame.known_ball_pos = state.ball.position
	frame.open_space_dir = Vector2(0.0, -1.0)

	var context: TeamTacticsContext = TeamTacticsContext.new()
	context.dynamic_anchors["home_p1"] = Vector2(30.0, 40.0)
	var utility: UtilityAi = UtilityAi.new()

	var aware: PlayerData = _make_roster_player(
		"home_p1", {"positioning": 70, "tactical_awareness": 95}
	)
	var aware_decision: Dictionary = utility.choose_action(
		defender, aware, brain, frame, state, config, false, {}, context
	)
	var unaware: PlayerData = _make_roster_player(
		"home_p1", {"positioning": 70, "tactical_awareness": 5}
	)
	var unaware_decision: Dictionary = utility.choose_action(
		defender, unaware, brain, frame, state, config, false, {}, context
	)

	assert_eq(aware_decision["intent"], "hold_shape")
	assert_eq(unaware_decision["intent"], "hold_shape")
	var aware_y: float = (aware_decision["target_pos"] as Vector2).y
	var unaware_y: float = (unaware_decision["target_pos"] as Vector2).y
	assert_lt(
		aware_y, unaware_y, "Higher tactical awareness must track the dynamic anchor more closely"
	)
	assert_gt(unaware_y, aware_y + 3.0)


# covers: AC-4
func test_utility_ai_passing_style_biases_long_versus_short() -> void:
	var config: MatchConfigData = _make_config()
	config.home_club.players = [
		_make_roster_player("home_p1", {"passing": 85, "vision": 80, "dribbling": 40}),
		_make_roster_player("home_short", {}),
		_make_roster_player("home_long", {}),
	]
	var carrier: PlayerMatchData = _make_player("home_p1", "home")
	carrier.position = Vector2(34.0, 60.0)
	var short_mate: PlayerMatchData = _make_player("home_short", "home")
	short_mate.position = Vector2(36.0, 53.0)
	var long_mate: PlayerMatchData = _make_player("home_long", "home")
	long_mate.position = Vector2(36.0, 28.0)
	var state: MatchStateData = _state_for([carrier, short_mate, long_mate], carrier.position)
	state.ball.owner_player_id = carrier.player_id
	state.ball.last_touch_team_id = "home"
	var brain: PlayerBrainState = PlayerBrainState.new()
	brain.reset(carrier.position)
	var frame: PerceptionFrame = PerceptionFrame.new()
	frame.known_ball_pos = state.ball.position
	frame.open_space_dir = Vector2(0.0, -1.0)
	frame.visible_teammates = [short_mate, long_mate]
	var roster: PlayerData = config.home_club.players[0]
	var utility: UtilityAi = UtilityAi.new()

	config.home_setup = TacticalSetupData.new()
	config.home_setup.passing_style = 1
	config.home_setup.mentality = 3
	var direct: Dictionary = utility.choose_action(
		carrier, roster, brain, frame, state, config, false
	)
	assert_eq(direct["intent"], "pass")
	assert_eq(
		direct["target_player_id"], "home_long", "Direct passing style must prefer the long ball"
	)

	config.home_setup.passing_style = 5
	var possession: Dictionary = utility.choose_action(
		carrier, roster, brain, frame, state, config, false
	)
	assert_eq(possession["intent"], "pass")
	assert_eq(
		possession["target_player_id"],
		"home_short",
		"Short passing style must prefer the safe nearby receiver"
	)

	var null_context: Dictionary = utility.choose_action(
		carrier, roster, brain, frame, state, config, false
	)
	assert_true(null_context.has("intent"), "Null team context must preserve Spec 0005 behavior")


# covers: AC-4
func test_utility_ai_mentality_biases_progression_and_shot_appetite() -> void:
	var config: MatchConfigData = _make_config()
	config.home_club.players = [
		_make_roster_player("home_p1", {"passing": 85, "vision": 80, "dribbling": 40}),
		_make_roster_player("home_fwd", {}),
		_make_roster_player("home_back", {}),
	]
	var carrier: PlayerMatchData = _make_player("home_p1", "home")
	carrier.position = Vector2(34.0, 60.0)
	var forward_mate: PlayerMatchData = _make_player("home_fwd", "home")
	forward_mate.position = Vector2(38.0, 40.0)
	var backward_mate: PlayerMatchData = _make_player("home_back", "home")
	backward_mate.position = Vector2(38.0, 80.0)
	var state: MatchStateData = _state_for([carrier, forward_mate, backward_mate], carrier.position)
	state.ball.owner_player_id = carrier.player_id
	state.ball.last_touch_team_id = "home"
	var brain: PlayerBrainState = PlayerBrainState.new()
	brain.reset(carrier.position)
	var frame: PerceptionFrame = PerceptionFrame.new()
	frame.known_ball_pos = state.ball.position
	frame.open_space_dir = Vector2(0.0, -1.0)
	frame.visible_teammates = [forward_mate, backward_mate]
	var roster: PlayerData = config.home_club.players[0]
	var utility: UtilityAi = UtilityAi.new()
	config.home_setup = TacticalSetupData.new()
	config.home_setup.passing_style = 3

	config.home_setup.mentality = 5
	var attacking_eval: Dictionary = utility._evaluate_pass(
		carrier,
		forward_mate,
		roster.outfield_attrs,
		roster.personality,
		frame,
		state,
		config,
		true,
		5
	)
	config.home_setup.mentality = 1
	var cautious_eval: Dictionary = utility._evaluate_pass(
		carrier,
		forward_mate,
		roster.outfield_attrs,
		roster.personality,
		frame,
		state,
		config,
		true,
		1
	)
	assert_gt(
		float(attacking_eval["score"]),
		float(cautious_eval["score"]),
		"High mentality must reward forward progression more than low mentality"
	)

	var shooter_config: MatchConfigData = _make_config()
	shooter_config.home_club.players = [
		_make_roster_player("home_p1", {"shooting": 95, "composure": 85, "dribbling": 20})
	]
	var shooter: PlayerMatchData = _make_player("home_p1", "home")
	shooter.position = Vector2(34.0, 20.0)
	var shoot_state: MatchStateData = _state_for([shooter], shooter.position)
	shoot_state.ball.owner_player_id = shooter.player_id
	var shoot_brain: PlayerBrainState = PlayerBrainState.new()
	shoot_brain.reset(shooter.position)
	var shoot_frame: PerceptionFrame = PerceptionFrame.new()
	shoot_frame.known_ball_pos = shoot_state.ball.position
	shoot_frame.open_space_dir = Vector2(0.0, -1.0)
	shooter_config.home_setup = TacticalSetupData.new()
	shooter_config.home_setup.mentality = 5
	var bold: Dictionary = utility.choose_action(
		shooter,
		shooter_config.home_club.players[0],
		shoot_brain,
		shoot_frame,
		shoot_state,
		shooter_config,
		false
	)
	shooter_config.home_setup.mentality = 1
	var cautious_shot: Dictionary = utility.choose_action(
		shooter,
		shooter_config.home_club.players[0],
		shoot_brain,
		shoot_frame,
		shoot_state,
		shooter_config,
		false
	)
	assert_eq(bold["intent"], "shoot")
	assert_eq(cautious_shot["intent"], "shoot")
	assert_gt(
		float(bold["score"]),
		float(cautious_shot["score"]),
		"High mentality must increase shot appetite score"
	)


# covers: AC-6
func test_contrasting_tactics_produce_measurable_separation() -> void:
	var sample: Dictionary = _aggregate_tactical_matches(6)
	var home_line: float = float(sample["home_line"])
	var away_line: float = float(sample["away_line"])
	var home_width: float = float(sample["home_width"])
	var away_width: float = float(sample["away_width"])
	var home_press_count: float = float(sample["home_press_count"])
	var away_press_count: float = float(sample["away_press_count"])
	var home_long_ratio: float = float(sample["home_long_ratio"])
	var away_long_ratio: float = float(sample["away_long_ratio"])
	var possession_gap: float = absf(
		float(sample["home_possession"]) - float(sample["away_possession"])
	)
	var shot_gap: float = absf(float(sample["home_shots"]) - float(sample["away_shots"]))

	assert_gt(
		home_line,
		away_line + 4.0,
		"Higher defensive line and mentality must hold a visibly higher line"
	)
	assert_gt(
		absf(home_width - away_width),
		0.5,
		"Contrasting attacking width must produce a measurable forward line width difference"
	)
	assert_gt(
		home_press_count,
		away_press_count + 20.0,
		"Triggered pressing must produce more pressing actions than a low block"
	)
	assert_gt(
		away_long_ratio,
		home_long_ratio + 0.05,
		"Direct counter style must play more long balls than short possession"
	)
	assert_gt(
		possession_gap, 1.0, "Contrasting styles must produce a measurable possession difference"
	)
	assert_gt(shot_gap, 0.5, "Contrasting styles must produce a shot count difference")


# covers: AC-7
func test_same_seed_replay_produces_identical_match() -> void:
	var first: Dictionary = _run_tactical_sample(11)
	var second: Dictionary = _run_tactical_sample(11)
	for key: String in first:
		assert_eq(first[key], second[key], "Seeded replay must reproduce identical metric " + key)


func _aggregate_tactical_matches(seeds: int) -> Dictionary:
	var totals: Dictionary = {
		"home_line": 0.0,
		"away_line": 0.0,
		"home_width": 0.0,
		"away_width": 0.0,
		"home_press_count": 0.0,
		"away_press_count": 0.0,
		"home_long_ratio": 0.0,
		"away_long_ratio": 0.0,
		"home_possession": 0.0,
		"away_possession": 0.0,
		"home_shots": 0.0,
		"away_shots": 0.0,
	}
	for seed: int in range(1, seeds + 1):
		var sample: Dictionary = _run_tactical_sample(seed)
		for key: String in totals:
			totals[key] = float(totals[key]) + float(sample[key])
	for key: String in totals:
		totals[key] = float(totals[key]) / float(seeds)
	return totals


func _run_tactical_sample(seed: int) -> Dictionary:
	var config: MatchConfigData = _builtin_config(
		"coastal_united_352", "redwood_athletic_433", seed
	)
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())
	runner.start_match(config)
	var line_sum: Dictionary = {
		config.home_club_id: 0.0,
		config.away_club_id: 0.0,
	}
	var line_count: Dictionary = {
		config.home_club_id: 0,
		config.away_club_id: 0,
	}
	var width_sum: Dictionary = {
		config.home_club_id: 0.0,
		config.away_club_id: 0.0,
	}
	var width_count: Dictionary = {
		config.home_club_id: 0,
		config.away_club_id: 0,
	}
	var press_ticks: Dictionary = {
		config.home_club_id: 0,
		config.away_club_id: 0,
	}
	var guard: int = 0
	var state: MatchStateData = runner.get_match_state()
	while guard < 60000:
		guard += 1
		state = runner.get_match_state()
		if state.phase == "half_time":
			runner.resume_from_halftime()
		runner.step_tick()
		state = runner.get_match_state()
		if state.phase != "first_half" and state.phase != "second_half":
			if state.phase == "full_time":
				break
			continue
		if guard % 30 != 0:
			continue
		var half: int = 2 if state.phase == "second_half" else 1
		for team_id: String in [config.home_club_id, config.away_club_id]:
			var own_goal_y: float = (
				config.tuning.pitch_length_m
				if MatchSides.attack_direction(team_id, config, half) < 0.0
				else 0.0
			)
			var line_total: float = 0.0
			var line_n: int = 0
			var width_total: float = 0.0
			var width_n: int = 0
			var presses: int = 0
			for player: PlayerMatchData in state.players:
				if player.team_id != team_id:
					continue
				if player.role_group == "DEF":
					line_total += absf(player.position.y - own_goal_y)
					line_n += 1
				if player.role_group == "FWD":
					width_total += absf(player.position.x - config.tuning.pitch_width_m * 0.5)
					width_n += 1
				if player.intent == "press":
					presses += 1
			line_sum[team_id] = float(line_sum[team_id]) + line_total / float(line_n)
			line_count[team_id] = int(line_count[team_id]) + 1
			width_sum[team_id] = float(width_sum[team_id]) + width_total / float(width_n)
			width_count[team_id] = int(width_count[team_id]) + 1
			press_ticks[team_id] = int(press_ticks[team_id]) + presses
	var home_stats: TeamMatchStatsData = state.home_stats
	var away_stats: TeamMatchStatsData = state.away_stats
	return {
		"home_line": _avg(line_sum[config.home_club_id], line_count[config.home_club_id]),
		"away_line": _avg(line_sum[config.away_club_id], line_count[config.away_club_id]),
		"home_width": _avg(width_sum[config.home_club_id], width_count[config.home_club_id]),
		"away_width": _avg(width_sum[config.away_club_id], width_count[config.away_club_id]),
		"home_press_count": float(press_ticks[config.home_club_id]),
		"away_press_count": float(press_ticks[config.away_club_id]),
		"home_long_ratio": _long_ratio(home_stats),
		"away_long_ratio": _long_ratio(away_stats),
		"home_possession": home_stats.possession_percent,
		"away_possession": away_stats.possession_percent,
		"home_shots": float(home_stats.shots),
		"away_shots": float(away_stats.shots),
		"home_score": float(state.home_score),
		"away_score": float(state.away_score),
		"home_passes": float(home_stats.passes),
		"away_passes": float(away_stats.passes),
		"home_tackles": float(home_stats.tackles),
		"away_tackles": float(away_stats.tackles),
	}


func _avg(total: Variant, count: Variant) -> float:
	var n: int = int(count)
	if n <= 0:
		return 0.0
	return float(total) / float(n)


func _long_ratio(stats: TeamMatchStatsData) -> float:
	var total: int = stats.passes_short + stats.passes_long
	if total <= 0:
		return 0.0
	return float(stats.passes_long) / float(total)


func _mean_def_anchor_y(
	context: TeamTacticsContext, players: Array[PlayerMatchData], team_id: String
) -> float:
	var total: float = 0.0
	var count: int = 0
	for player: PlayerMatchData in players:
		if player.team_id != team_id or player.role_group != "DEF":
			continue
		var anchor: Vector2 = _dict_vec2(context.dynamic_anchors, player.player_id)
		total += anchor.y
		count += 1
	return total / float(count) if count > 0 else 0.0


func _mean_width(
	context: TeamTacticsContext, players: Array[PlayerMatchData], team_id: String
) -> float:
	var center_x: float = 34.0
	var total: float = 0.0
	var count: int = 0
	for player: PlayerMatchData in players:
		if player.team_id != team_id or player.role_group == "GK":
			continue
		var anchor: Vector2 = _dict_vec2(context.dynamic_anchors, player.player_id)
		total += absf(anchor.x - center_x)
		count += 1
	return total / float(count) if count > 0 else 0.0


func _dict_vec2(dict: Dictionary, key: String) -> Vector2:
	var value: Variant = dict.get(key, Vector2.ZERO)
	return value if value is Vector2 else Vector2.ZERO


func _players_and_brains(config: MatchConfigData) -> Array:
	var steer: PlayerSteer = PlayerSteer.new()
	var players: Array[PlayerMatchData] = steer.create_players(config, 1)
	var brains: Dictionary = {}
	for player: PlayerMatchData in players:
		var brain: PlayerBrainState = PlayerBrainState.new()
		var anchor: Vector2 = steer.formation_anchor(player.player_id, config, 1)
		brain.reset(anchor)
		brains[player.player_id] = brain
	return [players, brains]


func _state_for(
	players: Array[PlayerMatchData],
	ball_pos: Vector2,
	owner_id: String = "",
	last_touch: String = "",
	phase: String = "first_half"
) -> MatchStateData:
	var state: MatchStateData = MatchStateData.new()
	state.phase = phase
	state.players = players
	state.ball = BallSnapshotData.new()
	state.ball.position = ball_pos
	state.ball.owner_player_id = owner_id
	state.ball.last_touch_team_id = last_touch
	state.home_stats = TeamMatchStatsData.new()
	state.away_stats = TeamMatchStatsData.new()
	return state


func _builtin_config(home_tactic: String, away_tactic: String, seed: int = 7) -> MatchConfigData:
	var registry: DataRegistry = DataRegistry.new()
	var loaded: LoadResultData = registry.load_all("res://data")
	assert_eq(loaded.errors, [])
	var home_setup: TacticalSetupData = registry.get_tactic(home_tactic)
	var away_setup: TacticalSetupData = registry.get_tactic(away_tactic)
	var result: MatchConfigResultData = MatchConfigBuilder.new().build(
		registry.get_club(home_setup.club_id),
		home_setup,
		registry.get_club(away_setup.club_id),
		away_setup,
		registry.get_tuning(),
		seed,
		registry.get_formation(home_setup.formation_id),
		registry.get_formation(away_setup.formation_id)
	)
	assert_eq(result.errors, [])
	return result.config


func _slot_player(
	config: MatchConfigData, players: Array[PlayerMatchData], position_code: String, team_id: String
) -> PlayerMatchData:
	var setup: TacticalSetupData = (
		config.home_setup if team_id == config.home_club_id else config.away_setup
	)
	for slot: TacticalSlotData in setup.slots:
		if slot.position_code != position_code:
			continue
		for player: PlayerMatchData in players:
			if player.player_id == slot.player_id:
				return player
	return null


func _first_team_player(players: Array[PlayerMatchData], team_id: String) -> PlayerMatchData:
	for player: PlayerMatchData in players:
		if player.team_id == team_id:
			return player
	return null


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

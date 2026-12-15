extends SceneTree

## Temporary verification probe for spec 0005: prints observable evidence for
## the /check verify behavioral spot checks (perception, utility AI, presser
## cap, stamina, duels/saves, tuning/snapshot, determinism, attribute contrast).


func _init() -> void:
	_check_perception()
	_check_utility_ai()
	_check_presser_cap()
	_check_stamina()
	_check_duels_and_saves()
	_check_tuning_and_snapshot()
	_check_determinism()
	_check_attribute_contrast()
	quit(0)


func _check_perception() -> void:
	print("== CHECK1 perception cone, bubble, memory, vision scaling ==")
	var config: MatchConfigData = _make_config()
	config.home_club.players = [_make_roster_player("home_p1", {"vision": 95})]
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
	state.ball.position = Vector2(40.0, 50.0)
	var brain: PlayerBrainState = PlayerBrainState.new()
	brain.reset(player.position)
	var perception: PlayerPerception = PlayerPerception.new()

	var frame: PerceptionFrame = perception.build_frame(player, brain, state, config)
	print(
		(
			"  visible_opponents=%s nearest=%.1fm ball_visible=%s known_ball=%s"
			% [
				_frame_ids(frame.visible_opponents),
				frame.nearest_opponent_dist_m,
				frame.ball_visible,
				frame.known_ball_pos,
			]
		)
	)

	state.ball.position = Vector2(20.0, 90.0)
	state.ball.velocity = Vector2(0.0, -8.0)
	var ticks_needed: int = int(config.tuning.memory_decay_sec * config.tuning.ai_tick_hz) + 2
	for _i in range(ticks_needed):
		frame = perception.build_frame(player, brain, state, config)
	print(
		(
			"  after %.1fs hidden: ball_visible=%s age=%.2fs known_ball=%s live_ball=%s"
			% [
				float(ticks_needed) / config.tuning.ai_tick_hz,
				frame.ball_visible,
				brain.ball_memory_age_sec,
				frame.known_ball_pos,
				state.ball.position,
			]
		)
	)

	var far_opponent: PlayerMatchData = _make_player("away_far", "away")
	far_opponent.position = Vector2(58.0, 50.0)
	var far_state: MatchStateData = _make_state([player, far_opponent])
	brain.reset(player.position)
	frame = perception.build_frame(player, brain, far_state, config)
	print("  vision=95 sees opponent at 28m: %s" % _frame_has(frame.visible_opponents, "away_far"))
	config.home_club.players[0].outfield_attrs.vision = 5
	brain.reset(player.position)
	frame = perception.build_frame(player, brain, far_state, config)
	print("  vision=5 sees opponent at 28m: %s" % _frame_has(frame.visible_opponents, "away_far"))


func _check_utility_ai() -> void:
	print("== CHECK2 utility AI shoot, pressured pass, hysteresis ==")
	var config: MatchConfigData = _make_config()
	config.home_club.players = [
		_make_roster_player(
			"home_p1", {"shooting": 95, "dribbling": 15, "ball_control": 15, "composure": 85}
		),
		_make_roster_player("home_p2", {}),
	]
	config.away_club.players = [_make_roster_player("away_p1", {})]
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
	print(
		(
			"  clinical finisher in range -> intent=%s score=%.1f"
			% [decision["intent"], decision["score"]]
		)
	)

	var carrier: PlayerMatchData = _make_player("home_p1", "home")
	carrier.position = Vector2(34.0, 70.0)
	carrier.facing_dir = Vector2(0.0, -1.0)
	var receiver: PlayerMatchData = _make_player("home_p2", "home")
	receiver.position = Vector2(36.0, 52.0)
	var pass_state: MatchStateData = _make_state([carrier, receiver])
	pass_state.ball.owner_player_id = carrier.player_id
	var pass_brain: PlayerBrainState = PlayerBrainState.new()
	pass_brain.reset(carrier.position)
	var pass_frame: PerceptionFrame = PerceptionFrame.new()
	pass_frame.known_ball_pos = pass_state.ball.position
	pass_frame.pressure_score = 3.0
	pass_frame.open_space_dir = Vector2(0.0, -1.0)
	pass_frame.visible_teammates = [receiver]
	config.home_club.players[0] = _make_roster_player(
		"home_p1", {"passing": 85, "vision": 75, "shooting": 30}
	)
	decision = UtilityAi.new().choose_action(
		carrier, config.home_club.players[0], pass_brain, pass_frame, pass_state, config, false
	)
	print(
		(
			"  pressured carrier with open teammate -> intent=%s target=%s"
			% [decision["intent"], decision["target_player_id"]]
		)
	)

	var defender: PlayerMatchData = _make_player("home_p1", "home")
	defender.position = Vector2(34.0, 60.0)
	defender.facing_dir = Vector2(0.0, -1.0)
	var opponent: PlayerMatchData = _make_player("away_p1", "away")
	opponent.position = Vector2(34.0, 10.0)
	var def_state: MatchStateData = _make_state([defender, opponent])
	def_state.ball.owner_player_id = opponent.player_id
	def_state.ball.position = opponent.position
	var def_brain: PlayerBrainState = PlayerBrainState.new()
	def_brain.reset(defender.position)
	def_brain.current_intent = "hold_shape"
	var def_frame: PerceptionFrame = PerceptionFrame.new()
	def_frame.known_ball_pos = def_state.ball.position
	def_frame.open_space_dir = Vector2(0.0, -1.0)
	def_frame.visible_opponents = [opponent]
	var utility: UtilityAi = UtilityAi.new()
	var roster: PlayerData = _make_roster_player("home_p1", {})
	decision = utility.choose_action(
		defender, roster, def_brain, def_frame, def_state, config, false
	)
	print("  hysteresis tick1 -> %s" % decision["intent"])
	def_brain.action_cooldown_ticks = 3
	decision = utility.choose_action(
		defender, roster, def_brain, def_frame, def_state, config, false
	)
	print("  cooldown tick2 -> %s" % decision["intent"])
	def_brain.current_intent = ""
	def_brain.action_cooldown_ticks = 0
	decision = utility.choose_action(
		defender, roster, def_brain, def_frame, def_state, config, false
	)
	print("  fresh tick3 -> %s" % decision["intent"])


func _check_presser_cap() -> void:
	print("== CHECK3 live engine primary presser cap and intent mix ==")
	var config: MatchConfigData = _make_builtin_config()
	var engine: MatchEngine = MatchEngine.new()
	var state: MatchStateData = engine.start_match(config, MatchRng.new(config.master_seed))
	state.phase = "first_half"
	var max_press_home: int = 0
	var max_press_away: int = 0
	var press_home_ticks: int = 0
	var press_away_ticks: int = 0
	var intent_histogram: Dictionary = {}
	for tick: int in range(1, 91):
		engine.step_tick(1.0 / 30.0, tick % 3 == 0)
		if tick % 3 != 0:
			continue
		var home_press: int = 0
		var away_press: int = 0
		for player: PlayerMatchData in state.players:
			intent_histogram[player.intent] = int(intent_histogram.get(player.intent, 0)) + 1
			if player.intent != "press":
				continue
			if player.team_id == config.home_club_id:
				home_press += 1
			else:
				away_press += 1
		max_press_home = maxi(max_press_home, home_press)
		max_press_away = maxi(max_press_away, away_press)
		press_home_ticks += home_press
		press_away_ticks += away_press
	print(
		(
			"  max press per team per AI tick: home=%d away=%d | press ticks home=%d away=%d"
			% [max_press_home, max_press_away, press_home_ticks, press_away_ticks]
		)
	)
	print("  intent histogram over 30 AI ticks: %s" % intent_histogram)


func _check_stamina() -> void:
	print("== CHECK4 stamina drain, recovery, low stamina pace ==")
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
	var brain: PlayerBrainState = brains[sprinter.player_id]

	brain.fsm_state = "press"
	brain.target_position = sprinter.position + Vector2(30.0, 0.0)
	var start_pos: Vector2 = sprinter.position
	var start_stamina: float = sprinter.stamina
	for _i in range(60):
		steer.step_movement(players, brains, config, 1.0 / 30.0)
	var sprint_speed: float = sprinter.position.distance_to(start_pos) / 2.0
	print(
		(
			"  sprint 2s: stamina %.1f -> %.1f, avg speed %.2f m/s"
			% [start_stamina, sprinter.stamina, sprint_speed]
		)
	)

	var drained: float = sprinter.stamina
	brain.fsm_state = "hold_shape"
	brain.target_position = sprinter.position
	for _i in range(120):
		steer.step_movement(players, brains, config, 1.0 / 30.0)
	print("  hold_shape 4s: stamina %.1f -> %.1f" % [drained, sprinter.stamina])

	brain.fsm_state = "press"
	brain.target_position = sprinter.position + Vector2(30.0, 0.0)
	sprinter.stamina = 100.0
	var fresh_pos: Vector2 = sprinter.position
	for _i in range(60):
		steer.step_movement(players, brains, config, 1.0 / 30.0)
	var fresh_speed: float = sprinter.position.distance_to(fresh_pos) / 2.0
	sprinter.stamina = 15.0
	var tired_pos: Vector2 = sprinter.position
	for _i in range(60):
		steer.step_movement(players, brains, config, 1.0 / 30.0)
	var tired_speed: float = sprinter.position.distance_to(tired_pos) / 2.0
	print(
		"  sprint speed stamina=100: %.2f m/s vs stamina=15: %.2f m/s" % [fresh_speed, tired_speed]
	)


func _check_duels_and_saves() -> void:
	print("== CHECK5 duel win rate by attributes and GK save outcomes ==")
	var config: MatchConfigData = _make_config()
	var strong_data: PlayerData = _make_roster_player(
		"strong", {"tackling": 95, "strength": 90, "composure": 80}
	)
	var weak_data: PlayerData = _make_roster_player(
		"weak", {"dribbling": 95, "ball_control": 90, "composure": 85, "strength": 85}
	)
	var rng: MatchRng = MatchRng.new(7)
	var wins: int = 0
	var attempts: int = 200
	for _i in range(attempts):
		var challenger: PlayerMatchData = _make_player("strong", "home")
		var carrier: PlayerMatchData = _make_player("weak", "away")
		if DuelResolver.new().resolve_tackle(
			challenger, carrier, strong_data, weak_data, config.tuning, rng
		):
			wins += 1
	print(
		(
			"  strong tackler duel win rate: %d/%d (%.0f%%)"
			% [wins, attempts, float(wins) / attempts * 100.0]
		)
	)

	var gk_data: PlayerData = _make_roster_player(
		"gk", {"reflexes": 90, "handling": 90, "distribution": 60}
	)
	var gk: PlayerMatchData = _make_player("gk", "home")
	gk.role_group = "GK"
	gk.position = Vector2(34.0, 101.0)
	var ball: BallSnapshotData = BallSnapshotData.new()
	ball.position = Vector2(34.0, 99.0)
	ball.velocity = Vector2(0.0, -20.0)
	var save_rng: MatchRng = MatchRng.new(3)
	var catches: int = 0
	var parries: int = 0
	var goals: int = 0
	for _i in range(100):
		var outcome: String = DuelResolver.new().resolve_gk_save(
			gk, gk_data, ball, config.tuning, save_rng
		)
		if outcome == "catch":
			catches += 1
		elif outcome == "parry":
			parries += 1
		else:
			goals += 1
	print("  elite GK over 100 shots: catch=%d parry=%d conceded=%d" % [catches, parries, goals])

	var weak_gk_data: PlayerData = _make_roster_player(
		"gk_weak", {"reflexes": 20, "handling": 20, "distribution": 30}
	)
	catches = 0
	parries = 0
	goals = 0
	for _i in range(100):
		var outcome: String = DuelResolver.new().resolve_gk_save(
			gk, weak_gk_data, ball, config.tuning, save_rng
		)
		if outcome == "catch":
			catches += 1
		elif outcome == "parry":
			parries += 1
		else:
			goals += 1
	print("  weak GK over 100 shots: catch=%d parry=%d conceded=%d" % [catches, parries, goals])


func _check_tuning_and_snapshot() -> void:
	print("== CHECK6 tuning fields from JSON and snapshot roundtrip ==")
	var registry: DataRegistry = DataRegistry.new()
	var loaded: LoadResultData = registry.load_all("res://data")
	print("  registry load errors: %s" % loaded.errors)
	var tuning: MatchTuningData = registry.get_tuning()
	print(
		(
			(
				"  vision_range=%.1f-%.1f cone=%.0fdeg bubble=%.1fm memory=%.1fs "
				+ "stamina_drain=%.1f recover=%.1f tackle_cd=%d stagger=%d gk_reach=%.1fm"
			)
			% [
				tuning.vision_range_base_m,
				tuning.vision_range_max_m,
				tuning.vision_cone_half_deg,
				tuning.awareness_radius_m,
				tuning.memory_decay_sec,
				tuning.stamina_drain_rate,
				tuning.stamina_recovery_rate,
				tuning.tackle_cooldown_ticks,
				tuning.stagger_cooldown_ticks,
				tuning.gk_save_reach_m,
			]
		)
	)
	var snapshot: PlayerMatchData = PlayerMatchData.new()
	snapshot.intent = "press"
	snapshot.target_position = Vector2(12.0, 34.0)
	var restored: PlayerMatchData = PlayerMatchData.new().from_dict(snapshot.to_dict())
	print("  snapshot roundtrip: intent=%s target=%s" % [restored.intent, restored.target_position])


func _check_determinism() -> void:
	print("== CHECK7 determinism: same seed twice, 5400 ticks ==")
	var config_a: MatchConfigData = _make_builtin_config()
	var config_b: MatchConfigData = _make_builtin_config()
	var snap_a: String = _run_ticks_and_snapshot(config_a, 5400)
	var snap_b: String = _run_ticks_and_snapshot(config_b, 5400)
	print(
		(
			"  snapshots identical: %s (len %d vs %d)"
			% [snap_a == snap_b, snap_a.length(), snap_b.length()]
		)
	)
	var live_config: MatchConfigData = _make_builtin_config()
	var engine: MatchEngine = MatchEngine.new()
	var live_state: MatchStateData = engine.start_match(
		live_config, MatchRng.new(live_config.master_seed)
	)
	live_state.phase = "first_half"
	for tick: int in range(1, 61):
		engine.step_tick(1.0 / 30.0, tick % 3 == 0)
	var with_intent: int = 0
	var with_target: int = 0
	for player: PlayerMatchData in live_state.players:
		if not player.intent.is_empty():
			with_intent += 1
		if player.target_position != Vector2.ZERO:
			with_target += 1
	print(
		(
			"  live snapshot mirrors brain: %d/22 players carry intent, %d/22 carry target_position"
			% [with_intent, with_target]
		)
	)


func _run_ticks_and_snapshot(config: MatchConfigData, ticks: int) -> String:
	var runner: MatchRunner = MatchRunner.new()
	root.add_child(runner)
	runner.start_match(config)
	for _i in range(ticks):
		var state: MatchStateData = runner.get_match_state()
		if state.phase == "half_time":
			runner.resume_from_halftime()
		runner.step_tick()
		if runner.get_match_state().phase == "full_time":
			break
	var snapshot_json: String = JSON.stringify(runner.get_snapshot())
	runner.free()
	return snapshot_json


func _check_attribute_contrast() -> void:
	print("== CHECK8 attribute contrast: baseline vs boosted home, seed 2026 ==")
	var baseline_config: MatchConfigData = _make_builtin_config()
	var boosted_config: MatchConfigData = _make_builtin_config()
	_boost_home_attrs(boosted_config, 30)
	var baseline: Dictionary = _run_full_match(baseline_config)
	var boosted: Dictionary = _run_full_match(boosted_config)
	print(
		(
			"  baseline: score=%d-%d passes=%d comp=%d shots=%d conv=%.3f tackles=%d"
			% [
				baseline["home_score"],
				baseline["away_score"],
				baseline["home_passes"] + baseline["away_passes"],
				_baseline_completion(baseline),
				baseline["home_shots"] + baseline["away_shots"],
				_shot_conversion(baseline, "home"),
				baseline["home_tackles"] + baseline["away_tackles"],
			]
		)
	)
	print(
		(
			"  boosted : score=%d-%d passes=%d comp=%d shots=%d conv=%.3f tackles=%d"
			% [
				boosted["home_score"],
				boosted["away_score"],
				boosted["home_passes"] + boosted["away_passes"],
				_boosted_completion(boosted),
				boosted["home_shots"] + boosted["away_shots"],
				_shot_conversion(boosted, "home"),
				boosted["home_tackles"] + boosted["away_tackles"],
			]
		)
	)
	print(
		(
			"  home-only comp baseline=%.1f boosted=%.1f | home conv baseline=%.3f boosted=%.3f | home tackles %d -> %d"
			% [
				_pass_completion(baseline, "home"),
				_pass_completion(boosted, "home"),
				_shot_conversion(baseline, "home"),
				_shot_conversion(boosted, "home"),
				baseline["home_tackles"],
				boosted["home_tackles"],
			]
		)
	)


func _run_full_match(config: MatchConfigData) -> Dictionary:
	var runner: MatchRunner = MatchRunner.new()
	root.add_child(runner)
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
	var result: Dictionary = {
		"phase": state.phase,
		"home_score": state.home_score,
		"away_score": state.away_score,
		"home_shots": state.home_stats.shots,
		"away_shots": state.away_stats.shots,
		"home_goals": state.home_stats.goals,
		"away_goals": state.away_stats.goals,
		"home_passes": state.home_stats.passes,
		"away_passes": state.away_stats.passes,
		"home_passes_completed": state.home_stats.passes_completed,
		"away_passes_completed": state.away_stats.passes_completed,
		"home_tackles": state.home_stats.tackles,
		"away_tackles": state.away_stats.tackles,
	}
	runner.free()
	return result


func _pass_completion(result: Dictionary, side: String) -> float:
	var passes: int = int(result[side + "_passes"])
	if passes <= 0:
		return 0.0
	return float(int(result[side + "_passes_completed"])) / float(passes) * 100.0


func _shot_conversion(result: Dictionary, side: String) -> float:
	var shots: int = int(result[side + "_shots"])
	if shots <= 0:
		return 0.0
	return float(int(result[side + "_goals"])) / float(shots)


func _baseline_completion(result: Dictionary) -> int:
	return int(result["home_passes_completed"]) + int(result["away_passes_completed"])


func _boosted_completion(result: Dictionary) -> int:
	return int(result["home_passes_completed"]) + int(result["away_passes_completed"])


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


func _make_builtin_config() -> MatchConfigData:
	var registry: DataRegistry = DataRegistry.new()
	var loaded: LoadResultData = registry.load_all("res://data")
	if not loaded.errors.is_empty():
		print("LOAD ERRORS: ", loaded.errors)
		quit(1)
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
	if not result.errors.is_empty():
		print("CONFIG ERRORS: ", result.errors)
		quit(1)
	return result.config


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


func _frame_ids(players: Array[PlayerMatchData]) -> String:
	var ids: PackedStringArray = []
	for player: PlayerMatchData in players:
		ids.append(player.player_id)
	return str(ids)


func _frame_has(players: Array[PlayerMatchData], player_id: String) -> bool:
	for player: PlayerMatchData in players:
		if player.player_id == player_id:
			return true
	return false

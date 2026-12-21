extends GutTest

## Regression tests for player separation, loose-ball anti-looping, long passes
## to open teammates, and box-closing defensive compactness.


func test_player_steer_maintains_separation_between_players() -> void:
	var config: MatchConfigData = _make_config()
	var steer: PlayerSteer = PlayerSteer.new()
	var p1: PlayerMatchData = _make_player("h1", "home", Vector2(30.0, 50.0))
	var p2: PlayerMatchData = _make_player("h2", "home", Vector2(30.5, 50.0))
	var b1: PlayerBrainState = PlayerBrainState.new()
	b1.reset(p1.position)
	b1.fsm_state = "support"
	b1.target_position = Vector2(40.0, 50.0)
	var b2: PlayerBrainState = PlayerBrainState.new()
	b2.reset(p2.position)
	b2.fsm_state = "support"
	b2.target_position = Vector2(40.0, 50.0)
	var brains: Dictionary = {"h1": b1, "h2": b2}

	for _i: int in range(30):
		steer.step_movement([p1, p2], brains, config, 1.0 / 30.0)

	assert_gte(p1.position.distance_to(p2.position), 1.34)


func test_utility_ai_prefers_long_pass_to_open_teammate_and_scales_kick_speed() -> void:
	var config: MatchConfigData = _make_config()
	config.home_club.players = [
		_make_roster_player("h1", {"passing": 80, "vision": 80, "dribbling": 40}),
		_make_roster_player("h_short", {}),
		_make_roster_player("h_wide", {}),
	]
	config.away_club.players = [_make_roster_player("a_mark", {})]
	var carrier: PlayerMatchData = _make_player("h1", "home", Vector2(20.0, 60.0))
	carrier.facing_dir = Vector2(0.0, -1.0)
	var short_mate: PlayerMatchData = _make_player("h_short", "home", Vector2(23.5, 59.0))
	var marker: PlayerMatchData = _make_player("a_mark", "away", Vector2(24.0, 58.0))
	var wide_mate: PlayerMatchData = _make_player("h_wide", "home", Vector2(54.0, 44.0))
	var state: MatchStateData = _make_state([carrier, short_mate, marker, wide_mate])
	state.ball.owner_player_id = carrier.player_id
	state.ball.position = carrier.position
	var brain: PlayerBrainState = PlayerBrainState.new()
	brain.reset(carrier.position)
	# h_wide sits outside the vision cone but inside short term memory, so the
	# carrier may still consider it as a remembered pass target.
	brain.memory_positions["h_wide"] = wide_mate.position
	var frame: PerceptionFrame = PerceptionFrame.new()
	frame.known_ball_pos = state.ball.position
	frame.open_space_dir = Vector2(0.0, -1.0)
	frame.visible_teammates = [short_mate]
	frame.visible_opponents = [marker]

	var decision: Dictionary = UtilityAi.new().choose_action(
		carrier, config.home_club.players[0], brain, frame, state, config, false
	)
	assert_eq(decision["intent"], "pass")
	assert_eq(decision["target_player_id"], "h_wide")

	var fsm: PlayerFsm = PlayerFsm.new()
	fsm.set_brains({"h1": brain})
	fsm.apply_decision(carrier, brain, decision, state, config, MatchRng.new(5))
	assert_gt(
		state.ball.velocity.length(),
		config.tuning.kick_speed_pass_mps,
		"Long pass must kick harder than short pass base speed"
	)


func test_utility_ai_defenders_drop_and_compact_near_box() -> void:
	var config: MatchConfigData = _make_config()
	var defender: PlayerMatchData = _make_player("h_fb", "home", Vector2(10.0, 75.0))
	defender.role_group = "DEF"
	var opponent: PlayerMatchData = _make_player("a_st", "away", Vector2(34.0, 40.0))
	var state: MatchStateData = _make_state([defender, opponent])
	state.ball.owner_player_id = opponent.player_id
	state.ball.position = opponent.position
	var brain: PlayerBrainState = PlayerBrainState.new()
	brain.reset(Vector2(10.0, 75.0))
	var roster: PlayerData = _make_roster_player("h_fb", {"positioning": 70})
	var utility: UtilityAi = UtilityAi.new()

	var midfield_frame: PerceptionFrame = PerceptionFrame.new()
	midfield_frame.known_ball_pos = Vector2(34.0, 40.0)
	var midfield_dec: Dictionary = utility.choose_action(
		defender, roster, brain, midfield_frame, state, config, false
	)
	var midfield_tgt: Vector2 = midfield_dec["target_pos"]

	opponent.position = Vector2(34.0, 88.0)
	state.ball.position = opponent.position
	var box_frame: PerceptionFrame = PerceptionFrame.new()
	box_frame.known_ball_pos = opponent.position
	var box_dec: Dictionary = utility.choose_action(
		defender, roster, brain, box_frame, state, config, false
	)
	var box_tgt: Vector2 = box_dec["target_pos"]

	assert_gt(box_tgt.y, midfield_tgt.y, "Defender must drop deeper toward own goal (Y=105)")
	assert_gt(box_tgt.x, midfield_tgt.x, "Wide defender must compact inward toward goal corridor")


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


func _make_player(player_id: String, team_id: String, pos: Vector2) -> PlayerMatchData:
	var player: PlayerMatchData = PlayerMatchData.new()
	player.player_id = player_id
	player.team_id = team_id
	player.position = pos
	return player


func _make_roster_player(player_id: String, attrs: Dictionary) -> PlayerData:
	return PlayerData.new().from_dict({"id": player_id, "shirt_number": 9, "outfield_attrs": attrs})

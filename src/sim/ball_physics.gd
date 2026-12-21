class_name BallPhysics
extends RefCounted


func step(
	ball: BallSnapshotData,
	players: Array[PlayerMatchData],
	config: MatchConfigData,
	half_number: int,
	delta_seconds: float
) -> String:
	var result: Dictionary = step_with_result(ball, players, config, half_number, delta_seconds)
	return str(result.get("scoring_team_id", ""))


func step_with_result(
	ball: BallSnapshotData,
	players: Array[PlayerMatchData],
	config: MatchConfigData,
	half_number: int,
	delta_seconds: float
) -> Dictionary:
	var default_result: Dictionary = {
		"scoring_team_id": "",
		"exit_type": "",
		"restart_team_id": "",
		"spot_pos": Vector2.ZERO,
	}
	if ball == null or config == null or config.tuning == null:
		push_error("BallPhysics requires a ball and complete match configuration")
		return default_result
	if not is_finite(delta_seconds) or delta_seconds <= 0.0:
		return default_result

	var owner: PlayerMatchData = _find_player(players, ball.owner_player_id)
	if owner != null:
		ball.position = owner.position
		ball.velocity = owner.velocity
		ball.last_touch_player_id = owner.player_id
		ball.last_touch_team_id = owner.team_id
		return default_result
	ball.owner_player_id = ""

	ball.velocity *= exp(-config.tuning.ball_drag * delta_seconds)
	ball.position += ball.velocity * delta_seconds
	var scoring_team_id: String = _goal_team(ball.position, config, half_number)
	if not scoring_team_id.is_empty():
		ball.velocity = Vector2.ZERO
		ball.kick_cooldown_ticks = 0
		default_result.scoring_team_id = scoring_team_id
		return default_result

	var exit_result: Dictionary = _detect_boundary_exit(ball, config, half_number)
	if not exit_result.get("exit_type", "").is_empty():
		return exit_result

	ball.kick_cooldown_ticks = maxi(ball.kick_cooldown_ticks - 1, 0)
	if (
		ball.kick_cooldown_ticks == 0
		and ball.velocity.length() <= config.tuning.ball_max_control_speed_mps
	):
		_capture_ball(ball, players, config)
	return default_result


func _goal_team(position: Vector2, config: MatchConfigData, half_number: int) -> String:
	var tuning: MatchTuningData = config.tuning
	var goal_left: float = (tuning.pitch_width_m - tuning.goal_width_m) * 0.5
	var goal_right: float = goal_left + tuning.goal_width_m
	if position.x < goal_left or position.x > goal_right:
		return ""
	if position.y < 0.0:
		return config.home_club_id if half_number == 1 else config.away_club_id
	if position.y > tuning.pitch_length_m:
		return config.away_club_id if half_number == 1 else config.home_club_id
	return ""


func _detect_boundary_exit(
	ball: BallSnapshotData, config: MatchConfigData, half_number: int
) -> Dictionary:
	var result: Dictionary = {
		"scoring_team_id": "",
		"exit_type": "",
		"restart_team_id": "",
		"spot_pos": Vector2.ZERO,
	}
	var width: float = config.tuning.pitch_width_m
	var length: float = config.tuning.pitch_length_m
	var goal_width: float = config.tuning.goal_width_m

	if ball.position.y < 0.0 or ball.position.y > length:
		var goal_left: float = (width - goal_width) * 0.5
		var goal_right: float = goal_left + goal_width
		if ball.position.x >= goal_left and ball.position.x <= goal_right:
			return result

		var defending_team: String = _defending_team_at_exit(config, half_number, ball.position)
		var last_touch: String = ball.last_touch_team_id
		if last_touch.is_empty():
			last_touch = defending_team

		if last_touch == defending_team:
			result.exit_type = "corner"
			result.restart_team_id = (
				config.away_club_id
				if defending_team == config.home_club_id
				else config.home_club_id
			)
		else:
			result.exit_type = "goal_kick"
			result.restart_team_id = defending_team

		if result.exit_type == "goal_kick":
			var goal_y: float = MatchSides.defending_goal_y(defending_team, config, half_number)
			result.spot_pos = Vector2(
				width * 0.5,
				(
					config.tuning.goal_kick_spot_offset_m
					if goal_y == 0.0
					else length - config.tuning.goal_kick_spot_offset_m
				)
			)
		else:
			result.spot_pos = Vector2(
				0.0 if ball.position.x < width * 0.5 else width,
				0.0 if ball.position.y < length * 0.5 else length
			)
		return result

	if ball.position.x < 0.0 or ball.position.x > width:
		result.exit_type = "throw_in"
		result.spot_pos = Vector2(
			0.0 if ball.position.x < 0.0 else width, clampf(ball.position.y, 1.0, length - 1.0)
		)
		var last_touch: String = ball.last_touch_team_id
		if last_touch.is_empty():
			last_touch = _defending_team_at_exit(config, half_number, result.spot_pos)
		result.restart_team_id = (
			config.away_club_id if last_touch == config.home_club_id else config.home_club_id
		)
		return result

	return result


func _defending_team_at_exit(config: MatchConfigData, half_number: int, pos: Vector2) -> String:
	if pos.y < config.tuning.pitch_length_m * 0.5:
		return config.away_club_id if half_number == 1 else config.home_club_id
	return config.home_club_id if half_number == 1 else config.away_club_id


func _capture_ball(
	ball: BallSnapshotData, players: Array[PlayerMatchData], config: MatchConfigData
) -> void:
	var capture_radius_squared: float = pow(config.tuning.ball_capture_radius_m, 2.0)
	var chosen_player: PlayerMatchData = null
	var chosen_slot_index: int = 2147483647
	var chosen_distance_squared: float = INF
	for player: PlayerMatchData in players:
		var distance_squared: float = player.position.distance_squared_to(ball.position)
		if distance_squared > capture_radius_squared:
			continue
		var slot_index: int = _slot_index(config, player.player_id)
		if (
			chosen_player == null
			or distance_squared < chosen_distance_squared
			or (
				distance_squared == chosen_distance_squared
				and (
					slot_index < chosen_slot_index
					or (
						slot_index == chosen_slot_index
						and player.player_id < chosen_player.player_id
					)
				)
			)
		):
			chosen_player = player
			chosen_slot_index = slot_index
			chosen_distance_squared = distance_squared
	if chosen_player != null:
		ball.owner_player_id = chosen_player.player_id
		ball.last_touch_player_id = chosen_player.player_id
		ball.last_touch_team_id = chosen_player.team_id
		ball.velocity = Vector2.ZERO


func _slot_index(config: MatchConfigData, player_id: String) -> int:
	for slot: TacticalSlotData in config.home_setup.slots:
		if slot.player_id == player_id:
			return slot.slot_index
	for slot: TacticalSlotData in config.away_setup.slots:
		if slot.player_id == player_id:
			return slot.slot_index
	return 2147483647


func _find_player(players: Array[PlayerMatchData], player_id: String) -> PlayerMatchData:
	if player_id.is_empty():
		return null
	for player: PlayerMatchData in players:
		if player.player_id == player_id:
			return player
	return null

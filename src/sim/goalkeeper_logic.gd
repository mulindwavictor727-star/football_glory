class_name GoalkeeperLogic
extends RefCounted

var _target_positions: Dictionary = {}


func clear_target(player_id: String) -> void:
	_target_positions.erase(player_id)


func update_targets(
	players: Array[PlayerMatchData],
	ball: BallSnapshotData,
	config: MatchConfigData,
	half_number: int
) -> void:
	var owner: PlayerMatchData = _find_player(players, ball.owner_player_id)
	for player: PlayerMatchData in players:
		if player.role_group != "GK":
			continue
		var attacks_up: bool = (
			MatchSides.attack_direction(player.team_id, config, half_number) < 0.0
		)
		var own_goal_y: float = config.tuning.pitch_length_m if attacks_up else 0.0
		var direction: float = -1.0 if attacks_up else 1.0
		var attack_depth: float = 0.0
		if owner != null and owner.team_id == player.team_id:
			attack_depth = (
				1.0 - ball.position.y / config.tuning.pitch_length_m
				if attacks_up
				else ball.position.y / config.tuning.pitch_length_m
			)
		var advance: float = config.tuning.gk_base_offset_m
		if attack_depth > 0.0:
			var advance_ratio: float = clampf((attack_depth - 0.35) / 0.55, 0.0, 1.0)
			advance = lerpf(
				config.tuning.gk_base_offset_m, config.tuning.gk_max_advance_m, advance_ratio
			)
		var target_x: float = clampf(
			ball.position.x,
			config.tuning.pitch_width_m * 0.5 - config.tuning.gk_goal_track_half_width_m,
			config.tuning.pitch_width_m * 0.5 + config.tuning.gk_goal_track_half_width_m
		)
		_target_positions[player.player_id] = Vector2(target_x, own_goal_y + direction * advance)


func step_movement(
	players: Array[PlayerMatchData],
	config: MatchConfigData,
	delta_seconds: float,
	brain_overrides: Dictionary = {}
) -> void:
	if not is_finite(delta_seconds) or delta_seconds <= 0.0:
		return
	for player: PlayerMatchData in players:
		if player.role_group != "GK":
			continue
		var target: Vector2 = _target_positions.get(player.player_id, player.position)
		if brain_overrides.has(player.player_id):
			var override_brain: PlayerBrainState = brain_overrides[player.player_id]
			if override_brain != null:
				target = override_brain.target_position
		var displacement: Vector2 = target - player.position
		var max_distance: float = config.tuning.gk_lateral_speed_mps * delta_seconds
		if displacement.length() <= max_distance:
			player.velocity = displacement / delta_seconds
			player.position = target
		elif max_distance > 0.0:
			player.velocity = displacement.normalized() * config.tuning.gk_lateral_speed_mps
			player.position += player.velocity * delta_seconds
		else:
			player.velocity = Vector2.ZERO
		if player.velocity.length_squared() > 0.0:
			player.facing_dir = player.velocity.normalized()
		player.state = "goalkeeper"


func _find_player(players: Array[PlayerMatchData], player_id: String) -> PlayerMatchData:
	if player_id.is_empty():
		return null
	for player: PlayerMatchData in players:
		if player.player_id == player_id:
			return player
	return null

class_name PlayerPerception
extends RefCounted

## Builds a PerceptionFrame for one player each 10 Hz AI tick.
## Vision is a forward cone scaled by the vision attribute plus a 360 degree
## close awareness bubble; everything else decays out of short term memory.

const FAR_DISTANCE_M: float = 9999.0
const OPEN_SPACE_OPPONENT_RANGE_M: float = 30.0
const PITCH_EDGE_MARGIN_M: float = 6.0
const BALL_MEMORY_LEAD_CAP_SEC: float = 0.5


func build_frame(
	player: PlayerMatchData, brain: PlayerBrainState, state: MatchStateData, config: MatchConfigData
) -> PerceptionFrame:
	var frame: PerceptionFrame = PerceptionFrame.new()
	if player == null or brain == null or state == null or config == null:
		return frame
	var tuning: MatchTuningData = config.tuning
	var dt: float = 1.0 / float(maxi(tuning.ai_tick_hz, 1))

	var vision: int = _vision_attribute(player, config)
	var vision_t: float = clampf(float(vision) / 100.0, 0.0, 1.0)
	var vision_range: float = lerpf(tuning.vision_range_base_m, tuning.vision_range_max_m, vision_t)
	var cone_cos: float = cos(deg_to_rad(tuning.vision_cone_half_deg))
	var facing: Vector2 = _facing_direction(player, config, state)
	var pitch_center: Vector2 = Vector2(tuning.pitch_width_m * 0.5, tuning.pitch_length_m * 0.5)
	frame.facing_dir = facing
	frame.vision_cone_half_deg = tuning.vision_cone_half_deg
	frame.vision_range_m = vision_range
	frame.awareness_radius_m = tuning.awareness_radius_m

	_age_player_memories(brain, dt, tuning.memory_decay_sec)
	brain.ball_memory_age_sec += dt

	for other: PlayerMatchData in state.players:
		if other.player_id == player.player_id:
			continue
		var offset: Vector2 = other.position - player.position
		var dist: float = offset.length()
		if _is_visible(offset, dist, facing, vision_range, tuning.awareness_radius_m, cone_cos):
			brain.memory_positions[other.player_id] = other.position
			brain.memory_ages_sec[other.player_id] = 0.0
			if other.team_id == player.team_id:
				frame.visible_teammates.append(other)
			else:
				frame.visible_opponents.append(other)
				frame.nearest_opponent_dist_m = minf(frame.nearest_opponent_dist_m, dist)
				frame.pressure_score += clampf(1.0 - dist / vision_range, 0.0, 1.0)

	if state.ball != null:
		var ball_offset: Vector2 = state.ball.position - player.position
		var ball_dist: float = ball_offset.length()
		frame.ball_visible = _is_visible(
			ball_offset, ball_dist, facing, vision_range, tuning.awareness_radius_m, cone_cos
		)
		if frame.ball_visible:
			brain.ball_last_seen_pos = state.ball.position
			brain.ball_last_seen_vel = state.ball.velocity
			brain.ball_last_seen_valid = true
			brain.ball_memory_age_sec = 0.0

	if frame.ball_visible:
		frame.known_ball_pos = state.ball.position
	elif brain.ball_last_seen_valid:
		var lead_sec: float = minf(
			brain.ball_memory_age_sec, minf(tuning.memory_decay_sec, BALL_MEMORY_LEAD_CAP_SEC)
		)
		frame.known_ball_pos = _clamp_to_pitch(
			brain.ball_last_seen_pos + brain.ball_last_seen_vel * lead_sec, tuning
		)
	else:
		frame.known_ball_pos = pitch_center

	frame.open_space_dir = _open_space_dir(player, frame, config, state)
	return frame


func _is_visible(
	offset: Vector2,
	dist: float,
	facing: Vector2,
	vision_range: float,
	awareness_radius: float,
	cone_cos: float
) -> bool:
	if dist <= awareness_radius:
		return true
	if dist > vision_range or dist <= 0.001:
		return false
	return offset.normalized().dot(facing) >= cone_cos


func _facing_direction(
	player: PlayerMatchData, config: MatchConfigData, state: MatchStateData
) -> Vector2:
	if player.facing_dir.length_squared() > 0.001:
		return player.facing_dir.normalized()
	if player.velocity.length_squared() > 0.001:
		return player.velocity.normalized()
	var half_number: int = state.half_number if state != null else 1
	var attack: float = MatchSides.attack_direction(player.team_id, config, half_number)
	return Vector2(0.0, attack)


func _vision_attribute(player: PlayerMatchData, config: MatchConfigData) -> int:
	var roster_player: PlayerData = _find_roster_player(player.player_id, config)
	if roster_player == null:
		return 50
	return roster_player.outfield_attrs.vision


func _find_roster_player(player_id: String, config: MatchConfigData) -> PlayerData:
	for roster_player: PlayerData in config.home_club.players:
		if roster_player.id == player_id:
			return roster_player
	for roster_player: PlayerData in config.away_club.players:
		if roster_player.id == player_id:
			return roster_player
	return null


func _age_player_memories(brain: PlayerBrainState, dt: float, decay_sec: float) -> void:
	var seen_ids: Array[String] = []
	for player_id: Variant in brain.memory_positions:
		var id: String = str(player_id)
		seen_ids.append(id)
		brain.memory_ages_sec[id] = float(brain.memory_ages_sec.get(id, 0.0)) + dt
	# Entries for players no longer tracked are dropped once fully decayed.
	for id: String in seen_ids:
		if float(brain.memory_ages_sec.get(id, 0.0)) > decay_sec:
			brain.memory_positions.erase(id)
			brain.memory_ages_sec.erase(id)


func _clamp_to_pitch(pos: Vector2, tuning: MatchTuningData) -> Vector2:
	return Vector2(
		clampf(pos.x, 0.0, tuning.pitch_width_m),
		clampf(pos.y, 0.0, tuning.pitch_length_m),
	)


func _open_space_dir(
	player: PlayerMatchData, frame: PerceptionFrame, config: MatchConfigData, state: MatchStateData
) -> Vector2:
	var half_number: int = 1
	if state != null and state.phase == "second_half":
		half_number = 2
	var attack_y: float = MatchSides.attack_direction(player.team_id, config, half_number)
	var goal_center: Vector2 = Vector2(
		config.tuning.pitch_width_m * 0.5, 0.0 if attack_y < 0.0 else config.tuning.pitch_length_m
	)
	var open_dir: Vector2 = (goal_center - player.position).normalized()
	for opponent: PlayerMatchData in frame.visible_opponents:
		var away: Vector2 = player.position - opponent.position
		var dist: float = away.length()
		if dist <= 0.001:
			continue
		open_dir += away.normalized() * (1.0 - clampf(dist / OPEN_SPACE_OPPONENT_RANGE_M, 0.0, 1.0))
	var edge_margin: float = PITCH_EDGE_MARGIN_M
	var pitch_w: float = config.tuning.pitch_width_m
	var pitch_l: float = config.tuning.pitch_length_m
	if player.position.x < edge_margin:
		open_dir.x += (edge_margin - player.position.x) / edge_margin
	elif player.position.x > pitch_w - edge_margin:
		open_dir.x -= (player.position.x - (pitch_w - edge_margin)) / edge_margin
	if player.position.y < edge_margin:
		open_dir.y += (edge_margin - player.position.y) / edge_margin
	elif player.position.y > pitch_l - edge_margin:
		open_dir.y -= (player.position.y - (pitch_l - edge_margin)) / edge_margin
	if open_dir.length_squared() <= 0.001:
		return Vector2(0.0, attack_y)
	return open_dir.normalized()

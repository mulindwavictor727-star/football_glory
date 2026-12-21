class_name SetPieceLogic
extends RefCounted

## Manages set piece positioning, taker selection, and restart execution
## for throw ins, corners, and goal kicks. Runs at 30 Hz during set piece
## setup phases inside MatchEngine.

const TAKER_READY_DIST_M: float = 0.8
const BALL_INWARD_OFFSET_M: float = 0.15


func prepare_restart(
	state: MatchStateData,
	config: MatchConfigData,
	half_number: int,
	exit_result: Dictionary,
	rng: MatchRng = null
) -> Dictionary:
	var targets: Dictionary = {}
	if state == null or config == null or state.set_piece == null:
		return targets
	if not state.set_piece.active:
		return targets

	var restart_type: String = str(exit_result.get("exit_type", ""))
	var team_id: String = str(exit_result.get("restart_team_id", ""))
	var spot_pos: Vector2 = exit_result.get("spot_pos", Vector2.ZERO)

	var taker_id: String = _select_taker(
		state, config, half_number, restart_type, team_id, spot_pos
	)
	state.set_piece.taker_player_id = taker_id

	for idx: int in range(state.players.size()):
		var player: PlayerMatchData = state.players[idx]
		var target: Vector2 = _compute_target_position(
			player, state, config, half_number, restart_type, team_id, spot_pos, taker_id, idx, rng
		)
		targets[player.player_id] = target

	return targets


func step_setup(
	state: MatchStateData,
	_brains: Dictionary,
	config: MatchConfigData,
	half_number: int,
	_delta_seconds: float,
	rng: MatchRng
) -> bool:
	if state == null or state.set_piece == null or config == null:
		return false
	if not state.set_piece.active:
		return false

	var taker: PlayerMatchData = _find_player(state.players, state.set_piece.taker_player_id)
	var ready: bool = false

	if taker != null:
		var dist_to_spot: float = taker.position.distance_to(state.set_piece.spot_pos)
		ready = dist_to_spot <= TAKER_READY_DIST_M

	if ready or state.set_piece.setup_elapsed_sec >= config.tuning.set_piece_setup_timeout_sec:
		state.set_piece.substate = "ready"
		if not ready and taker != null:
			taker.position = state.set_piece.spot_pos
			taker.velocity = Vector2.ZERO
		if state.set_piece.ready_elapsed_sec >= config.tuning.set_piece_ready_delay_sec:
			_execute_restart(state, config, half_number, rng)
			return true

	return false


func _select_taker(
	state: MatchStateData,
	config: MatchConfigData,
	half_number: int,
	restart_type: String,
	team_id: String,
	spot_pos: Vector2
) -> String:
	var candidates: Array[PlayerMatchData] = []
	var outfielders: Array[PlayerMatchData] = []
	for player: PlayerMatchData in state.players:
		if player.team_id != team_id:
			continue
		candidates.append(player)
		if player.role_group != "GK":
			outfielders.append(player)

	if candidates.is_empty():
		return ""

	if restart_type == "goal_kick":
		for player: PlayerMatchData in candidates:
			if player.role_group == "GK":
				return player.player_id
		return _nearest_player(candidates, spot_pos)
	if restart_type == "throw_in":
		return _select_throw_in_taker(candidates, outfielders, spot_pos, config)
	if restart_type == "corner":
		return _select_corner_taker(candidates, outfielders, team_id, config, half_number, spot_pos)

	return _nearest_player(outfielders if not outfielders.is_empty() else candidates, spot_pos)


func _select_throw_in_taker(
	candidates: Array[PlayerMatchData],
	outfielders: Array[PlayerMatchData],
	spot_pos: Vector2,
	config: MatchConfigData
) -> String:
	var same_flank_fb: PlayerMatchData = null
	var best_fb_dist: float = INF
	var half_width: float = config.tuning.pitch_width_m * 0.5
	for player: PlayerMatchData in outfielders:
		if _position_code_for(player.player_id, player.team_id, config) != "FB":
			continue
		var on_same_flank: bool = (
			(spot_pos.x < half_width and player.position.x < half_width)
			or (spot_pos.x > half_width and player.position.x > half_width)
		)
		if on_same_flank:
			var dist: float = player.position.distance_to(spot_pos)
			if dist <= 15.0 and dist < best_fb_dist:
				same_flank_fb = player
				best_fb_dist = dist
	if same_flank_fb != null:
		return same_flank_fb.player_id
	return _nearest_player(outfielders if not outfielders.is_empty() else candidates, spot_pos)


func _select_corner_taker(
	candidates: Array[PlayerMatchData],
	outfielders: Array[PlayerMatchData],
	team_id: String,
	config: MatchConfigData,
	half_number: int,
	spot_pos: Vector2
) -> String:
	var best_outfielder: PlayerMatchData = null
	var best_score: int = -1
	var own_goal_y: float = MatchSides.defending_goal_y(team_id, config, half_number)
	var length: float = config.tuning.pitch_length_m
	for player: PlayerMatchData in outfielders:
		var in_attacking_third: bool = (
			player.position.y >= length * 0.67
			if own_goal_y == 0.0
			else player.position.y <= length * 0.33
		)
		var roster: PlayerData = _find_roster_player(player.player_id, config)
		if roster == null:
			continue
		var score: int = roster.outfield_attrs.passing + roster.outfield_attrs.shooting
		if in_attacking_third:
			score += 20
		if score > best_score:
			best_score = score
			best_outfielder = player
	if best_outfielder != null:
		return best_outfielder.player_id
	return _nearest_player(outfielders if not outfielders.is_empty() else candidates, spot_pos)


func _compute_target_position(
	player: PlayerMatchData,
	_state: MatchStateData,
	config: MatchConfigData,
	half_number: int,
	restart_type: String,
	team_id: String,
	spot_pos: Vector2,
	taker_id: String,
	player_idx: int,
	rng: MatchRng
) -> Vector2:
	if player.player_id == taker_id:
		return spot_pos

	var is_taker_team: bool = player.team_id == team_id
	var width: float = config.tuning.pitch_width_m
	var length: float = config.tuning.pitch_length_m

	if not is_taker_team:
		return _opponent_target(player, config, half_number, restart_type, team_id, spot_pos)

	if restart_type == "goal_kick" and player.role_group == "GK":
		return spot_pos

	if restart_type == "corner":
		return _corner_attacker_target(player, spot_pos, width, length, player_idx, rng)

	var to_spot: Vector2 = spot_pos - player.position
	var dist: float = to_spot.length()
	if dist > 15.0:
		return player.position + to_spot.normalized() * 15.0
	return player.position


func _corner_attacker_target(
	player: PlayerMatchData,
	spot_pos: Vector2,
	width: float,
	length: float,
	player_idx: int,
	rng: MatchRng
) -> Vector2:
	if player.role_group == "GK":
		return player.position
	var corner_goal_y: float = 0.0 if spot_pos.y < length * 0.5 else length
	var inward_y: float = 1.0 if corner_goal_y == 0.0 else -1.0
	var center_x: float = width * 0.5
	var box_half_w: float = 20.16
	var in_box: bool = (
		absf(player.position.x - center_x) <= box_half_w
		and absf(player.position.y - corner_goal_y) <= 16.5
	)
	if in_box or player.role_group in ["FWD", "MID"]:
		var x_off: float = (
			rng.ball.randf_range(-9.0, 9.0) if rng != null else float((player_idx % 5) - 2) * 3.5
		)
		var y_off: float = (
			rng.ball.randf_range(4.0, 14.0) if rng != null else 5.0 + float(player_idx % 4) * 2.5
		)
		return Vector2(
			clampf(center_x + x_off, 2.0, width - 2.0),
			clampf(corner_goal_y + inward_y * y_off, 2.0, length - 2.0)
		)
	return player.position


func _opponent_target(
	player: PlayerMatchData,
	config: MatchConfigData,
	half_number: int,
	restart_type: String,
	team_id: String,
	spot_pos: Vector2
) -> Vector2:
	var width: float = config.tuning.pitch_width_m
	var length: float = config.tuning.pitch_length_m

	if restart_type == "throw_in" or restart_type == "corner":
		var clearance: float = (
			config.tuning.throw_in_opponent_clearance_m
			if restart_type == "throw_in"
			else config.tuning.corner_opponent_clearance_m
		)
		if player.role_group == "GK":
			if player.position.distance_to(spot_pos) >= clearance:
				return player.position
			var gk_goal_y: float = MatchSides.defending_goal_y(player.team_id, config, half_number)
			return Vector2(width * 0.5, 2.0 if gk_goal_y == 0.0 else length - 2.0)
		var offset: Vector2 = player.position - spot_pos
		var dist: float = offset.length()
		if dist >= clearance:
			return player.position
		var inward: Vector2 = _inward_clearance_dir(restart_type, spot_pos, width, length)
		var dir: Vector2 = offset.normalized() if dist > 0.001 else inward
		var pushed: Vector2 = Vector2(
			clampf(spot_pos.x + dir.x * clearance, 0.0, width),
			clampf(spot_pos.y + dir.y * clearance, 0.0, length)
		)
		if pushed.distance_to(spot_pos) < clearance - 0.01:
			pushed = Vector2(
				clampf(spot_pos.x + inward.x * clearance, 0.0, width),
				clampf(spot_pos.y + inward.y * clearance, 0.0, length)
			)
		return pushed

	if restart_type == "goal_kick":
		var goal_y: float = MatchSides.defending_goal_y(team_id, config, half_number)
		var penalty_area_y: float = 16.5
		var min_y: float = penalty_area_y if goal_y == 0.0 else 0.0
		var max_y: float = length if goal_y == 0.0 else length - penalty_area_y
		return Vector2(
			clampf(player.position.x, 0.0, width), clampf(player.position.y, min_y, max_y)
		)

	return player.position


func _execute_restart(
	state: MatchStateData, config: MatchConfigData, half_number: int, rng: MatchRng
) -> void:
	if state == null or state.ball == null or state.set_piece == null:
		return

	var restart_type: String = state.set_piece.restart_type
	var team_id: String = state.set_piece.team_id
	var spot_pos: Vector2 = state.set_piece.spot_pos

	var speed: float = _restart_speed(restart_type, config)
	var target_pos: Vector2 = _restart_target(state, config, half_number, team_id, spot_pos)

	var kick_dir: Vector2 = (target_pos - spot_pos).normalized()
	if kick_dir.length_squared() <= 0.0:
		kick_dir = Vector2(0.0, MatchSides.attack_direction(team_id, config, half_number))
	var variance: float = rng.ball.randf_range(-0.15, 0.15) if rng != null else 0.0
	var angle: float = kick_dir.angle() + variance
	var clamped_dir: Vector2 = _clamp_inward_dir(
		Vector2.from_angle(angle), restart_type, spot_pos, config, team_id, half_number
	)

	var launch_pos: Vector2 = _launch_pos(restart_type, spot_pos, config, team_id, half_number)

	state.ball.position = launch_pos
	state.ball.velocity = clamped_dir * speed
	state.ball.kick_cooldown_ticks = config.tuning.kick_cooldown_ticks
	state.ball.last_touch_player_id = state.set_piece.taker_player_id
	state.ball.last_touch_team_id = team_id


func _clamp_inward_dir(
	dir: Vector2,
	restart_type: String,
	spot_pos: Vector2,
	config: MatchConfigData,
	team_id: String,
	half_number: int
) -> Vector2:
	var out: Vector2 = dir
	var half_width: float = config.tuning.pitch_width_m * 0.5
	var half_length: float = config.tuning.pitch_length_m * 0.5
	if restart_type == "throw_in":
		out.x = maxf(out.x, 0.15) if spot_pos.x <= half_width else minf(out.x, -0.15)
	elif restart_type == "corner":
		out.x = maxf(out.x, 0.15) if spot_pos.x <= half_width else minf(out.x, -0.15)
		out.y = maxf(out.y, 0.15) if spot_pos.y <= half_length else minf(out.y, -0.15)
	elif restart_type == "goal_kick":
		var attack_y: float = MatchSides.attack_direction(team_id, config, half_number)
		out.y = maxf(out.y, 0.15) if attack_y > 0.0 else minf(out.y, -0.15)
	return out.normalized()


func _restart_speed(restart_type: String, config: MatchConfigData) -> float:
	if restart_type == "corner":
		return config.tuning.corner_kick_speed_mps
	if restart_type == "goal_kick":
		return config.tuning.goal_kick_speed_mps
	return config.tuning.throw_in_speed_mps


func _restart_target(
	state: MatchStateData,
	config: MatchConfigData,
	half_number: int,
	team_id: String,
	spot_pos: Vector2
) -> Vector2:
	var target_player: PlayerMatchData = _select_pass_target(state, config, team_id, spot_pos)
	if target_player != null:
		return target_player.position
	var fallback_outfielders: Array[PlayerMatchData] = []
	for player: PlayerMatchData in state.players:
		if player.team_id != team_id or player.role_group == "GK":
			continue
		if state.set_piece != null and player.player_id == state.set_piece.taker_player_id:
			continue
		fallback_outfielders.append(player)
	var nearest_id: String = _nearest_player(fallback_outfielders, spot_pos)
	var nearest_teammate: PlayerMatchData = _find_player(fallback_outfielders, nearest_id)
	if nearest_teammate != null:
		return nearest_teammate.position
	var half_width: float = config.tuning.pitch_width_m * 0.5
	var attack_y: float = MatchSides.attack_direction(team_id, config, half_number)
	var inward_x: float = 1.0 if spot_pos.x < half_width else -1.0
	return spot_pos + Vector2(inward_x, attack_y).normalized() * 20.0


func _launch_pos(
	restart_type: String,
	spot_pos: Vector2,
	config: MatchConfigData,
	team_id: String,
	half_number: int
) -> Vector2:
	var launch_pos: Vector2 = spot_pos
	if restart_type == "throw_in":
		launch_pos.x += BALL_INWARD_OFFSET_M if spot_pos.x == 0.0 else -BALL_INWARD_OFFSET_M
	elif restart_type == "goal_kick":
		var attack_y: float = MatchSides.attack_direction(team_id, config, half_number)
		launch_pos.y += attack_y * BALL_INWARD_OFFSET_M
	else:
		launch_pos.y += BALL_INWARD_OFFSET_M if spot_pos.y == 0.0 else -BALL_INWARD_OFFSET_M
	return launch_pos


func _select_pass_target(
	state: MatchStateData, config: MatchConfigData, team_id: String, spot_pos: Vector2
) -> PlayerMatchData:
	var candidates: Array[PlayerMatchData] = []
	for player: PlayerMatchData in state.players:
		if player.team_id != team_id:
			continue
		if player.role_group == "GK" and state.set_piece.restart_type != "goal_kick":
			continue
		candidates.append(player)

	if candidates.is_empty():
		return null

	var best: PlayerMatchData = null
	var best_score: float = -INF
	for player: PlayerMatchData in candidates:
		var to_player: Vector2 = player.position - spot_pos
		var dist: float = to_player.length()
		if dist < 6.0 or dist > 42.0:
			continue
		var score: float = 50.0 - dist
		var pos_code: String = _position_code_for(player.player_id, team_id, config)
		if pos_code == "FB" or pos_code == "W":
			score += 10.0
		if score > best_score:
			best_score = score
			best = player

	return best


func _inward_clearance_dir(
	restart_type: String, spot_pos: Vector2, width: float, length: float
) -> Vector2:
	if restart_type == "throw_in":
		return Vector2(1.0 if spot_pos.x < width * 0.5 else -1.0, 0.0)
	return (
		Vector2(
			1.0 if spot_pos.x < width * 0.5 else -1.0, 1.0 if spot_pos.y < length * 0.5 else -1.0
		)
		. normalized()
	)


func _position_code_for(player_id: String, team_id: String, config: MatchConfigData) -> String:
	if config == null or player_id.is_empty():
		return ""
	var setup: TacticalSetupData = (
		config.home_setup if team_id == config.home_club_id else config.away_setup
	)
	if setup == null:
		return ""
	for slot: TacticalSlotData in setup.slots:
		if slot.player_id == player_id:
			return slot.position_code
	return ""


func _nearest_player(candidates: Array[PlayerMatchData], pos: Vector2) -> String:
	var best: PlayerMatchData = null
	var best_dist: float = INF
	for player: PlayerMatchData in candidates:
		var dist: float = player.position.distance_to(pos)
		if dist < best_dist or (dist == best_dist and player.player_id < best.player_id):
			best_dist = dist
			best = player
	return best.player_id if best != null else ""


func _find_player(players: Array[PlayerMatchData], player_id: String) -> PlayerMatchData:
	if player_id.is_empty():
		return null
	for player: PlayerMatchData in players:
		if player.player_id == player_id:
			return player
	return null


func _find_roster_player(player_id: String, config: MatchConfigData) -> PlayerData:
	for roster: PlayerData in config.home_club.players:
		if roster.id == player_id:
			return roster
	for roster: PlayerData in config.away_club.players:
		if roster.id == player_id:
			return roster
	return null

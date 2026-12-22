class_name PlayerFsm
extends RefCounted

## Applies the UtilityAi decision to a player's brain each AI tick: records the
## intent, executes instant kicks (pass, shoot, clear, distribution), and
## resolves tackle attempts through DuelResolver.

const TACKLE_RANGE_M: float = 2.0
const COMMIT_COOLDOWN_TICKS: int = 3
const PASS_FLIGHT_TICKS: int = 90
const PASS_ARRIVAL_SPEED_MPS: float = 7.5
const MAX_LONG_PASS_SPEED_MPS: float = 26.0
const KICK_INTENTS: Array[String] = ["pass", "shoot", "clear"]
const GK_KICK_INTENTS: Array[String] = ["distribute_short", "distribute_clear"]
const PASS_LEAD_REFERENCE_SPEED_MPS: float = 24.0
const PASS_LEAD_MIN_SEC: float = 0.3
const PASS_LEAD_MAX_SEC: float = 0.8
const SHOOT_MAX_ERROR_RAD: float = 0.9
const SHOOT_DISTANCE_NORM_M: float = 45.0
const SHOOT_PRESSURE_RANGE_M: float = 4.0
const SHOOT_PRESSURE_ERROR_SCALE: float = 0.5

var _duel_resolver: DuelResolver = DuelResolver.new()
var _brains: Dictionary = {}
var _stats_tracker: MatchStatsTracker = null


func set_brains(brains: Dictionary) -> void:
	_brains = brains


func set_stats_tracker(stats_tracker: MatchStatsTracker) -> void:
	_stats_tracker = stats_tracker


func apply_decision(
	player: PlayerMatchData,
	brain: PlayerBrainState,
	decision: Dictionary,
	state: MatchStateData,
	config: MatchConfigData,
	rng: MatchRng
) -> void:
	if player == null or brain == null or decision.is_empty() or state == null:
		return
	var intent: String = str(decision.get("intent", "hold_shape"))
	if intent != brain.current_intent:
		brain.action_cooldown_ticks = COMMIT_COOLDOWN_TICKS
	brain.current_intent = intent
	brain.pass_target_id = str(decision.get("target_player_id", ""))
	var target_variant: Variant = decision.get("target_pos", player.position)
	brain.target_position = (target_variant if target_variant is Vector2 else player.position)
	brain.fsm_state = _fsm_state_for(intent)

	if _is_ball_owner(player, state) and state.ball.kick_cooldown_ticks <= 0:
		if player.role_group == "GK" and GK_KICK_INTENTS.has(intent):
			_execute_kick(player, brain, state, config, rng, intent)
		elif player.role_group != "GK" and KICK_INTENTS.has(intent):
			_execute_kick(player, brain, state, config, rng, intent)

	if intent == "press":
		_try_tackle(player, brain, state, config, rng)


func _fsm_state_for(intent: String) -> String:
	match intent:
		"pass", "shoot", "clear", "distribute_short", "distribute_clear":
			return intent
		"gk_guard":
			return "gk_guard"
		_:
			return (
				intent
				if (
					intent
					in ["press", "mark", "support", "hold_shape", "dribble", "tackle", "stagger"]
				)
				else "hold_shape"
			)


func _is_ball_owner(player: PlayerMatchData, state: MatchStateData) -> bool:
	return (
		state.ball != null
		and state.ball.owner_player_id == player.player_id
		and not state.ball.owner_player_id.is_empty()
	)


func _execute_kick(
	player: PlayerMatchData,
	brain: PlayerBrainState,
	state: MatchStateData,
	config: MatchConfigData,
	rng: MatchRng,
	kind: String
) -> void:
	if state.ball == null or config.tuning == null:
		return
	var roster_player: PlayerData = _find_roster_player(player.player_id, config)
	var aim_pos: Vector2 = _kick_aim(player, brain, state, config, kind)
	var base_dir: Vector2 = aim_pos - player.position
	if base_dir.length_squared() <= 0.001:
		base_dir = player.facing_dir
	if base_dir.length_squared() <= 0.001:
		base_dir = Vector2(0.0, 1.0)
	var target_dist_m: float = base_dir.length()
	var pressure_score: float = _pressure_score(player, state)
	var error_rad: float = _kick_error(player, roster_player, kind, target_dist_m, pressure_score)
	var kick_dir: Vector2 = base_dir.normalized().rotated(rng.ai.randf_range(-error_rad, error_rad))
	var kick_speed: float = _kick_speed(kind, base_dir.length(), config)

	state.ball.owner_player_id = ""
	state.ball.last_touch_player_id = player.player_id
	state.ball.last_touch_team_id = player.team_id
	state.ball.position = player.position
	state.ball.velocity = kick_dir * kick_speed
	state.ball.kick_cooldown_ticks = config.tuning.kick_cooldown_ticks
	state.ext["kick_seq"] = int(state.ext.get("kick_seq", 0)) + 1
	player.facing_dir = kick_dir
	player.state = "kick"
	brain.target_position = player.position

	var stats: TeamMatchStatsData = _team_stats(player.team_id, state, config)
	if kind == "shoot":
		stats.shots += 1
		var on_target: bool = _shot_on_target(kick_dir, player.position, config)
		if on_target:
			stats.shots_on_target += 1
		if _stats_tracker != null:
			_stats_tracker.record_shot(player.player_id, on_target)
	else:
		if kind == "pass" or kind == "distribute_short":
			stats.passes += 1
			if kind == "pass":
				if target_dist_m > UtilityAi.LONG_PASS_THRESHOLD_M:
					stats.passes_long += 1
				else:
					stats.passes_short += 1
			if _stats_tracker != null:
				_stats_tracker.record_pass_attempt(player.player_id)
			state.ext["pending_pass"] = {
				"team_id": player.team_id,
				"passer_id": player.player_id,
				"target_id": brain.pass_target_id,
				"expiry_tick": state.tick_index + PASS_FLIGHT_TICKS,
			}


func _kick_aim(
	player: PlayerMatchData,
	brain: PlayerBrainState,
	state: MatchStateData,
	config: MatchConfigData,
	kind: String
) -> Vector2:
	if kind == "shoot":
		return brain.target_position
	var memory_age: float = float(brain.memory_ages_sec.get(brain.pass_target_id, 0.0))
	if memory_age > 0.0:
		return brain.target_position
	var receiver: PlayerMatchData = _find_player(state.players, brain.pass_target_id)
	if receiver != null:
		var dist: float = player.position.distance_to(receiver.position)
		var lead_sec: float = clampf(
			dist / PASS_LEAD_REFERENCE_SPEED_MPS, PASS_LEAD_MIN_SEC, PASS_LEAD_MAX_SEC
		)
		var lead_pos: Vector2 = receiver.position + receiver.velocity * lead_sec
		return Vector2(
			clampf(lead_pos.x, 1.5, config.tuning.pitch_width_m - 1.5),
			clampf(lead_pos.y, 1.5, config.tuning.pitch_length_m - 1.5),
		)
	return brain.target_position


func _kick_error(
	player: PlayerMatchData,
	roster_player: PlayerData,
	kind: String,
	target_dist_m: float,
	pressure_score: float
) -> float:
	var max_error: float = 0.10
	var skill: float = 50.0
	if roster_player != null:
		match kind:
			"shoot":
				skill = float(roster_player.outfield_attrs.shooting)
				max_error = SHOOT_MAX_ERROR_RAD
			"distribute_short", "distribute_clear":
				skill = float(roster_player.gk_attrs.distribution)
				max_error = 0.14 if kind == "distribute_short" else 0.2
			_:
				skill = float(roster_player.outfield_attrs.passing)
				max_error = 0.16 if kind == "clear" else 0.13
	var stamina_factor: float = 1.25 - player.stamina / 200.0
	var composure: float = 50.0
	if roster_player != null:
		composure = float(roster_player.outfield_attrs.composure)
	var composure_factor: float = 1.1 - composure / 200.0 if kind == "shoot" else 1.0
	var error: float = max_error * (1.1 - skill / 100.0) * stamina_factor * composure_factor
	if kind == "shoot":
		error *= (
			(0.7 + target_dist_m / SHOOT_DISTANCE_NORM_M)
			* (1.0 + pressure_score * SHOOT_PRESSURE_ERROR_SCALE)
		)
	return error


func _pressure_score(player: PlayerMatchData, state: MatchStateData) -> float:
	var nearest_dist: float = 9999.0
	for other: PlayerMatchData in state.players:
		if other.player_id == player.player_id or other.team_id == player.team_id:
			continue
		nearest_dist = minf(nearest_dist, player.position.distance_to(other.position))
	if nearest_dist >= SHOOT_PRESSURE_RANGE_M:
		return 0.0
	return 1.0 - nearest_dist / SHOOT_PRESSURE_RANGE_M


func _kick_speed(kind: String, target_dist: float, config: MatchConfigData) -> float:
	match kind:
		"shoot":
			return config.tuning.kick_speed_shot_mps
		"clear", "distribute_clear":
			return config.tuning.kick_speed_shot_mps
		_:
			var needed: float = PASS_ARRIVAL_SPEED_MPS + config.tuning.ball_drag * target_dist
			return clampf(needed, config.tuning.kick_speed_pass_mps, MAX_LONG_PASS_SPEED_MPS)


func _shot_on_target(kick_dir: Vector2, from_pos: Vector2, config: MatchConfigData) -> bool:
	var goal_y: float = 0.0 if kick_dir.y < 0.0 else config.tuning.pitch_length_m
	if absf(kick_dir.y) < 0.05:
		return false
	var t: float = (goal_y - from_pos.y) / kick_dir.y
	if t <= 0.0:
		return false
	var crossing_x: float = from_pos.x + kick_dir.x * t
	var goal_left: float = (config.tuning.pitch_width_m - config.tuning.goal_width_m) * 0.5
	var goal_right: float = goal_left + config.tuning.goal_width_m
	return crossing_x >= goal_left - 0.5 and crossing_x <= goal_right + 0.5


func _try_tackle(
	player: PlayerMatchData,
	brain: PlayerBrainState,
	state: MatchStateData,
	config: MatchConfigData,
	rng: MatchRng
) -> void:
	if brain.tackle_cooldown_ticks > 0 or brain.stagger_ticks > 0:
		return
	if state.ball == null or state.ball.owner_player_id.is_empty():
		return
	var carrier: PlayerMatchData = _find_player(state.players, state.ball.owner_player_id)
	if carrier == null or carrier.team_id == player.team_id or carrier.role_group == "GK":
		return
	if player.position.distance_to(carrier.position) > TACKLE_RANGE_M:
		return
	var challenger_data: PlayerData = _find_roster_player(player.player_id, config)
	var carrier_data: PlayerData = _find_roster_player(carrier.player_id, config)
	brain.tackle_cooldown_ticks = config.tuning.tackle_cooldown_ticks
	if not _duel_resolver.resolve_tackle(
		player, carrier, challenger_data, carrier_data, config.tuning, rng
	):
		return
	state.ball.owner_player_id = player.player_id
	state.ball.position = (player.position + carrier.position) * 0.5
	state.ball.velocity = Vector2.ZERO
	state.ball.last_touch_player_id = player.player_id
	state.ball.last_touch_team_id = player.team_id
	brain.tackle_cooldown_ticks = config.tuning.tackle_cooldown_ticks
	brain.fsm_state = "tackle"
	player.state = "tackle"
	var stats: TeamMatchStatsData = _team_stats(player.team_id, state, config)
	stats.tackles += 1
	if _stats_tracker != null:
		_stats_tracker.record_tackle(player.player_id)
	var carrier_brain: PlayerBrainState = _brains.get(carrier.player_id)
	if carrier_brain != null:
		carrier_brain.stagger_ticks = config.tuning.stagger_cooldown_ticks
		carrier_brain.fsm_state = "hold_shape"
		carrier_brain.current_intent = ""
		carrier_brain.target_position = carrier.position
	_apply_stagger(carrier)


func _apply_stagger(carrier: PlayerMatchData) -> void:
	carrier.state = "stagger"
	carrier.velocity = Vector2.ZERO


func _team_stats(
	team_id: String, state: MatchStateData, config: MatchConfigData
) -> TeamMatchStatsData:
	if team_id == config.home_club_id:
		return state.home_stats
	return state.away_stats


func _find_player(players: Array[PlayerMatchData], player_id: String) -> PlayerMatchData:
	if player_id.is_empty():
		return null
	for player: PlayerMatchData in players:
		if player.player_id == player_id:
			return player
	return null


func _find_roster_player(player_id: String, config: MatchConfigData) -> PlayerData:
	for roster_player: PlayerData in config.home_club.players:
		if roster_player.id == player_id:
			return roster_player
	for roster_player: PlayerData in config.away_club.players:
		if roster_player.id == player_id:
			return roster_player
	return null

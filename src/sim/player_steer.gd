class_name PlayerSteer
extends RefCounted

## Moves outfield players toward their brain target each 30 Hz sim tick.
## Applies attribute driven pace, stamina drain while sprinting, recovery
## while holding shape, and freezes staggered players.

const HOLD_SHAPE_SPEED_FACTOR: float = 0.6
const MIN_SEPARATION_M: float = 2.0
const PRESS_SEPARATION_M: float = 1.15
const HARD_OVERLAP_M: float = 1.35
const PRESS_OVERLAP_M: float = 0.95
const SEPARATION_WEIGHT: float = 1.5
const ARRIVAL_DEADZONE_M: float = 0.35
const PITCH_EDGE_MARGIN_M: float = 0.75
const SPRINT_STATES: Array[String] = ["press", "dribble", "tackle"]
const RECOVERY_STATES: Array[String] = ["hold_shape"]
const KICK_DISPLAY_STATES: Array[String] = [
	"pass", "shoot", "clear", "distribute_short", "distribute_clear"
]
const SPEED_STAMINA_BASE: float = 0.7
const SPEED_STAMINA_PER_POINT: float = 0.003
const PACE_ATTR_BASE: float = 0.75
const PACE_ATTR_PER_POINT: float = 0.005
const SPRINT_DRAIN_BASE: float = 1.15
const SPRINT_DRAIN_MIN_FACTOR: float = 0.4
const SPRINT_DRAIN_ATTR_PER_POINT: float = 0.01
const RECOVERY_ATTR_BASE: float = 0.7
const RECOVERY_ATTR_PER_POINT: float = 0.003

var _attr_cache: Dictionary = {}


func register_player_attrs(source_player: PlayerData) -> void:
	if source_player != null and not source_player.id.is_empty():
		_attr_cache[source_player.id] = source_player.outfield_attrs


static func role_group_for_code(position_code: String) -> String:
	if position_code == "GK":
		return "GK"
	if position_code in ["CB", "FB", "DEF"]:
		return "DEF"
	if position_code in ["ST", "CF", "FWD"]:
		return "FWD"
	return "MID"


func create_players(config: MatchConfigData, half_number: int = 1) -> Array[PlayerMatchData]:
	var players: Array[PlayerMatchData] = []
	_attr_cache.clear()
	if config == null:
		push_error("PlayerSteer requires a match configuration")
		return players
	_append_team_players(
		players,
		config.home_club,
		config.home_setup,
		config.home_formation,
		config.home_club_id,
		config,
		half_number
	)
	_append_team_players(
		players,
		config.away_club,
		config.away_setup,
		config.away_formation,
		config.away_club_id,
		config,
		half_number
	)
	return players


func reset_positions(
	players: Array[PlayerMatchData], config: MatchConfigData, half_number: int
) -> void:
	for player: PlayerMatchData in players:
		var anchor: Vector2 = _player_anchor(player.player_id, config)
		var position: Vector2 = _map_anchor(anchor, player.team_id, config, half_number, true)
		player.position = position
		player.velocity = Vector2.ZERO
		player.facing_dir = Vector2(
			0.0, MatchSides.attack_direction(player.team_id, config, half_number)
		)
		player.state = "hold_shape"


func formation_anchor(player_id: String, config: MatchConfigData, half_number: int) -> Vector2:
	var team_id: String = config.away_club_id
	if _find_slot_in_setup(config.home_setup, player_id) != null:
		team_id = config.home_club_id
	return _map_anchor(_player_anchor(player_id, config), team_id, config, half_number, false)


func assign_kickoff_kicker(
	players: Array[PlayerMatchData], config: MatchConfigData, team_id: String, half_number: int = 1
) -> String:
	var kicker: PlayerMatchData = null
	for player: PlayerMatchData in players:
		if player.team_id != team_id:
			continue
		var slot: TacticalSlotData = _find_slot(config, player.player_id)
		if slot == null:
			continue
		if slot.position_code in ["ST", "CF"]:
			if kicker == null or _precedes(player, kicker, config):
				kicker = player
	if kicker == null:
		for player: PlayerMatchData in players:
			if player.team_id != team_id or player.role_group == "GK":
				continue
			if kicker == null or _precedes(player, kicker, config):
				kicker = player
	if kicker == null:
		push_error("PlayerSteer could not find a kickoff player for team %s" % team_id)
		return ""
	kicker.position = Vector2(config.tuning.pitch_width_m * 0.5, config.tuning.pitch_length_m * 0.5)
	kicker.velocity = Vector2.ZERO
	kicker.facing_dir = Vector2(0.0, MatchSides.attack_direction(team_id, config, half_number))
	kicker.state = "control"
	return kicker.player_id


func step_movement(
	players: Array[PlayerMatchData],
	brains: Dictionary,
	config: MatchConfigData,
	delta_seconds: float,
	exempt_player_id: String = ""
) -> void:
	if not is_finite(delta_seconds) or delta_seconds <= 0.0:
		return
	var start_positions: Dictionary = {}
	for player: PlayerMatchData in players:
		start_positions[player.player_id] = player.position
	for player: PlayerMatchData in players:
		if player.role_group == "GK":
			continue
		var brain: PlayerBrainState = brains.get(player.player_id)
		if brain == null:
			continue
		if brain.stagger_ticks > 0:
			brain.stagger_ticks -= 1
			player.velocity = Vector2.ZERO
			player.state = "stagger" if brain.stagger_ticks > 0 else brain.fsm_state
			continue
		var speed: float = _movement_speed(player, brain, config)
		var sep_vec: Vector2 = _separation_vector(player, brain, players, start_positions)
		_move_player(
			player, brain.target_position, sep_vec, speed, _display_state(brain), delta_seconds
		)
		if player.player_id != exempt_player_id:
			_clamp_player_to_pitch(player, config)
		_update_stamina(player, brain, config, delta_seconds)
	_resolve_overlaps(players, brains, config)


func _movement_speed(
	player: PlayerMatchData, brain: PlayerBrainState, config: MatchConfigData
) -> float:
	var speed_cap: float = config.tuning.player_base_speed_mps
	if brain.fsm_state in SPRINT_STATES:
		speed_cap = config.tuning.player_chase_speed_mps
	elif brain.fsm_state in RECOVERY_STATES:
		speed_cap = config.tuning.player_base_speed_mps * HOLD_SHAPE_SPEED_FACTOR
	var attrs: OutfieldAttrsData = _attr_cache.get(player.player_id, OutfieldAttrsData.new())
	var pace_factor: float = PACE_ATTR_BASE + float(attrs.pace) * PACE_ATTR_PER_POINT
	var stamina_factor: float = SPEED_STAMINA_BASE + player.stamina * SPEED_STAMINA_PER_POINT
	return speed_cap * pace_factor * stamina_factor


func _update_stamina(
	player: PlayerMatchData, brain: PlayerBrainState, config: MatchConfigData, delta_seconds: float
) -> void:
	var attrs: OutfieldAttrsData = _attr_cache.get(player.player_id, OutfieldAttrsData.new())
	if brain.fsm_state in SPRINT_STATES and player.velocity.length() > 1.0:
		var drain_factor: float = clampf(
			SPRINT_DRAIN_BASE - float(attrs.stamina) * SPRINT_DRAIN_ATTR_PER_POINT,
			SPRINT_DRAIN_MIN_FACTOR,
			1.0
		)
		player.stamina = clampf(
			player.stamina - config.tuning.stamina_drain_rate * drain_factor * delta_seconds,
			0.0,
			100.0
		)
	elif brain.fsm_state in RECOVERY_STATES:
		var recover_factor: float = (
			RECOVERY_ATTR_BASE + float(attrs.stamina) * RECOVERY_ATTR_PER_POINT
		)
		player.stamina = clampf(
			player.stamina + config.tuning.stamina_recovery_rate * recover_factor * delta_seconds,
			0.0,
			100.0
		)


func _display_state(brain: PlayerBrainState) -> String:
	return "kick" if brain.fsm_state in KICK_DISPLAY_STATES else brain.fsm_state


func _append_team_players(
	players: Array[PlayerMatchData],
	club: ClubData,
	setup: TacticalSetupData,
	formation: FormationData,
	team_id: String,
	config: MatchConfigData,
	half_number: int
) -> void:
	for slot_index: int in range(11):
		for tactical_slot: TacticalSlotData in setup.slots:
			if tactical_slot.slot_index != slot_index:
				continue
			var source_player: PlayerData = _find_roster_player(club, tactical_slot.player_id)
			if source_player == null:
				push_error(
					"Match lineup player %s is missing from club data" % tactical_slot.player_id
				)
				continue
			var match_player: PlayerMatchData = PlayerMatchData.new()
			match_player.player_id = source_player.id
			match_player.team_id = team_id
			match_player.shirt_number = source_player.shirt_number
			match_player.role_group = _role_group(tactical_slot.position_code)
			match_player.stamina = (
				float(source_player.outfield_attrs.stamina)
				if match_player.role_group != "GK"
				else 100.0
			)
			match_player.facing_dir = Vector2(
				0.0, MatchSides.attack_direction(team_id, config, half_number)
			)
			var anchor: Vector2 = _slot_anchor(tactical_slot, formation)
			match_player.position = _map_anchor(anchor, team_id, config, half_number, true)
			players.append(match_player)
			_attr_cache[source_player.id] = source_player.outfield_attrs


func _slot_anchor(slot: TacticalSlotData, formation: FormationData) -> Vector2:
	if slot.has_custom_anchor:
		return slot.custom_anchor
	for formation_slot: FormationSlotData in formation.slots:
		if formation_slot.slot_index == slot.slot_index:
			return formation_slot.anchor
	return Vector2(0.5, 0.5)


func _map_anchor(
	anchor: Vector2,
	team_id: String,
	config: MatchConfigData,
	half_number: int,
	clamp_to_own_half: bool
) -> Vector2:
	var width: float = config.tuning.pitch_width_m
	var length: float = config.tuning.pitch_length_m
	var x: float = anchor.y * width
	var attacks_up: bool = MatchSides.attack_direction(team_id, config, half_number) < 0.0
	var y: float = (1.0 - anchor.x) * length if attacks_up else anchor.x * length
	if clamp_to_own_half:
		if attacks_up:
			y = maxf(y, length * 0.5)
		else:
			y = minf(y, length * 0.5)
	return Vector2(x, y)


func _player_anchor(player_id: String, config: MatchConfigData) -> Vector2:
	var slot: TacticalSlotData = _find_slot(config, player_id)
	if slot == null:
		return Vector2(0.5, 0.5)
	var formation: FormationData = (
		config.home_formation
		if _find_slot_in_setup(config.home_setup, player_id) != null
		else config.away_formation
	)
	return _slot_anchor(slot, formation)


func _find_slot(config: MatchConfigData, player_id: String) -> TacticalSlotData:
	var home_slot: TacticalSlotData = _find_slot_in_setup(config.home_setup, player_id)
	if home_slot != null:
		return home_slot
	return _find_slot_in_setup(config.away_setup, player_id)


func _find_slot_in_setup(setup: TacticalSetupData, player_id: String) -> TacticalSlotData:
	if setup == null:
		return null
	for slot: TacticalSlotData in setup.slots:
		if slot.player_id == player_id:
			return slot
	return null


func _find_roster_player(club: ClubData, player_id: String) -> PlayerData:
	for player: PlayerData in club.players:
		if player.id == player_id:
			return player
	return null


func _precedes(first: PlayerMatchData, second: PlayerMatchData, config: MatchConfigData) -> bool:
	var first_slot: TacticalSlotData = _find_slot(config, first.player_id)
	var second_slot: TacticalSlotData = _find_slot(config, second.player_id)
	var first_index: int = first_slot.slot_index if first_slot != null else 2147483647
	var second_index: int = second_slot.slot_index if second_slot != null else 2147483647
	return (
		first_index < second_index
		or (first_index == second_index and first.player_id < second.player_id)
	)


func _role_group(position_code: String) -> String:
	if position_code == "GK":
		return "GK"
	if position_code in ["CB", "FB", "DEF"]:
		return "DEF"
	if position_code in ["ST", "CF", "FWD"]:
		return "FWD"
	return "MID"


func _separation_vector(
	player: PlayerMatchData,
	brain: PlayerBrainState,
	players: Array[PlayerMatchData],
	start_positions: Dictionary
) -> Vector2:
	var push: Vector2 = Vector2.ZERO
	var my_pos: Vector2 = start_positions.get(player.player_id, player.position)
	for other: PlayerMatchData in players:
		if other.player_id == player.player_id:
			continue
		var other_pos: Vector2 = start_positions.get(other.player_id, other.position)
		var threshold: float = MIN_SEPARATION_M
		if brain.fsm_state == "press" and other.team_id != player.team_id:
			threshold = PRESS_SEPARATION_M
		var away: Vector2 = my_pos - other_pos
		var dist_sq: float = away.length_squared()
		if dist_sq >= threshold * threshold:
			continue
		var dist: float = sqrt(dist_sq)
		var dir: Vector2 = (
			away / dist
			if dist > 0.001
			else Vector2(1.0 if player.player_id < other.player_id else -1.0, 0.0)
		)
		push += dir * ((threshold - dist) / threshold)
	return push


func _resolve_overlaps(
	players: Array[PlayerMatchData], brains: Dictionary, config: MatchConfigData
) -> void:
	var count: int = players.size()
	for i: int in range(count):
		var pa: PlayerMatchData = players[i]
		for j: int in range(i + 1, count):
			var pb: PlayerMatchData = players[j]
			if pa.role_group == "GK" and pb.role_group == "GK":
				continue
			var ba: PlayerBrainState = brains.get(pa.player_id)
			var bb: PlayerBrainState = brains.get(pb.player_id)
			var pressing_pair: bool = (
				pa.team_id != pb.team_id
				and (
					(ba != null and ba.fsm_state == "press")
					or (bb != null and bb.fsm_state == "press")
				)
			)
			var min_dist: float = PRESS_OVERLAP_M if pressing_pair else HARD_OVERLAP_M
			var delta: Vector2 = pb.position - pa.position
			var dist_sq: float = delta.length_squared()
			if dist_sq >= min_dist * min_dist:
				continue
			var dist: float = sqrt(dist_sq)
			var normal: Vector2 = (
				delta / dist
				if dist > 0.001
				else Vector2(1.0 if pa.player_id < pb.player_id else -1.0, 0.0)
			)
			var overlap: float = min_dist - dist
			var a_movable: bool = pa.role_group != "GK" and (ba == null or ba.stagger_ticks <= 0)
			var b_movable: bool = pb.role_group != "GK" and (bb == null or bb.stagger_ticks <= 0)
			if a_movable and b_movable:
				pa.position -= normal * (overlap * 0.5)
				pb.position += normal * (overlap * 0.5)
			elif a_movable:
				pa.position -= normal * overlap
			elif b_movable:
				pb.position += normal * overlap
			if a_movable:
				_clamp_player_to_pitch(pa, config)
			if b_movable:
				_clamp_player_to_pitch(pb, config)


func _clamp_player_to_pitch(player: PlayerMatchData, config: MatchConfigData) -> void:
	if config == null or config.tuning == null:
		return
	var max_x: float = config.tuning.pitch_width_m - PITCH_EDGE_MARGIN_M
	var max_y: float = config.tuning.pitch_length_m - PITCH_EDGE_MARGIN_M
	player.position = Vector2(
		clampf(player.position.x, PITCH_EDGE_MARGIN_M, max_x),
		clampf(player.position.y, PITCH_EDGE_MARGIN_M, max_y),
	)


func _move_player(
	player: PlayerMatchData,
	target: Vector2,
	sep_vec: Vector2,
	speed: float,
	state: String,
	delta_seconds: float
) -> void:
	var displacement: Vector2 = target - player.position
	var dist: float = displacement.length()
	var max_distance: float = speed * delta_seconds
	var has_sep: bool = sep_vec.length_squared() > 0.001
	if dist <= ARRIVAL_DEADZONE_M and not has_sep:
		player.velocity = Vector2.ZERO
	elif dist <= max_distance and not has_sep:
		player.velocity = displacement / delta_seconds
		player.position = target
	elif max_distance > 0.0:
		var seek_dir: Vector2 = displacement / dist if dist > ARRIVAL_DEADZONE_M else Vector2.ZERO
		var combined: Vector2 = seek_dir + sep_vec * SEPARATION_WEIGHT
		if combined.length_squared() > 0.001:
			var move_scale: float = (
				clampf(dist / (ARRIVAL_DEADZONE_M * 2.0), 0.35, 1.0)
				if not has_sep and dist < ARRIVAL_DEADZONE_M * 2.0
				else 1.0
			)
			player.velocity = combined.normalized() * speed * move_scale
			player.position += player.velocity * delta_seconds
		else:
			player.velocity = Vector2.ZERO
	else:
		player.velocity = Vector2.ZERO
	if player.velocity.length_squared() > 0.01:
		player.facing_dir = player.velocity.normalized()
	player.state = state

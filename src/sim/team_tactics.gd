class_name TeamTactics
extends RefCounted

## Builds one transient TeamTacticsContext per team per 10 Hz AI tick.
## Computes team phase, dynamic formation anchors shifted by the tactical
## sliders and slot instructions, pressing triggers with cover assignments,
## and wide overlap plus third man run targets. Deterministic: iterates
## state.players in slot order and never uses randomness.

const BALL_ZONE_SHIFT_FRAC: float = 0.12
const MENTALITY_LINE_WEIGHT: float = 0.5
const SLOT_FORWARD_SHIFT_M: float = 5.0
const SLOT_BACK_SHIFT_M: float = 3.0
const DUTY_ATTACK_SHIFT_M: float = 6.0
const DUTY_DEFEND_SHIFT_M: float = 5.0
const ROAM_BLEND: float = 0.35
const PRESS_MORE_BONUS_M: float = 8.0
const STAMINA_PRESS_MIN: float = 25.0
const TOUCHLINE_PRESS_M: float = 10.0
const BACKWARD_BALL_SPEED_MPS: float = 0.5
const COVER_LEAD_M: float = 5.0
const COVER_LATERAL_M: float = 4.0
const OVERLAP_WIDTH_FRAC: float = 0.5
const THIRD_MAN_LEAD_SCALE: float = 0.75
const THIRD_MAN_CENTER_PULL: float = 0.2
const WIDE_SLOT_CODES: Array[String] = ["FB", "W"]
const THIRD_MAN_SLOT_CODES: Array[String] = ["CM", "AM"]
const PITCH_MARGIN_M: float = 2.0


func build_context(
	team_id: String, state: MatchStateData, config: MatchConfigData, brains: Dictionary
) -> TeamTacticsContext:
	var context: TeamTacticsContext = TeamTacticsContext.new()
	context.team_id = team_id
	if state == null or config == null or config.tuning == null or state.ball == null:
		return context

	var setup: TacticalSetupData = _setup_for(config, team_id)
	var attack_y: float = MatchSides.attack_direction(team_id, config, _half_number(state))
	var width: float = config.tuning.pitch_width_m
	var length: float = config.tuning.pitch_length_m
	var own_goal_y: float = length if attack_y < 0.0 else 0.0

	if state.phase != "first_half" and state.phase != "second_half":
		context.phase = "reset"
		_fill_base_anchors(context, state, brains)
		return context

	var owner_team_id: String = _owner_team_id(state)
	var last_touch: String = state.ball.last_touch_team_id
	var phase: String = "transition"
	if owner_team_id == team_id or (owner_team_id.is_empty() and last_touch == team_id):
		phase = "attack"
	elif not owner_team_id.is_empty():
		phase = "defend"
	context.phase = phase
	context.ball_zone_progress = clampf(
		(state.ball.position.y - own_goal_y) * attack_y / length, 0.0, 1.0
	)

	var slots_by_player: Dictionary = {}
	if setup != null:
		for slot: TacticalSlotData in setup.slots:
			slots_by_player[slot.player_id] = slot

	var mean_base_y: float = 0.0
	var anchor_count: int = 0
	var prelim: Dictionary = {}
	for player: PlayerMatchData in state.players:
		if player.team_id != team_id:
			continue
		var brain: PlayerBrainState = brains.get(player.player_id)
		if brain == null:
			continue
		if player.role_group == "GK":
			context.dynamic_anchors[player.player_id] = brain.anchor_position
			continue
		var slot: TacticalSlotData = slots_by_player.get(player.player_id)
		var pos: Vector2 = _shifted_anchor(
			slot, brain.anchor_position, state, config, setup, attack_y, context.ball_zone_progress
		)
		prelim[player.player_id] = pos
		mean_base_y += pos.y
		anchor_count += 1
	if anchor_count > 0:
		mean_base_y /= float(anchor_count)
	var compact_pull: float = 0.0
	if setup != null:
		compact_pull = (
			float(setup.compactness - 3) * config.tuning.tactical_compactness_step_scale
		)
	for player_id: Variant in prelim:
		var pos: Vector2 = prelim[player_id]
		var edge: float = clampf(absf(pos.x - width * 0.5) / (width * 0.5), 0.0, 1.0)
		pos.x = lerpf(pos.x, width * 0.5, compact_pull * edge)
		pos.y = lerpf(pos.y, mean_base_y, compact_pull * 0.5)
		context.dynamic_anchors[player_id] = _clamp_pitch(pos, width, length)

	_assign_defensive_line(context, state, config, team_id, attack_y, own_goal_y, setup)
	_assign_pressing(context, state, config, team_id, brains, slots_by_player)
	_assign_attacking_runs(context, state, config, team_id, slots_by_player)
	return context


func _fill_base_anchors(
	context: TeamTacticsContext, state: MatchStateData, brains: Dictionary
) -> void:
	for player: PlayerMatchData in state.players:
		if player.team_id != context.team_id:
			continue
		var brain: PlayerBrainState = brains.get(player.player_id)
		if brain != null:
			context.dynamic_anchors[player.player_id] = brain.anchor_position


func _shifted_anchor(
	slot: TacticalSlotData,
	base: Vector2,
	state: MatchStateData,
	config: MatchConfigData,
	setup: TacticalSetupData,
	attack_y: float,
	ball_progress: float
) -> Vector2:
	var tuning: MatchTuningData = config.tuning
	var width: float = tuning.pitch_width_m
	var length: float = tuning.pitch_length_m
	var line_shift: float = 0.0
	var width_push: float = 0.0
	if setup != null:
		line_shift = (
			(float(setup.defensive_line - 3) + float(setup.mentality - 3) * MENTALITY_LINE_WEIGHT)
			* tuning.tactical_line_step_m
		)
		var edge: float = clampf(absf(base.x - width * 0.5) / (width * 0.5), 0.0, 1.0)
		width_push = (
			float(setup.attacking_width - 3)
			* tuning.tactical_width_step_scale
			* width
			* edge
			* OVERLAP_WIDTH_FRAC
		)
	var ball_shift: float = (ball_progress - 0.5) * length * BALL_ZONE_SHIFT_FRAC
	var pos: Vector2 = base + Vector2(0.0, attack_y * (line_shift + ball_shift))
	if absf(width_push) > 0.001:
		pos.x += signf(pos.x - width * 0.5) * width_push
	if slot != null:
		match slot.duty:
			"attack":
				pos.y += attack_y * DUTY_ATTACK_SHIFT_M
			"defend":
				pos.y -= attack_y * DUTY_DEFEND_SHIFT_M
		var forward_allowed: bool = slot.get_forward and not slot.stay_back
		if forward_allowed:
			pos.y += attack_y * SLOT_FORWARD_SHIFT_M
		if slot.stay_back:
			pos.y -= attack_y * SLOT_BACK_SHIFT_M
		if slot.roam and not slot.stay_back and state.ball != null:
			var roam_x: float = clampf(
				state.ball.position.x, PITCH_MARGIN_M, width - PITCH_MARGIN_M
			)
			pos.x = lerpf(pos.x, roam_x, ROAM_BLEND)
	return _clamp_pitch(pos, width, length)


func _assign_defensive_line(
	context: TeamTacticsContext,
	state: MatchStateData,
	config: MatchConfigData,
	team_id: String,
	attack_y: float,
	own_goal_y: float,
	setup: TacticalSetupData
) -> void:
	var line_sum: float = 0.0
	var line_count: int = 0
	for player: PlayerMatchData in state.players:
		if player.team_id != team_id or player.role_group != "DEF":
			continue
		if not context.dynamic_anchors.has(player.player_id):
			continue
		var anchor_var: Variant = context.dynamic_anchors.get(player.player_id)
		if not (anchor_var is Vector2):
			continue
		var anchor: Vector2 = anchor_var
		line_sum += anchor.y
		line_count += 1
	if line_count > 0:
		context.defensive_line_y = line_sum / float(line_count)
		return
	var fallback_height: float = 10.0
	if setup != null:
		fallback_height += float(setup.defensive_line - 3) * config.tuning.tactical_line_step_m
	context.defensive_line_y = own_goal_y + attack_y * fallback_height


func _assign_pressing(
	context: TeamTacticsContext,
	state: MatchStateData,
	config: MatchConfigData,
	team_id: String,
	brains: Dictionary,
	slots_by_player: Dictionary
) -> void:
	if context.phase != "defend" and context.phase != "transition":
		return
	var candidates: Array[PlayerMatchData] = _press_eligible(state, team_id, brains)
	if candidates.is_empty():
		return
	var presser: PlayerMatchData = _pick_presser(candidates, state, slots_by_player)
	# Always designate one primary presser; pressing_intensity weights utility in UtilityAi.
	context.primary_presser_id = presser.player_id

	var setup: TacticalSetupData = _setup_for(config, team_id)

	if setup == null or setup.pressing_intensity < 3:
		return
	var width: float = config.tuning.pitch_width_m
	var near_line: bool = (
		absf(state.ball.position.y - context.defensive_line_y)
		<= config.tuning.press_trigger_radius_m
	)
	if not near_line:
		return
	var carrier: PlayerMatchData = _find_player(state.players, state.ball.owner_player_id)
	var opponent_id: String = (
		config.away_club_id if team_id == config.home_club_id else config.home_club_id
	)
	var touchline_trap: bool = (
		carrier != null
		and minf(state.ball.position.x, width - state.ball.position.x) <= TOUCHLINE_PRESS_M
	)
	var loose_opponent_touch: bool = (
		state.ball.owner_player_id.is_empty() and state.ball.last_touch_team_id == opponent_id
	)
	var backward_ball: bool = (
		state.ball.velocity.length() > BACKWARD_BALL_SPEED_MPS
		and (
			(
				state.ball.velocity.y
				* MatchSides.attack_direction(team_id, config, _half_number(state))
			)
			< -BACKWARD_BALL_SPEED_MPS
		)
	)
	if not touchline_trap and not loose_opponent_touch and not backward_ball:
		return
	context.pressing_trigger_active = true
	_assign_cover(context, state, config, candidates, presser)


func _press_eligible(
	state: MatchStateData, team_id: String, brains: Dictionary
) -> Array[PlayerMatchData]:
	var fresh: Array[PlayerMatchData] = []
	var exhausted: Array[PlayerMatchData] = []
	for player: PlayerMatchData in state.players:
		if player.team_id != team_id or player.role_group == "GK":
			continue
		var brain: PlayerBrainState = brains.get(player.player_id)
		if brain != null and brain.stagger_ticks > 0:
			continue
		if player.stamina >= STAMINA_PRESS_MIN:
			fresh.append(player)
		else:
			exhausted.append(player)
	return fresh if not fresh.is_empty() else exhausted


func _pick_presser(
	candidates: Array[PlayerMatchData], state: MatchStateData, slots_by_player: Dictionary
) -> PlayerMatchData:
	var chosen: PlayerMatchData = null
	var chosen_cost: float = INF
	for player: PlayerMatchData in candidates:
		var slot: TacticalSlotData = slots_by_player.get(player.player_id)
		var bonus: float = PRESS_MORE_BONUS_M if slot != null and slot.press_more else 0.0
		var cost: float = player.position.distance_to(state.ball.position) - bonus
		if (
			chosen == null
			or cost < chosen_cost
			or (cost == chosen_cost and player.player_id < chosen.player_id)
		):
			chosen = player
			chosen_cost = cost
	return chosen


func _assign_cover(
	context: TeamTacticsContext,
	state: MatchStateData,
	config: MatchConfigData,
	candidates: Array[PlayerMatchData],
	presser: PlayerMatchData
) -> void:
	var width: float = config.tuning.pitch_width_m
	var length: float = config.tuning.pitch_length_m
	var own_goal_y: float = (
		length
		if MatchSides.attack_direction(context.team_id, config, _half_number(state)) < 0.0
		else 0.0
	)
	var goal_center: Vector2 = Vector2(width * 0.5, own_goal_y)
	var lane: Vector2 = goal_center - state.ball.position
	if lane.length_squared() <= 0.01:
		lane = Vector2(0.0, 1.0)
	var lane_dir: Vector2 = lane.normalized()
	var side_dir: Vector2 = Vector2(-lane_dir.y, lane_dir.x)
	var ranked: Array[PlayerMatchData] = []
	for player: PlayerMatchData in candidates:
		if player.player_id == presser.player_id:
			continue
		ranked.append(player)
	ranked.sort_custom(
		func(a: PlayerMatchData, b: PlayerMatchData) -> bool:
			var dist_a: float = a.position.distance_squared_to(state.ball.position)
			var dist_b: float = b.position.distance_squared_to(state.ball.position)
			return dist_a < dist_b or (dist_a == dist_b and a.player_id < b.player_id)
	)
	var cap: int = mini(config.tuning.press_support_cap, ranked.size())
	for i: int in range(cap):
		var coverer: PlayerMatchData = ranked[i]
		var lateral: float = COVER_LATERAL_M * (1.0 if i % 2 == 0 else -1.0)
		var target: Vector2 = (
			state.ball.position
			+ lane_dir * COVER_LEAD_M
			+ side_dir * lateral * (float(i / 2) + 1.0)
		)
		context.cover_targets[coverer.player_id] = _clamp_pitch(target, width, length)


func _assign_attacking_runs(
	context: TeamTacticsContext,
	state: MatchStateData,
	config: MatchConfigData,
	team_id: String,
	slots_by_player: Dictionary
) -> void:
	if context.phase != "attack":
		return
	var carrier: PlayerMatchData = _find_player(state.players, state.ball.owner_player_id)
	if carrier == null or carrier.team_id != team_id or carrier.role_group == "GK":
		return
	var setup: TacticalSetupData = _setup_for(config, team_id)
	if setup == null:
		return
	var attack_y: float = MatchSides.attack_direction(team_id, config, _half_number(state))
	var own_goal_y: float = config.tuning.pitch_length_m if attack_y < 0.0 else 0.0
	var carrier_progress: float = (
		(carrier.position.y - own_goal_y) * attack_y / config.tuning.pitch_length_m
	)
	if carrier_progress <= 0.5:
		return
	if setup.attacking_width >= 3:
		_assign_overlap(context, state, config, carrier, slots_by_player, attack_y)
	_assign_third_man(context, state, config, carrier, slots_by_player, attack_y)


func _assign_overlap(
	context: TeamTacticsContext,
	state: MatchStateData,
	config: MatchConfigData,
	carrier: PlayerMatchData,
	slots_by_player: Dictionary,
	attack_y: float
) -> void:
	var center_x: float = config.tuning.pitch_width_m * 0.5
	var carrier_side: float = signf(carrier.position.x - center_x)
	var runner: PlayerMatchData = null
	for player: PlayerMatchData in state.players:
		if player.team_id != context.team_id or player.player_id == carrier.player_id:
			continue
		var slot: TacticalSlotData = slots_by_player.get(player.player_id)
		if slot == null or slot.position_code not in WIDE_SLOT_CODES:
			continue
		if not slot.get_forward or slot.stay_back:
			continue
		var anchor_var: Variant = context.dynamic_anchors.get(player.player_id, player.position)
		var anchor_pos: Vector2 = anchor_var if anchor_var is Vector2 else player.position
		var side: float = signf(anchor_pos.x - center_x)
		if side == 0.0 or side != carrier_side:
			continue
		if runner == null or player.player_id < runner.player_id:
			runner = player
	if runner == null:
		return
	context.overlap_runner_id = runner.player_id
	var runner_anchor_var: Variant = context.dynamic_anchors.get(runner.player_id, runner.position)
	var runner_anchor: Vector2 = (
		runner_anchor_var if runner_anchor_var is Vector2 else runner.position
	)
	var side_sign: float = signf(runner_anchor.x - center_x)
	if side_sign == 0.0:
		side_sign = carrier_side
	var lead: float = config.tuning.overlap_lead_m
	var target: Vector2 = (
		carrier.position + Vector2(side_sign * lead * OVERLAP_WIDTH_FRAC, attack_y * lead)
	)
	context.overlap_target = _clamp_pitch(
		target, config.tuning.pitch_width_m, config.tuning.pitch_length_m
	)


func _assign_third_man(
	context: TeamTacticsContext,
	state: MatchStateData,
	config: MatchConfigData,
	carrier: PlayerMatchData,
	slots_by_player: Dictionary,
	attack_y: float
) -> void:
	var runner: PlayerMatchData = null
	var runner_dist_sq: float = INF
	for player: PlayerMatchData in state.players:
		if player.team_id != context.team_id or player.player_id == carrier.player_id:
			continue
		if player.player_id == context.overlap_runner_id:
			continue
		var slot: TacticalSlotData = slots_by_player.get(player.player_id)
		if slot == null or slot.position_code not in THIRD_MAN_SLOT_CODES:
			continue
		if slot.stay_back or not (slot.get_forward or slot.roam):
			continue
		var dist_sq: float = player.position.distance_squared_to(carrier.position)
		if (
			dist_sq < runner_dist_sq
			or (dist_sq == runner_dist_sq and player.player_id < runner.player_id)
		):
			runner = player
			runner_dist_sq = dist_sq
	if runner == null:
		return
	context.third_man_runner_id = runner.player_id
	var center_x: float = config.tuning.pitch_width_m * 0.5
	var lead: float = config.tuning.overlap_lead_m * THIRD_MAN_LEAD_SCALE
	var target: Vector2 = (
		carrier.position
		+ Vector2((center_x - carrier.position.x) * THIRD_MAN_CENTER_PULL, attack_y * lead)
	)
	context.third_man_target = _clamp_pitch(
		target, config.tuning.pitch_width_m, config.tuning.pitch_length_m
	)


func _setup_for(config: MatchConfigData, team_id: String) -> TacticalSetupData:
	if team_id == config.home_club_id:
		return config.home_setup
	return config.away_setup


func _owner_team_id(state: MatchStateData) -> String:
	if state.ball.owner_player_id.is_empty():
		return ""
	for player: PlayerMatchData in state.players:
		if player.player_id == state.ball.owner_player_id:
			return player.team_id
	return ""


func _find_player(players: Array[PlayerMatchData], player_id: String) -> PlayerMatchData:
	if player_id.is_empty():
		return null
	for player: PlayerMatchData in players:
		if player.player_id == player_id:
			return player
	return null


func _half_number(state: MatchStateData) -> int:
	return state.half_number if state != null else 1


func _clamp_pitch(pos: Vector2, width: float, length: float) -> Vector2:
	return Vector2(
		clampf(pos.x, PITCH_MARGIN_M, width - PITCH_MARGIN_M),
		clampf(pos.y, PITCH_MARGIN_M, length - PITCH_MARGIN_M),
	)

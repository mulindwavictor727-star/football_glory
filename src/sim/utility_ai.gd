class_name UtilityAi
extends RefCounted

## Scores candidate intents for one player per 10 Hz AI tick and returns the
## best one as a Dictionary. Attributes and personality bias every score, a
## hysteresis bonus plus commit cooldown stop adjacent tick oscillation.

const HYSTERESIS_BONUS: float = 6.0
const COMMIT_MARGIN: float = 12.0
const SHOOT_RANGE_M: float = 26.0
const PRESS_INTENSITY_PENALTY: float = 4.0
const PASS_MIN_DIST_M: float = 6.0
const PASS_MAX_DIST_M: float = 42.0
const LANE_CLEAR_RADIUS_M: float = 2.2
const LONG_PASS_THRESHOLD_M: float = 22.0
const LONG_PASS_END_GUARD_M: float = 6.0
const SUPPORT_LEAD_M: float = 10.0
const SUPPORT_ANCHOR_BLEND: float = 0.75
const LOOSE_BALL_BLEND_FWD: float = 0.45
const LOOSE_BALL_BLEND_MID: float = 0.55
const LOOSE_BALL_BLEND_DEF: float = 0.7
const MARK_GOAL_SIDE_M: float = 2.5
const MARK_BOX_DIST_CAP_M: float = 24.0
const PITCH_MARGIN_M: float = 2.0
const GK_CLEAR_PRESSURE: float = 1.2
const GK_CLEAR_OPPONENT_M: float = 10.0
const PASS_LEAD_REFERENCE_SPEED_MPS: float = 24.0
const PASS_LEAD_MIN_SEC: float = 0.3
const PASS_LEAD_MAX_SEC: float = 0.8
const PASS_STYLE_LONG_WEIGHT: float = 6.0
const PASS_STYLE_SHORT_WEIGHT: float = 5.0
const SHOOT_MENTALITY_WEIGHT: float = 3.0
const MENTALITY_FORWARD_WEIGHT: float = 0.05
const OVERLAP_RUN_BONUS: float = 12.0
const THIRD_MAN_RUN_BONUS: float = 10.0
const STAMINA_PRESS_PENALTY: float = 30.0
const ANCHOR_MIN_ADHERENCE: float = 0.65


func choose_action(
	player: PlayerMatchData,
	roster_player: PlayerData,
	brain: PlayerBrainState,
	frame: PerceptionFrame,
	state: MatchStateData,
	config: MatchConfigData,
	is_primary_presser: bool,
	claimed_marks: Dictionary = {},
	team_context: TeamTacticsContext = null,
	debug_trace: AiDebugTraceData = null
) -> Dictionary:
	var fallback: Dictionary = {
		"intent": "hold_shape",
		"target_pos": brain.target_position if brain != null else Vector2.ZERO,
		"target_player_id": "",
		"score": 0.0,
	}
	if player == null or brain == null or frame == null or state == null or config == null:
		return fallback
	if player.role_group == "GK":
		return _choose_goalkeeper(player, roster_player, brain, frame, state, config, debug_trace)
	if brain.stagger_ticks > 0:
		return _result("hold_shape", brain.target_position, "", 0.0)

	var has_ball: bool = state.ball != null and state.ball.owner_player_id == player.player_id
	if has_ball:
		return _choose_on_ball(player, roster_player, brain, frame, state, config, debug_trace)
	return _choose_off_ball(
		player,
		roster_player,
		brain,
		frame,
		state,
		config,
		is_primary_presser,
		claimed_marks,
		team_context,
		debug_trace
	)


func _choose_on_ball(
	player: PlayerMatchData,
	roster_player: PlayerData,
	brain: PlayerBrainState,
	frame: PerceptionFrame,
	state: MatchStateData,
	config: MatchConfigData,
	debug_trace: AiDebugTraceData = null
) -> Dictionary:
	var attrs: OutfieldAttrsData = _outfield_attrs(roster_player)
	var personality: PersonalityData = _personality(roster_player)
	var setup: TacticalSetupData = _setup_for(config, player.team_id)
	var mentality: int = setup.mentality if setup != null else 3
	var passing_style: int = setup.passing_style if setup != null else 3
	var attack_y: float = MatchSides.attack_direction(player.team_id, config, _half_number(state))
	var goal_center: Vector2 = _attacking_goal_center(config, attack_y)
	var dist_goal: float = player.position.distance_to(goal_center)
	var candidates: Dictionary = {}

	if dist_goal <= SHOOT_RANGE_M:
		var goal_offset: float = absf(player.position.x - goal_center.x)
		var on_target_bonus: float = 12.0 if goal_offset <= config.tuning.goal_width_m else 0.0
		var close_range_bonus: float = 12.0 if dist_goal <= 18.0 else 0.0
		var shoot_score: float = (
			46.0
			+ attrs.shooting * 0.45
			+ attrs.composure * 0.15
			- dist_goal * 0.6
			+ on_target_bonus
			+ close_range_bonus
			+ frame.pressure_score * 1.5
			+ float(personality.aggressive + personality.determined) * 0.05
			- float(personality.cautious) * 0.08
			+ float(mentality - 3) * SHOOT_MENTALITY_WEIGHT
		)
		candidates["shoot"] = _candidate(shoot_score, goal_center, "")

	var best_pass: Dictionary = {}
	var best_pass_score: float = -INF
	var pass_candidates: Array[PlayerMatchData] = []
	var candidate_positions: Dictionary = {}
	var candidate_velocities: Dictionary = {}
	var seen_ids: Dictionary = {}
	for teammate: PlayerMatchData in frame.visible_teammates:
		if teammate.role_group == "GK":
			continue
		seen_ids[teammate.player_id] = true
		pass_candidates.append(teammate)
		candidate_positions[teammate.player_id] = teammate.position
		candidate_velocities[teammate.player_id] = teammate.velocity
	for other: PlayerMatchData in state.players:
		if other.team_id != player.team_id or other.player_id == player.player_id:
			continue
		if other.role_group == "GK" or seen_ids.has(other.player_id):
			continue
		if brain.memory_positions.has(other.player_id):
			seen_ids[other.player_id] = true
			pass_candidates.append(other)
			candidate_positions[other.player_id] = brain.memory_positions[other.player_id]
			candidate_velocities[other.player_id] = Vector2.ZERO

	for teammate: PlayerMatchData in pass_candidates:
		var in_cone: bool = _in_list(frame.visible_teammates, teammate.player_id)
		var receiver_pos: Vector2 = candidate_positions.get(teammate.player_id, teammate.position)
		var receiver_vel: Vector2 = candidate_velocities.get(teammate.player_id, Vector2.ZERO)
		var pass_eval: Dictionary = _evaluate_pass(
			player,
			teammate,
			{"pos": receiver_pos, "vel": receiver_vel, "in_cone": in_cone},
			attrs,
			personality,
			frame,
			state,
			config,
			mentality
		)
		var pass_dist: float = player.position.distance_to(receiver_pos)
		if pass_dist > LONG_PASS_THRESHOLD_M:
			pass_eval["score"] = (
				float(pass_eval["score"]) + float(3 - passing_style) * PASS_STYLE_LONG_WEIGHT
			)
		else:
			pass_eval["score"] = (
				float(pass_eval["score"]) + float(passing_style - 3) * PASS_STYLE_SHORT_WEIGHT
			)
		var score: float = float(pass_eval["score"])
		var pass_target_id: String = str(pass_eval["target_player_id"])
		if debug_trace != null:
			var lane_danger: int = _count_lane_opponents(
				player.position, receiver_pos, pass_dist, frame
			)
			(
				debug_trace
				. candidate_passes
				. append(
					{
						"target_player_id": pass_target_id,
						"target_pos": pass_eval["target_pos"],
						"score": score,
						"lane_danger": lane_danger,
						"in_cone": in_cone,
						"from_memory": not in_cone,
					}
				)
			)
		var best_pass_id: String = str(best_pass.get("target_player_id", "~"))
		if score > best_pass_score or (score == best_pass_score and pass_target_id < best_pass_id):
			best_pass_score = score
			best_pass = pass_eval
	if not best_pass.is_empty():
		candidates["pass"] = best_pass

	var space_bonus: float = clampf(frame.open_space_dir.dot(_attack_vector(attack_y)), 0.0, 1.0)
	var dribble_score: float = (
		17.0
		+ attrs.dribbling * 0.36
		+ attrs.ball_control * 0.28
		- frame.pressure_score * 4.5
		+ space_bonus * 9.0
		+ float(personality.creative) * 0.05
		+ float(personality.aggressive) * 0.03
		- float(personality.cautious) * 0.06
	)
	var dribble_target: Vector2 = _dribble_target(player, brain, frame.open_space_dir, config)
	candidates["dribble"] = _candidate(dribble_score, dribble_target, "")

	var deep_own_half: bool = (
		(player.position.y > config.tuning.pitch_length_m * 0.5) == (attack_y < 0.0)
	)
	if deep_own_half or frame.pressure_score > 1.5:
		var clear_target: Vector2 = _clamp_pitch(
			Vector2(player.position.x, player.position.y + attack_y * 45.0), config
		)
		var clear_score: float = (
			18.0
			+ attrs.strength * 0.2
			+ attrs.composure * 0.1
			- frame.pressure_score * 4.0
			+ float(personality.cautious + personality.determined) * 0.05
		)
		candidates["clear"] = _candidate(clear_score, clear_target, "")

	candidates["control"] = _candidate(
		8.0 + attrs.ball_control * 0.08 + attrs.composure * 0.05 - frame.pressure_score * 1.5,
		player.position,
		"",
	)
	if frame.pressure_score > 7.0:
		for key: String in ["dribble", "control"]:
			if candidates.has(key):
				var entry: Dictionary = candidates[key]
				entry["score"] = float(entry["score"]) - 25.0
	return _pick_best(candidates, brain, debug_trace)


func _evaluate_pass(
	carrier: PlayerMatchData,
	receiver: PlayerMatchData,
	receiver_state: Dictionary,
	attrs: OutfieldAttrsData,
	personality: PersonalityData,
	frame: PerceptionFrame,
	state: MatchStateData,
	config: MatchConfigData,
	mentality: int = 3
) -> Dictionary:
	var receiver_pos: Vector2 = receiver_state.get("pos", receiver.position)
	var receiver_vel: Vector2 = receiver_state.get("vel", Vector2.ZERO)
	var in_primary_cone: bool = bool(receiver_state.get("in_cone", false))
	var dist: float = carrier.position.distance_to(receiver_pos)
	var lane_danger: int = _count_lane_opponents(carrier.position, receiver_pos, dist, frame)
	var attack_y: float = MatchSides.attack_direction(carrier.team_id, config, _half_number(state))
	var forward_gain: float = maxf((receiver_pos.y - carrier.position.y) * attack_y, 0.0)
	var receiver_space_m: float = _receiver_open_space(receiver_pos, carrier.team_id, state)
	var space_bonus: float = clampf(receiver_space_m, 0.0, 14.0) * 0.85
	var long_bonus: float = 0.0
	if dist >= 22.0 and dist <= PASS_MAX_DIST_M and receiver_space_m >= 6.5:
		var skill_scale: float = float(attrs.passing + attrs.vision) / 200.0
		long_bonus = 5.5 + 3.5 * skill_scale + forward_gain * 0.12
	elif dist >= 10.0 and dist <= 22.0:
		long_bonus = 2.5

	var score: float = (
		22.0
		+ attrs.passing * 0.42
		+ attrs.vision * 0.18
		+ forward_gain * (0.35 + float(mentality - 3) * MENTALITY_FORWARD_WEIGHT)
		+ space_bonus
		+ long_bonus
		- float(lane_danger) * 11.0
		- dist * 0.12
		+ float(personality.team_oriented + personality.creative) * 0.08
		- float(personality.cautious) * 0.05
	)
	if not in_primary_cone:
		score -= 4.0
	if dist < PASS_MIN_DIST_M:
		score -= 24.0
	elif dist > PASS_MAX_DIST_M:
		score -= 20.0
	var lead_sec: float = clampf(
		dist / PASS_LEAD_REFERENCE_SPEED_MPS, PASS_LEAD_MIN_SEC, PASS_LEAD_MAX_SEC
	)
	var lead: Vector2 = receiver_pos + receiver_vel * lead_sec
	return _candidate(score, _clamp_pitch(lead, config), receiver.player_id)


func _receiver_open_space(
	receiver_pos: Vector2, own_team_id: String, state: MatchStateData
) -> float:
	var min_dist: float = 16.0
	for other: PlayerMatchData in state.players:
		if other.team_id == own_team_id or other.role_group == "GK":
			continue
		var d: float = receiver_pos.distance_to(other.position)
		if d < min_dist:
			min_dist = d
	return min_dist


func _in_list(players: Array[PlayerMatchData], player_id: String) -> bool:
	for p: PlayerMatchData in players:
		if p.player_id == player_id:
			return true
	return false


func _count_lane_opponents(
	from_pos: Vector2, to_pos: Vector2, pass_dist: float, frame: PerceptionFrame
) -> int:
	var danger: int = 0
	var is_long: bool = pass_dist > LONG_PASS_THRESHOLD_M
	for opponent: PlayerMatchData in frame.visible_opponents:
		if _point_segment_distance(opponent.position, from_pos, to_pos) < LANE_CLEAR_RADIUS_M:
			if not is_long:
				danger += 1
			elif (
				opponent.position.distance_to(from_pos) <= LONG_PASS_END_GUARD_M
				or opponent.position.distance_to(to_pos) <= LONG_PASS_END_GUARD_M
			):
				danger += 1
	return danger


func _point_segment_distance(point: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var length_sq: float = ab.length_squared()
	if length_sq <= 0.001:
		return point.distance_to(a)
	var t: float = clampf((point - a).dot(ab) / length_sq, 0.0, 1.0)
	return point.distance_to(a + ab * t)


func _choose_off_ball(
	player: PlayerMatchData,
	roster_player: PlayerData,
	brain: PlayerBrainState,
	frame: PerceptionFrame,
	state: MatchStateData,
	config: MatchConfigData,
	is_primary_presser: bool,
	claimed_marks: Dictionary = {},
	team_context: TeamTacticsContext = null,
	debug_trace: AiDebugTraceData = null
) -> Dictionary:
	var attrs: OutfieldAttrsData = _outfield_attrs(roster_player)
	var personality: PersonalityData = _personality(roster_player)
	var base_anchor: Vector2 = brain.anchor_position
	if team_context != null:
		var dyn_var: Variant = team_context.dynamic_anchors.get(
			player.player_id, brain.anchor_position
		)
		var dyn_anchor: Vector2 = dyn_var if dyn_var is Vector2 else brain.anchor_position
		var awareness: int = personality.tactical_awareness
		var adherence: float = lerpf(ANCHOR_MIN_ADHERENCE, 1.0, float(awareness) / 100.0)
		base_anchor = brain.anchor_position.lerp(dyn_anchor, adherence)
	var team_has_ball: bool = _team_has_ball(player.team_id, state)
	var ball_loose: bool = state.ball == null or state.ball.owner_player_id.is_empty()
	var last_touch_ours: bool = (
		ball_loose and state.ball != null and state.ball.last_touch_team_id == player.team_id
	)
	var defending: bool = not team_has_ball
	var own_goal: Vector2 = _own_goal_center(player.team_id, config, _half_number(state))
	var ball_dist_to_own_goal: float = absf(frame.known_ball_pos.y - own_goal.y)
	var box_threat: float = (
		clampf((52.5 - ball_dist_to_own_goal) / 36.0, 0.0, 1.0)
		if defending and not last_touch_ours
		else 0.0
	)
	var candidates: Dictionary = {}

	var may_press: bool = is_primary_presser or _is_cover_presser(player, team_context)
	if defending and may_press:
		var ball_dist: float = player.position.distance_to(frame.known_ball_pos)
		var press_setup: TacticalSetupData = _setup_for(config, player.team_id)
		var intensity_penalty: float = 0.0
		if press_setup != null:
			intensity_penalty = float(5 - press_setup.pressing_intensity) * PRESS_INTENSITY_PENALTY
		var press_score: float = (
			30.0
			- ball_dist * 0.8
			+ attrs.tackling * 0.3
			+ attrs.pace * 0.15
			+ float(personality.aggressive) * 0.08
			+ float(personality.determined) * 0.04
			- intensity_penalty
		)
		if ball_loose:
			press_score += 20.0
		if player.stamina < TeamTactics.STAMINA_PRESS_MIN:
			press_score -= STAMINA_PRESS_PENALTY
		var press_target: Vector2 = frame.known_ball_pos
		if not is_primary_presser:
			var cover_var: Variant = team_context.cover_targets.get(
				player.player_id, frame.known_ball_pos
			)
			press_target = cover_var if cover_var is Vector2 else frame.known_ball_pos
		else:
			var press_dir: Vector2 = own_goal - frame.known_ball_pos
			if not ball_loose and press_dir.length_squared() > 0.01:
				press_target = frame.known_ball_pos + press_dir.normalized() * 1.5
		candidates["press"] = _candidate(press_score, _clamp_pitch(press_target, config), "")

	var allow_mark: bool = (
		defending and not last_touch_ours and (not ball_loose or ball_dist_to_own_goal < 28.0)
	)
	if allow_mark:
		var mark_eval: Dictionary = _evaluate_mark(
			player, attrs, personality, frame, config, state, box_threat, claimed_marks
		)
		if not mark_eval.is_empty():
			candidates["mark"] = mark_eval

	if team_has_ball or last_touch_ours:
		var support_target: Vector2 = _support_target(
			player, brain, frame, config, state, base_anchor
		)
		var support_score: float = (
			18.0
			+ attrs.positioning * 0.2
			+ attrs.vision * 0.1
			+ float(personality.team_oriented) * 0.15
			+ float(personality.tactical_awareness) * 0.1
		)
		if team_context != null:
			if team_context.overlap_runner_id == player.player_id:
				support_target = team_context.overlap_target
				support_score += OVERLAP_RUN_BONUS
			elif team_context.third_man_runner_id == player.player_id:
				support_target = team_context.third_man_target
				support_score += THIRD_MAN_RUN_BONUS
		candidates["support"] = _candidate(support_score, support_target, "")

	var shape_target: Vector2 = (
		_defensive_anchor(player, brain, frame, config, state, own_goal, box_threat, base_anchor)
		if team_context == null and defending and not last_touch_ours
		else _clamp_pitch(base_anchor, config)
	)
	var shape_score: float = (
		12.0
		+ attrs.positioning * 0.2
		+ float(personality.tactical_awareness) * 0.1
		+ float(personality.cautious) * 0.04
		+ box_threat * 12.0
	)
	candidates["hold_shape"] = _candidate(shape_score, shape_target, "")
	return _pick_best(candidates, brain, debug_trace)


func _defensive_anchor(
	player: PlayerMatchData,
	brain: PlayerBrainState,
	frame: PerceptionFrame,
	config: MatchConfigData,
	state: MatchStateData,
	own_goal: Vector2,
	box_threat: float,
	base_anchor: Vector2 = Vector2.INF
) -> Vector2:
	if base_anchor == Vector2.INF:
		base_anchor = brain.anchor_position
	if box_threat <= 0.001:
		return _clamp_pitch(base_anchor, config)
	var attack_y: float = MatchSides.attack_direction(player.team_id, config, _half_number(state))
	var anchor_depth: float = absf(base_anchor.y - own_goal.y)
	var ball_depth: float = absf(frame.known_ball_pos.y - own_goal.y)
	var min_depth: float = 16.5
	var max_drop: float = 22.0
	var compact_x: float = 0.40
	if player.role_group == "DEF":
		min_depth = 7.5
		max_drop = 18.0
		compact_x = 0.50
	elif player.role_group == "FWD":
		min_depth = 34.0
		max_drop = 18.0
		compact_x = 0.25
	var dropped_depth: float = maxf(anchor_depth - max_drop * box_threat, min_depth)
	if player.role_group == "DEF" or player.role_group == "MID":
		var cover_depth: float = maxf(ball_depth - 2.0, min_depth)
		if cover_depth < dropped_depth:
			dropped_depth = lerpf(dropped_depth, cover_depth, box_threat)
	var target_y: float = own_goal.y + attack_y * dropped_depth
	var corridor_x: float = lerpf(config.tuning.pitch_width_m * 0.5, frame.known_ball_pos.x, 0.45)
	var target_x: float = lerpf(base_anchor.x, corridor_x, compact_x * box_threat)
	return _clamp_pitch(Vector2(target_x, target_y), config)


func _evaluate_mark(
	player: PlayerMatchData,
	attrs: OutfieldAttrsData,
	personality: PersonalityData,
	frame: PerceptionFrame,
	config: MatchConfigData,
	state: MatchStateData,
	box_threat: float = 0.0,
	claimed_marks: Dictionary = {}
) -> Dictionary:
	var victim: PlayerMatchData = null
	var victim_cost: float = INF
	var carrier_id: String = state.ball.owner_player_id if state.ball != null else ""
	var own_goal: Vector2 = _own_goal_center(player.team_id, config, _half_number(state))
	for opponent: PlayerMatchData in frame.visible_opponents:
		if opponent.role_group == "GK" or claimed_marks.has(opponent.player_id):
			continue
		var dist: float = player.position.distance_to(opponent.position)
		if box_threat > 0.3 and dist > MARK_BOX_DIST_CAP_M:
			continue
		var opp_goal_dist: float = opponent.position.distance_to(own_goal)
		var cost: float = dist + opp_goal_dist * 0.35 * box_threat
		if opponent.player_id == carrier_id:
			cost += 20.0
		if cost < victim_cost or (cost == victim_cost and opponent.player_id < victim.player_id):
			victim_cost = cost
			victim = opponent
	if victim == null:
		return {}
	var goal_side_dir: Vector2 = (own_goal - victim.position).normalized()
	var mark_pos: Vector2 = _clamp_pitch(victim.position + goal_side_dir * MARK_GOAL_SIDE_M, config)
	var dist_to_victim: float = player.position.distance_to(victim.position)
	var score: float = (
		20.0
		+ attrs.tackling * 0.2
		+ attrs.positioning * 0.2
		+ float(personality.tactical_awareness) * 0.25
		- dist_to_victim * 0.4
	)
	return _candidate(score, mark_pos, victim.player_id)


func _support_target(
	player: PlayerMatchData,
	brain: PlayerBrainState,
	frame: PerceptionFrame,
	config: MatchConfigData,
	state: MatchStateData,
	base_anchor: Vector2 = Vector2.INF
) -> Vector2:
	if base_anchor == Vector2.INF:
		base_anchor = brain.anchor_position
	var pending_variant: Variant = state.ext.get("pending_pass", null)
	if (
		pending_variant is Dictionary
		and str((pending_variant as Dictionary).get("target_id", "")) == player.player_id
		and str((pending_variant as Dictionary).get("team_id", "")) == player.team_id
	):
		return _clamp_pitch(frame.known_ball_pos, config)
	var attack_y: float = MatchSides.attack_direction(player.team_id, config, _half_number(state))
	var lane_support: Vector2 = _clamp_pitch(
		Vector2(base_anchor.x, base_anchor.y + attack_y * SUPPORT_LEAD_M),
		config,
	)
	var blend: float = SUPPORT_ANCHOR_BLEND
	if state.ball == null or state.ball.owner_player_id.is_empty():
		match player.role_group:
			"FWD":
				blend = LOOSE_BALL_BLEND_FWD
			"MID":
				blend = LOOSE_BALL_BLEND_MID
			"DEF":
				blend = LOOSE_BALL_BLEND_DEF
	return frame.known_ball_pos.lerp(lane_support, blend)


func _choose_goalkeeper(
	player: PlayerMatchData,
	roster_player: PlayerData,
	_brain: PlayerBrainState,
	frame: PerceptionFrame,
	state: MatchStateData,
	config: MatchConfigData,
	debug_trace: AiDebugTraceData = null
) -> Dictionary:
	var has_ball: bool = state.ball != null and state.ball.owner_player_id == player.player_id
	if not has_ball:
		if debug_trace != null:
			debug_trace.utility_scores["gk_guard"] = 0.0
			debug_trace.winning_score = 0.0
			debug_trace.hysteresis_bonus = 0.0
			debug_trace.commit_locked = false
		return _result("gk_guard", player.position, "", 0.0)
	var gk_attrs: GoalkeeperAttrsData = (
		roster_player.gk_attrs if roster_player != null else GoalkeeperAttrsData.new()
	)
	var pressured: bool = (
		frame.pressure_score > GK_CLEAR_PRESSURE
		or frame.nearest_opponent_dist_m < GK_CLEAR_OPPONENT_M
	)
	if pressured:
		var attack_y: float = MatchSides.attack_direction(
			player.team_id, config, _half_number(state)
		)
		var clear_target: Vector2 = _clamp_pitch(
			Vector2(player.position.x, player.position.y + attack_y * 45.0), config
		)
		var clear_score: float = 30.0 + gk_attrs.distribution * 0.3
		if debug_trace != null:
			debug_trace.utility_scores["distribute_clear"] = clear_score
			debug_trace.winning_score = clear_score
			debug_trace.hysteresis_bonus = 0.0
			debug_trace.commit_locked = false
		return _result(
			"distribute_clear",
			clear_target,
			"",
			clear_score,
		)
	var best_receiver: PlayerMatchData = null
	var best_score: float = -INF
	var best_lane_danger: int = 0
	for teammate: PlayerMatchData in frame.visible_teammates:
		if teammate.role_group == "GK":
			continue
		var dist: float = player.position.distance_to(teammate.position)
		if dist < 4.0 or dist > 40.0:
			continue
		var lane_danger: int = _count_lane_opponents(
			player.position, teammate.position, dist, frame
		)
		var score: float = (
			25.0 + gk_attrs.distribution * 0.4 - float(lane_danger) * 10.0 - dist * 0.1
		)
		if (
			score > best_score
			or (score == best_score and teammate.player_id < best_receiver.player_id)
		):
			best_score = score
			best_receiver = teammate
			best_lane_danger = lane_danger
	if best_receiver == null:
		var attack_y: float = MatchSides.attack_direction(
			player.team_id, config, _half_number(state)
		)
		if debug_trace != null:
			debug_trace.utility_scores["distribute_clear"] = 20.0
			debug_trace.winning_score = 20.0
			debug_trace.hysteresis_bonus = 0.0
			debug_trace.commit_locked = false
		return _result(
			"distribute_clear",
			_clamp_pitch(Vector2(player.position.x, player.position.y + attack_y * 45.0), config),
			"",
			20.0,
		)
	if debug_trace != null:
		debug_trace.utility_scores["distribute_short"] = best_score
		debug_trace.winning_score = best_score
		debug_trace.hysteresis_bonus = 0.0
		debug_trace.commit_locked = false
		(
			debug_trace
			. candidate_passes
			. append(
				{
					"target_player_id": best_receiver.player_id,
					"target_pos": best_receiver.position,
					"score": best_score,
					"lane_danger": best_lane_danger,
					"in_cone": true,
					"from_memory": false,
				}
			)
		)
	return _result(
		"distribute_short",
		best_receiver.position,
		best_receiver.player_id,
		best_score,
	)


func _pick_best(
	candidates: Dictionary, brain: PlayerBrainState, debug_trace: AiDebugTraceData = null
) -> Dictionary:
	var adjusted: Dictionary = {}
	var best_intent: String = ""
	var best_score: float = -INF
	for intent: Variant in candidates:
		var name: String = str(intent)
		var entry: Dictionary = candidates[name]
		var raw_score: float = float(entry["score"])
		var score: float = raw_score
		if debug_trace != null:
			debug_trace.utility_scores[name] = raw_score
		if name == brain.current_intent:
			score += HYSTERESIS_BONUS
		adjusted[name] = score
		if score > best_score or (score == best_score and name < best_intent):
			best_score = score
			best_intent = name
	var commit_locked: bool = false
	if brain.action_cooldown_ticks > 0 and adjusted.has(brain.current_intent):
		var current_score: float = float(adjusted[brain.current_intent])
		if best_intent != brain.current_intent and best_score < current_score + COMMIT_MARGIN:
			best_intent = brain.current_intent
			best_score = current_score
			commit_locked = true
	if debug_trace != null:
		debug_trace.hysteresis_bonus = (
			HYSTERESIS_BONUS if candidates.has(brain.current_intent) else 0.0
		)
		debug_trace.commit_locked = commit_locked
		debug_trace.winning_score = best_score
	var chosen: Dictionary = candidates[best_intent]
	return _result(
		best_intent,
		chosen["target_pos"],
		chosen["target_player_id"],
		best_score,
	)


func _dribble_target(
	player: PlayerMatchData, brain: PlayerBrainState, open_dir: Vector2, config: MatchConfigData
) -> Vector2:
	var dir: Vector2 = open_dir
	if brain != null and brain.current_intent == "dribble":
		var prev_offset: Vector2 = brain.target_position - player.position
		if prev_offset.length_squared() > 2.25:
			var blended: Vector2 = prev_offset.normalized() * 0.55 + open_dir * 0.45
			if blended.length_squared() > 0.01:
				dir = blended.normalized()
	var base: Vector2 = _clamp_pitch(player.position + dir * 10.0, config)
	if base.distance_to(player.position) > 1.0:
		return base
	for angle: float in [PI * 0.5, -PI * 0.5, PI]:
		var candidate: Vector2 = _clamp_pitch(player.position + dir.rotated(angle) * 10.0, config)
		if candidate.distance_to(player.position) > 1.0:
			return candidate
	return base


func _candidate(score: float, target_pos: Vector2, target_player_id: String) -> Dictionary:
	return {"score": score, "target_pos": target_pos, "target_player_id": target_player_id}


func _result(
	intent: String, target_pos: Vector2, target_player_id: String, score: float
) -> Dictionary:
	return {
		"intent": intent,
		"target_pos": target_pos,
		"target_player_id": target_player_id,
		"score": score,
	}


func _is_cover_presser(player: PlayerMatchData, team_context: TeamTacticsContext) -> bool:
	return team_context != null and team_context.cover_targets.has(player.player_id)


func _setup_for(config: MatchConfigData, team_id: String) -> TacticalSetupData:
	if config == null:
		return null
	if team_id == config.home_club_id:
		return config.home_setup
	if team_id == config.away_club_id:
		return config.away_setup
	return null


func _team_has_ball(team_id: String, state: MatchStateData) -> bool:
	if state.ball == null or state.ball.owner_player_id.is_empty():
		return false
	for player: PlayerMatchData in state.players:
		if player.player_id == state.ball.owner_player_id:
			return player.team_id == team_id
	return false


func _outfield_attrs(roster_player: PlayerData) -> OutfieldAttrsData:
	return roster_player.outfield_attrs if roster_player != null else OutfieldAttrsData.new()


func _personality(roster_player: PlayerData) -> PersonalityData:
	return roster_player.personality if roster_player != null else PersonalityData.new()


func _half_number(state: MatchStateData) -> int:
	if state == null:
		return 1
	if state.phase == "second_half":
		return 2
	return state.half_number


func _attack_vector(attack_y: float) -> Vector2:
	return Vector2(0.0, attack_y)


func _attacking_goal_center(config: MatchConfigData, attack_y: float) -> Vector2:
	return Vector2(
		config.tuning.pitch_width_m * 0.5, 0.0 if attack_y < 0.0 else config.tuning.pitch_length_m
	)


func _own_goal_center(team_id: String, config: MatchConfigData, half_number: int) -> Vector2:
	var attack_y: float = MatchSides.attack_direction(team_id, config, half_number)
	return Vector2(
		config.tuning.pitch_width_m * 0.5, config.tuning.pitch_length_m if attack_y < 0.0 else 0.0
	)


func _clamp_pitch(pos: Vector2, config: MatchConfigData) -> Vector2:
	return Vector2(
		clampf(pos.x, PITCH_MARGIN_M, config.tuning.pitch_width_m - PITCH_MARGIN_M),
		clampf(pos.y, PITCH_MARGIN_M, config.tuning.pitch_length_m - PITCH_MARGIN_M),
	)

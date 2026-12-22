class_name MatchFlow
extends RefCounted

const GOAL_PAUSE_SECONDS: float = 2.0

var _half_number: int = 1
var _goal_pause_remaining: float = 0.0
var _half_duration_sec: float = 0.0
var _next_event_id: int = 1


func initialize(state: MatchStateData) -> void:
	_half_number = 1
	_goal_pause_remaining = 0.0
	_half_duration_sec = 0.0
	_next_event_id = 1
	state.phase = "pre_kickoff"
	state.clock_seconds = 0.0
	state.half_number = 1
	state.set_piece = SetPieceStateData.new()


func step(
	state: MatchStateData, delta_seconds: float, half_duration_sec: float
) -> Array[MatchEventData]:
	var events: Array[MatchEventData] = []
	if state == null or not is_finite(delta_seconds) or delta_seconds <= 0.0:
		return events
	if not is_finite(half_duration_sec) or half_duration_sec <= 0.0:
		push_error("MatchFlow received an invalid half duration")
		return events
	_half_duration_sec = half_duration_sec

	match state.phase:
		"pre_kickoff":
			state.phase = "kickoff_ready"
		"kickoff_ready":
			state.phase = "first_half" if _half_number == 1 else "second_half"
			events.append(_create_event(state, "kickoff"))
		"first_half", "second_half":
			_advance_half_clock(state, delta_seconds, half_duration_sec, events)
		"goal_scored":
			_goal_pause_remaining = maxf(_goal_pause_remaining - delta_seconds, 0.0)
			if _goal_pause_remaining <= 0.0:
				state.phase = "kickoff_ready"
		"throw_in", "corner", "goal_kick":
			if state.set_piece != null:
				state.set_piece.setup_elapsed_sec += delta_seconds
				if state.set_piece.substate == "ready":
					state.set_piece.ready_elapsed_sec += delta_seconds
			if _advance_half_clock(state, delta_seconds, half_duration_sec, events):
				if state.set_piece != null:
					state.set_piece.reset()

	return events


func register_goal(state: MatchStateData, team_id: String, player_id: String) -> MatchEventData:
	if state == null or (state.phase != "first_half" and state.phase != "second_half"):
		push_error("MatchFlow cannot register a goal outside active play")
		return null
	state.phase = "goal_scored"
	_goal_pause_remaining = GOAL_PAUSE_SECONDS
	return _create_event(state, "goal", team_id, player_id, state.ball.position)


func resume_from_halftime(state: MatchStateData) -> bool:
	if state == null or state.phase != "half_time":
		return false
	_half_number = 2
	state.half_number = 2
	state.clock_seconds = 0.0
	state.phase = "kickoff_ready"
	return true


func begin_set_piece(
	state: MatchStateData,
	restart_type: String,
	team_id: String,
	taker_id: String,
	spot_pos: Vector2
) -> void:
	if state == null or state.set_piece == null:
		return
	if state.phase != "first_half" and state.phase != "second_half":
		return
	state.phase = restart_type
	state.set_piece.active = true
	state.set_piece.restart_type = restart_type
	state.set_piece.team_id = team_id
	state.set_piece.taker_player_id = taker_id
	state.set_piece.spot_pos = spot_pos
	state.set_piece.setup_elapsed_sec = 0.0
	state.set_piece.ready_elapsed_sec = 0.0
	state.set_piece.substate = "moving"
	if state.ball != null:
		state.ball.position = spot_pos
		state.ball.velocity = Vector2.ZERO
		state.ball.owner_player_id = ""
	state.ext.erase("pending_pass")


func complete_set_piece(state: MatchStateData) -> MatchEventData:
	if state == null or state.set_piece == null:
		return null
	if state.phase != "throw_in" and state.phase != "corner" and state.phase != "goal_kick":
		return null
	var event: MatchEventData = _create_event(
		state,
		state.set_piece.restart_type,
		state.set_piece.team_id,
		state.set_piece.taker_player_id,
		state.set_piece.spot_pos
	)
	state.set_piece.reset()
	state.phase = "first_half" if _half_number == 1 else "second_half"
	return event


func _advance_half_clock(
	state: MatchStateData,
	delta_seconds: float,
	half_duration_sec: float,
	events: Array[MatchEventData]
) -> bool:
	state.clock_seconds = minf(state.clock_seconds + delta_seconds, half_duration_sec)
	if state.clock_seconds < half_duration_sec:
		return false
	if _half_number == 1:
		state.phase = "half_time"
		events.append(_create_event(state, "half_time"))
	else:
		state.phase = "full_time"
		events.append(_create_event(state, "full_time"))
	return true


func get_half_number() -> int:
	return _half_number


func allocate_event_id() -> int:
	var event_id: int = _next_event_id
	_next_event_id += 1
	return event_id


func _create_event(
	state: MatchStateData,
	event_type: String,
	team_id: String = "",
	player_id: String = "",
	pitch_pos: Vector2 = Vector2.ZERO
) -> MatchEventData:
	var event: MatchEventData = MatchEventData.new()
	event.event_id = allocate_event_id()
	event.tick_index = state.tick_index
	event.match_minute = int(
		floor((float(_half_number - 1) * _half_duration_sec + state.clock_seconds) / 60.0)
	)
	event.half = _half_number
	event.event_type = event_type
	event.team_id = team_id
	event.primary_player_id = player_id
	event.pitch_pos = pitch_pos
	return event

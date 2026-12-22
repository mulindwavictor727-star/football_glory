class_name MatchRunner
extends Node

## Headless fixed timestep match simulation driver.
## Advances exclusively via step_tick() or advance_frame() calls from outside.

signal tick_completed(tick_index: int, ai_ticked: bool)
signal state_updated(state: MatchStateData)
signal event_emitted(event: MatchEventData)
signal match_report_ready(report: MatchReportData)

const SIM_HZ: float = 30.0
const FIXED_DT: float = 1.0 / SIM_HZ
const AI_TICK_INTERVAL: int = 3
const MAX_FRAME_DELTA: float = 0.25

var _rng: MatchRng
var _engine: MatchEngine
var _tick_count: int = 0
var _ai_tick_count: int = 0
var _elapsed_sim_time: float = 0.0
var _accumulator: float = 0.0
var _speed_multiplier: float = 1.0
var _initialized: bool = false
var _report_emitted: bool = false


func initialize(seed_value: int = 1) -> void:
	_rng = MatchRng.new(seed_value)
	_engine = null
	_tick_count = 0
	_ai_tick_count = 0
	_elapsed_sim_time = 0.0
	_accumulator = 0.0
	_speed_multiplier = 1.0
	_initialized = true
	_report_emitted = false


func start_match(config: MatchConfigData) -> void:
	if config == null:
		push_error("MatchRunner.start_match requires a MatchConfigData")
		return
	initialize(config.master_seed)
	_engine = MatchEngine.new()
	var state: MatchStateData = _engine.start_match(config, _rng)
	state_updated.emit(state)


func resume_from_halftime() -> bool:
	if _engine == null:
		return false
	var resumed: bool = _engine.resume_from_halftime()
	if resumed:
		for event: MatchEventData in _engine.consume_halftime_sub_events():
			event_emitted.emit(event)
		state_updated.emit(_engine.get_state())
	return resumed


func get_match_state() -> MatchStateData:
	return _engine.get_state() if _engine != null else null


func apply_tactical_change(
	command: TacticalChangeCommand, formation: FormationData = null
) -> Array[String]:
	if _engine == null:
		return ["match has not started"]
	var errors: Array[String] = _engine.apply_tactical_change(command, formation)
	if errors.is_empty():
		state_updated.emit(_engine.get_state())
	return errors


func queue_substitution(command: SubstitutionCommand) -> Array[String]:
	if _engine == null:
		return ["match has not started"]
	var errors: Array[String] = _engine.queue_substitution(command)
	if errors.is_empty():
		state_updated.emit(_engine.get_state())
	return errors


func cancel_pending_substitution(team_id: String, out_player_id: String) -> bool:
	if _engine == null:
		return false
	var cancelled: bool = _engine.cancel_pending_substitution(team_id, out_player_id)
	if cancelled:
		state_updated.emit(_engine.get_state())
	return cancelled


func get_active_setup(team_id: String) -> TacticalSetupData:
	return _engine.get_active_setup(team_id) if _engine != null else null


func build_match_report() -> MatchReportData:
	return _engine.build_match_report() if _engine != null else MatchReportData.new()


func set_speed_multiplier(multiplier: float) -> void:
	if is_finite(multiplier):
		_speed_multiplier = maxf(0.0, multiplier)
	else:
		_speed_multiplier = 0.0


func advance_frame(frame_delta: float) -> int:
	if not _initialized:
		initialize(1)
	if not is_finite(frame_delta):
		return 0
	var clamped_delta: float = clampf(frame_delta, 0.0, MAX_FRAME_DELTA)
	_accumulator += clamped_delta * _speed_multiplier
	var steps_run: int = 0
	var safety_limit: int = ceili(MAX_FRAME_DELTA / FIXED_DT * 4.0)
	while _accumulator >= FIXED_DT and steps_run < safety_limit:
		_accumulator -= FIXED_DT
		step_tick(FIXED_DT)
		steps_run += 1
	return steps_run


func step_tick(fixed_dt: float = FIXED_DT) -> void:
	if not _initialized:
		initialize(1)
	if not is_finite(fixed_dt) or fixed_dt <= 0.0:
		return
	_tick_count += 1
	_elapsed_sim_time = float(_tick_count) / SIM_HZ
	var ai_ticked: bool = (_tick_count % AI_TICK_INTERVAL) == 0
	if ai_ticked:
		_ai_tick_count += 1
	if _engine != null:
		var events: Array[MatchEventData] = _engine.step_tick(fixed_dt, ai_ticked)
		for event: MatchEventData in events:
			event_emitted.emit(event)
		var state: MatchStateData = _engine.get_state()
		state_updated.emit(state)
		if state != null and state.phase == "full_time" and not _report_emitted:
			_report_emitted = true
			match_report_ready.emit(_engine.build_match_report())
	tick_completed.emit(_tick_count, ai_ticked)


func get_rng() -> MatchRng:
	if not _initialized:
		initialize(1)
	return _rng


func get_snapshot() -> Dictionary:
	return {
		"initialized": _initialized,
		"master_seed": _rng.master_seed if _rng != null else 0,
		"tick_count": _tick_count,
		"ai_tick_count": _ai_tick_count,
		"elapsed_sim_time": _elapsed_sim_time,
		"speed_multiplier": _speed_multiplier,
	}

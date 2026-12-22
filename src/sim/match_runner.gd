# gdlint: disable=max-public-methods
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
var _debug_capture_enabled: bool = false
var _logger: DiagnosticLogger = DiagnosticLogger.new()
var _match_config: MatchConfigData = null


func initialize(seed_value: int = 1) -> void:
	_rng = MatchRng.new(seed_value)
	_engine = null
	_match_config = null
	_tick_count = 0
	_ai_tick_count = 0
	_elapsed_sim_time = 0.0
	_accumulator = 0.0
	_speed_multiplier = 1.0
	_initialized = true
	_report_emitted = false


func start_match(config: MatchConfigData) -> void:
	_logger.reset()
	if config == null:
		_logger.record_fields(
			0, 1, 0.0, "validation", "error", "", "", "start_match called with null MatchConfigData"
		)
		push_error("MatchRunner.start_match requires a MatchConfigData")
		return
	initialize(config.master_seed)
	_match_config = config.clone()
	_engine = MatchEngine.new()
	_engine.set_debug_capture_enabled(_debug_capture_enabled)
	var state: MatchStateData = _engine.start_match(config, _rng)
	(
		_logger
		. record_fields(
			0,
			state.half_number if state != null else 1,
			state.clock_seconds if state != null else 0.0,
			"system",
			"info",
			"",
			"",
			"start_match",
			{
				"match_id": _match_config.match_id,
				"master_seed": _match_config.master_seed,
				"home_club_id": _match_config.home_club_id,
				"away_club_id": _match_config.away_club_id,
			}
		)
	)
	state_updated.emit(state)


func set_debug_capture_enabled(enabled: bool) -> void:
	_debug_capture_enabled = enabled
	if _engine != null:
		_engine.set_debug_capture_enabled(enabled)


func is_debug_capture_enabled() -> bool:
	return _debug_capture_enabled


func get_ai_debug_snapshot() -> AiDebugSnapshotData:
	if not _debug_capture_enabled or _engine == null:
		return null
	return _engine.get_ai_debug_snapshot()


func get_diagnostic_entries() -> Array[DiagnosticLogEntryData]:
	return _logger.get_entries()


func get_diagnostic_dropped_count() -> int:
	return _logger.get_dropped_count()


func get_diagnostic_total_captured() -> int:
	return _logger.get_total_captured()


func record_export_error(message: String) -> void:
	var state: MatchStateData = _engine.get_state() if _engine != null else null
	_logger.record_fields(
		state.tick_index if state != null else _tick_count,
		state.half_number if state != null else 1,
		state.clock_seconds if state != null else 0.0,
		"system",
		"error",
		"",
		"",
		message
	)


func build_diagnostic_jsonl(exported_utc: String = "") -> String:
	if _engine == null or _match_config == null:
		return ""
	var live_config: MatchConfigData = _engine.get_active_config()
	var cfg: MatchConfigData = live_config if live_config != null else _match_config
	var header: DiagnosticLogHeaderData = DiagnosticLogHeaderData.new()
	header.schema_version = DiagnosticLogHeaderData.SCHEMA_VERSION
	header.match_id = cfg.match_id
	header.master_seed = cfg.master_seed
	header.home_club_id = cfg.home_club_id
	header.away_club_id = cfg.away_club_id
	header.kickoff_home_formation_id = _engine.get_kickoff_formation_id("home")
	header.kickoff_away_formation_id = _engine.get_kickoff_formation_id("away")
	header.home_formation_id = cfg.home_formation.id if cfg.home_formation != null else ""
	header.away_formation_id = cfg.away_formation.id if cfg.away_formation != null else ""
	if cfg.tuning != null:
		header.tuning_version = "%s:v%d" % [cfg.tuning.id, cfg.tuning.schema_version]
	header.exported_utc = exported_utc
	header.dropped_count = _logger.get_dropped_count()
	header.total_captured = _logger.get_total_captured()
	return _logger.to_jsonl(header)


func resume_from_halftime() -> bool:
	if _engine == null:
		return false
	var resumed: bool = _engine.resume_from_halftime()
	if resumed:
		var state: MatchStateData = _engine.get_state()
		_logger.record_fields(
			state.tick_index if state != null else _tick_count,
			state.half_number if state != null else 2,
			state.clock_seconds if state != null else 0.0,
			"system",
			"info",
			"",
			"",
			"resume_from_halftime"
		)
		for event: MatchEventData in _engine.consume_halftime_sub_events():
			_record_match_event(event, state)
			event_emitted.emit(event)
		state_updated.emit(state)
	return resumed


func get_match_state() -> MatchStateData:
	return _engine.get_state() if _engine != null else null


func apply_tactical_change(
	command: TacticalChangeCommand, formation: FormationData = null
) -> Array[String]:
	if _engine == null:
		var not_started: Array[String] = ["match has not started"]
		_record_validation_errors("apply_tactical_change", "", not_started)
		return not_started
	var errors: Array[String] = _engine.apply_tactical_change(command, formation)
	if errors.is_empty():
		state_updated.emit(_engine.get_state())
	else:
		var team_id: String = command.team_id if command != null else ""
		_record_validation_errors("apply_tactical_change", team_id, errors)
	return errors


func queue_substitution(command: SubstitutionCommand) -> Array[String]:
	if _engine == null:
		var not_started: Array[String] = ["match has not started"]
		_record_validation_errors("queue_substitution", "", not_started)
		return not_started
	var errors: Array[String] = _engine.queue_substitution(command)
	if errors.is_empty():
		state_updated.emit(_engine.get_state())
	else:
		var team_id: String = command.team_id if command != null else ""
		_record_validation_errors("queue_substitution", team_id, errors)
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
	if _speed_multiplier <= 0.0:
		_accumulator = 0.0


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
		if _speed_multiplier <= 0.0:
			break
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
		var state: MatchStateData = _engine.get_state()
		for event: MatchEventData in events:
			_record_match_event(event, state)
			event_emitted.emit(event)
		for debug_entry: DiagnosticLogEntryData in _engine.consume_debug_log_entries():
			_logger.record(debug_entry)
		state_updated.emit(state)
		if state != null and state.phase == "full_time" and not _report_emitted:
			_report_emitted = true
			match_report_ready.emit(_engine.build_match_report())
	tick_completed.emit(_tick_count, ai_ticked)


func _record_match_event(event: MatchEventData, state: MatchStateData) -> void:
	if event == null:
		return
	_logger.record_fields(
		event.tick_index,
		event.half,
		state.clock_seconds if state != null else 0.0,
		"event",
		"info",
		event.team_id,
		event.primary_player_id,
		event.event_type,
		event.to_dict()
	)


func _record_validation_errors(source: String, team_id: String, errors: Array[String]) -> void:
	var state: MatchStateData = _engine.get_state() if _engine != null else null
	_logger.record_fields(
		state.tick_index if state != null else _tick_count,
		state.half_number if state != null else 1,
		state.clock_seconds if state != null else 0.0,
		"validation",
		"warning",
		team_id,
		"",
		source,
		{"errors": errors.duplicate()}
	)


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

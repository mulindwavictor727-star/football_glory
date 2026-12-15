class_name MatchRunner
extends Node

## Headless fixed timestep match simulation driver.
## Advances exclusively via step_tick() or advance_frame() calls from outside.

signal tick_completed(tick_index: int, ai_ticked: bool)

const SIM_HZ: float = 30.0
const FIXED_DT: float = 1.0 / SIM_HZ
const AI_TICK_INTERVAL: int = 3
const MAX_FRAME_DELTA: float = 0.25

var _rng: MatchRng
var _tick_count: int = 0
var _ai_tick_count: int = 0
var _elapsed_sim_time: float = 0.0
var _accumulator: float = 0.0
var _speed_multiplier: float = 1.0
var _initialized: bool = false


func initialize(seed_value: int = 1) -> void:
	_rng = MatchRng.new(seed_value)
	_tick_count = 0
	_ai_tick_count = 0
	_elapsed_sim_time = 0.0
	_accumulator = 0.0
	_speed_multiplier = 1.0
	_initialized = true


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

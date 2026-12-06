class_name MatchTuningData
extends RefCounted

var schema_version: int = 1
var id: String = "default"
var pitch_length_m: float = 105.0
var pitch_width_m: float = 68.0
var goal_width_m: float = 7.32
var half_duration_sec: float = 300.0
var max_squad_size: int = 25
var max_bench_size: int = 7
var max_substitutions: int = 5
var kit_clash_distance: float = 0.35
var ball_drag: float = 0.0
var ball_bounce: float = 0.0
var stamina_drain_rate: float = 0.0
var sim_tick_hz: int = 30
var ai_tick_hz: int = 10
var ext: Dictionary = {}


func from_dict(data: Dictionary) -> MatchTuningData:
	schema_version = int(data.get("schema_version", 1))
	id = str(data.get("id", "default"))
	pitch_length_m = float(data.get("pitch_length_m", 105.0))
	pitch_width_m = float(data.get("pitch_width_m", 68.0))
	goal_width_m = float(data.get("goal_width_m", 7.32))
	half_duration_sec = float(data.get("half_duration_sec", 300.0))
	max_squad_size = int(data.get("max_squad_size", 25))
	max_bench_size = int(data.get("max_bench_size", 7))
	max_substitutions = int(data.get("max_substitutions", 5))
	kit_clash_distance = float(data.get("kit_clash_distance", 0.35))
	ball_drag = float(data.get("ball_drag", 0.0))
	ball_bounce = float(data.get("ball_bounce", 0.0))
	stamina_drain_rate = float(data.get("stamina_drain_rate", 0.0))
	sim_tick_hz = int(data.get("sim_tick_hz", 30))
	ai_tick_hz = int(data.get("ai_tick_hz", 10))
	ext = data.get("ext", {}).duplicate(true)
	return self


func to_dict() -> Dictionary:
	return {
		"schema_version": schema_version,
		"id": id,
		"pitch_length_m": pitch_length_m,
		"pitch_width_m": pitch_width_m,
		"goal_width_m": goal_width_m,
		"half_duration_sec": half_duration_sec,
		"max_squad_size": max_squad_size,
		"max_bench_size": max_bench_size,
		"max_substitutions": max_substitutions,
		"kit_clash_distance": kit_clash_distance,
		"ball_drag": ball_drag,
		"ball_bounce": ball_bounce,
		"stamina_drain_rate": stamina_drain_rate,
		"sim_tick_hz": sim_tick_hz,
		"ai_tick_hz": ai_tick_hz,
		"ext": ext.duplicate(true),
	}


func clone() -> MatchTuningData:
	var copied: MatchTuningData = MatchTuningData.new()
	copied.from_dict(to_dict())
	return copied

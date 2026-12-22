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
var ball_drag: float = 0.85
var ball_bounce: float = 0.78
var ball_capture_radius_m: float = 1.8
var ball_max_control_speed_mps: float = 18.0
var kick_speed_pass_mps: float = 14.5
var kick_speed_shot_mps: float = 23.0
var kick_cooldown_ticks: int = 8
var player_base_speed_mps: float = 6.4
var player_chase_speed_mps: float = 7.2
var gk_lateral_speed_mps: float = 5.6
var gk_base_offset_m: float = 3.5
var gk_max_advance_m: float = 28.0
var gk_goal_track_half_width_m: float = 6.5
var gk_save_reach_m: float = 2.2
var vision_range_base_m: float = 18.0
var vision_range_max_m: float = 36.0
var vision_cone_half_deg: float = 65.0
var awareness_radius_m: float = 6.0
var memory_decay_sec: float = 3.0
var stamina_drain_rate: float = 1.8
var stamina_recovery_rate: float = 0.9
var tackle_cooldown_ticks: int = 15
var stagger_cooldown_ticks: int = 18
var sim_tick_hz: int = 30
var ai_tick_hz: int = 10
var tactical_line_step_m: float = 6.0
var tactical_width_step_scale: float = 0.12
var tactical_compactness_step_scale: float = 0.10
var press_trigger_radius_m: float = 16.0
var press_support_cap: int = 2
var overlap_lead_m: float = 12.0
var set_piece_setup_timeout_sec: float = 6.0
var set_piece_ready_delay_sec: float = 0.45
var throw_in_speed_mps: float = 12.5
var corner_kick_speed_mps: float = 17.5
var goal_kick_speed_mps: float = 20.5
var corner_opponent_clearance_m: float = 9.15
var throw_in_opponent_clearance_m: float = 2.0
var goal_kick_spot_offset_m: float = 5.5
var ai_sub_minute_ratio: float = 0.67
var ai_sub_stamina_threshold: float = 40.0
var ext: Dictionary = {}


func from_dict(data: Dictionary) -> MatchTuningData:
	var schema_variant: Variant = data.get("schema_version", 1)
	schema_version = int(schema_variant) if schema_variant is int or schema_variant is float else 1
	id = str(data.get("id", "default"))
	pitch_length_m = _float_field(data, "pitch_length_m", 105.0)
	pitch_width_m = _float_field(data, "pitch_width_m", 68.0)
	goal_width_m = _float_field(data, "goal_width_m", 7.32)
	half_duration_sec = _float_field(data, "half_duration_sec", 300.0)
	max_squad_size = _int_field(data, "max_squad_size", 25)
	max_bench_size = _int_field(data, "max_bench_size", 7)
	max_substitutions = _int_field(data, "max_substitutions", 5)
	kit_clash_distance = _float_field(data, "kit_clash_distance", 0.35)
	ball_drag = _float_field(data, "ball_drag", 0.85)
	ball_bounce = _float_field(data, "ball_bounce", 0.78)
	ball_capture_radius_m = _float_field(data, "ball_capture_radius_m", 1.8)
	ball_max_control_speed_mps = _float_field(data, "ball_max_control_speed_mps", 18.0)
	kick_speed_pass_mps = _float_field(data, "kick_speed_pass_mps", 14.5)
	kick_speed_shot_mps = _float_field(data, "kick_speed_shot_mps", 23.0)
	kick_cooldown_ticks = _int_field(data, "kick_cooldown_ticks", 8)
	player_base_speed_mps = _float_field(data, "player_base_speed_mps", 6.4)
	player_chase_speed_mps = _float_field(data, "player_chase_speed_mps", 7.2)
	gk_lateral_speed_mps = _float_field(data, "gk_lateral_speed_mps", 5.6)
	gk_base_offset_m = _float_field(data, "gk_base_offset_m", 3.5)
	gk_max_advance_m = _float_field(data, "gk_max_advance_m", 28.0)
	gk_goal_track_half_width_m = _float_field(data, "gk_goal_track_half_width_m", 6.5)
	gk_save_reach_m = _float_field(data, "gk_save_reach_m", 2.2)
	vision_range_base_m = _float_field(data, "vision_range_base_m", 18.0)
	vision_range_max_m = _float_field(data, "vision_range_max_m", 36.0)
	vision_cone_half_deg = _float_field(data, "vision_cone_half_deg", 65.0)
	awareness_radius_m = _float_field(data, "awareness_radius_m", 6.0)
	memory_decay_sec = _float_field(data, "memory_decay_sec", 3.0)
	stamina_drain_rate = _float_field(data, "stamina_drain_rate", 1.8)
	stamina_recovery_rate = _float_field(data, "stamina_recovery_rate", 0.9)
	tackle_cooldown_ticks = _int_field(data, "tackle_cooldown_ticks", 15)
	stagger_cooldown_ticks = _int_field(data, "stagger_cooldown_ticks", 18)
	sim_tick_hz = _int_field(data, "sim_tick_hz", 30)
	ai_tick_hz = _int_field(data, "ai_tick_hz", 10)
	tactical_line_step_m = _float_field(data, "tactical_line_step_m", 6.0)
	tactical_width_step_scale = _float_field(data, "tactical_width_step_scale", 0.12)
	tactical_compactness_step_scale = _float_field(data, "tactical_compactness_step_scale", 0.10)
	press_trigger_radius_m = _float_field(data, "press_trigger_radius_m", 16.0)
	press_support_cap = _int_field(data, "press_support_cap", 2)
	overlap_lead_m = _float_field(data, "overlap_lead_m", 12.0)
	set_piece_setup_timeout_sec = _float_field(data, "set_piece_setup_timeout_sec", 6.0)
	set_piece_ready_delay_sec = _float_field(data, "set_piece_ready_delay_sec", 0.45)
	throw_in_speed_mps = _float_field(data, "throw_in_speed_mps", 12.5)
	corner_kick_speed_mps = _float_field(data, "corner_kick_speed_mps", 17.5)
	goal_kick_speed_mps = _float_field(data, "goal_kick_speed_mps", 20.5)
	corner_opponent_clearance_m = _float_field(data, "corner_opponent_clearance_m", 9.15)
	throw_in_opponent_clearance_m = _float_field(data, "throw_in_opponent_clearance_m", 2.0)
	goal_kick_spot_offset_m = _float_field(data, "goal_kick_spot_offset_m", 5.5)
	ai_sub_minute_ratio = _float_field(data, "ai_sub_minute_ratio", 0.67)
	ai_sub_stamina_threshold = _float_field(data, "ai_sub_stamina_threshold", 40.0)
	var ext_value: Variant = data.get("ext", {})
	ext = ext_value.duplicate(true) if ext_value is Dictionary else {}
	return self


func _int_field(data: Dictionary, key: String, fallback: int) -> int:
	var value: Variant = data.get(key, fallback)
	return int(value) if value is int or value is float else fallback


func _float_field(data: Dictionary, key: String, fallback: float) -> float:
	var value: Variant = data.get(key, fallback)
	return float(value) if value is int or value is float else fallback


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
		"ball_capture_radius_m": ball_capture_radius_m,
		"ball_max_control_speed_mps": ball_max_control_speed_mps,
		"kick_speed_pass_mps": kick_speed_pass_mps,
		"kick_speed_shot_mps": kick_speed_shot_mps,
		"kick_cooldown_ticks": kick_cooldown_ticks,
		"player_base_speed_mps": player_base_speed_mps,
		"player_chase_speed_mps": player_chase_speed_mps,
		"gk_lateral_speed_mps": gk_lateral_speed_mps,
		"gk_base_offset_m": gk_base_offset_m,
		"gk_max_advance_m": gk_max_advance_m,
		"gk_goal_track_half_width_m": gk_goal_track_half_width_m,
		"gk_save_reach_m": gk_save_reach_m,
		"vision_range_base_m": vision_range_base_m,
		"vision_range_max_m": vision_range_max_m,
		"vision_cone_half_deg": vision_cone_half_deg,
		"awareness_radius_m": awareness_radius_m,
		"memory_decay_sec": memory_decay_sec,
		"stamina_drain_rate": stamina_drain_rate,
		"stamina_recovery_rate": stamina_recovery_rate,
		"tackle_cooldown_ticks": tackle_cooldown_ticks,
		"stagger_cooldown_ticks": stagger_cooldown_ticks,
		"sim_tick_hz": sim_tick_hz,
		"ai_tick_hz": ai_tick_hz,
		"tactical_line_step_m": tactical_line_step_m,
		"tactical_width_step_scale": tactical_width_step_scale,
		"tactical_compactness_step_scale": tactical_compactness_step_scale,
		"press_trigger_radius_m": press_trigger_radius_m,
		"press_support_cap": press_support_cap,
		"overlap_lead_m": overlap_lead_m,
		"set_piece_setup_timeout_sec": set_piece_setup_timeout_sec,
		"set_piece_ready_delay_sec": set_piece_ready_delay_sec,
		"throw_in_speed_mps": throw_in_speed_mps,
		"corner_kick_speed_mps": corner_kick_speed_mps,
		"goal_kick_speed_mps": goal_kick_speed_mps,
		"corner_opponent_clearance_m": corner_opponent_clearance_m,
		"throw_in_opponent_clearance_m": throw_in_opponent_clearance_m,
		"goal_kick_spot_offset_m": goal_kick_spot_offset_m,
		"ai_sub_minute_ratio": ai_sub_minute_ratio,
		"ai_sub_stamina_threshold": ai_sub_stamina_threshold,
		"ext": ext.duplicate(true),
	}


func clone() -> MatchTuningData:
	var copied: MatchTuningData = MatchTuningData.new()
	copied.from_dict(to_dict())
	return copied

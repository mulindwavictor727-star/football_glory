class_name TeamTacticsDebugData
extends RefCounted

## Immutable copy of one team's TeamTacticsContext captured at a 10 Hz AI tick.

var team_id: String = ""
var phase: String = "reset"
var ball_zone_progress: float = 0.5
var defensive_line_y: float = 0.0
var pressing_trigger_active: bool = false
var primary_presser_id: String = ""
var cover_targets: Dictionary = {}
var overlap_runner_id: String = ""
var overlap_target: Vector2 = Vector2.ZERO
var third_man_runner_id: String = ""
var third_man_target: Vector2 = Vector2.ZERO
var dynamic_anchors: Dictionary = {}


func to_dict() -> Dictionary:
	return {
		"team_id": team_id,
		"phase": phase,
		"ball_zone_progress": ball_zone_progress,
		"defensive_line_y": defensive_line_y,
		"pressing_trigger_active": pressing_trigger_active,
		"primary_presser_id": primary_presser_id,
		"cover_targets": _serialize_vec2_dict(cover_targets),
		"overlap_runner_id": overlap_runner_id,
		"overlap_target": {"x": overlap_target.x, "y": overlap_target.y},
		"third_man_runner_id": third_man_runner_id,
		"third_man_target": {"x": third_man_target.x, "y": third_man_target.y},
		"dynamic_anchors": _serialize_vec2_dict(dynamic_anchors),
	}


func _serialize_vec2_dict(source: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for key: Variant in source:
		var value: Variant = source[key]
		if value is Vector2:
			var vec: Vector2 = value
			out[str(key)] = {"x": vec.x, "y": vec.y}
		elif value is Dictionary:
			out[str(key)] = (value as Dictionary).duplicate(true)
	return out

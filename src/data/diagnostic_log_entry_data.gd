class_name DiagnosticLogEntryData
extends RefCounted

## Single structured diagnostic log entry stored in DiagnosticLogger's circular buffer.

var seq: int = 0
var tick_index: int = 0
var half_number: int = 1
var clock_seconds: float = 0.0
var category: String = "event"
var level: String = "info"
var team_id: String = ""
var player_id: String = ""
var message: String = ""
var payload: Dictionary = {}


func to_dict() -> Dictionary:
	return {
		"seq": seq,
		"tick_index": tick_index,
		"half_number": half_number,
		"clock_seconds": clock_seconds,
		"category": category,
		"level": level,
		"team_id": team_id,
		"player_id": player_id,
		"message": message,
		"payload": _serialize_value(payload),
	}


func _serialize_value(value: Variant) -> Variant:
	if value is Vector2:
		var vec: Vector2 = value
		return {"x": vec.x, "y": vec.y}
	if value is Dictionary:
		var out: Dictionary = {}
		var source: Dictionary = value
		for key: Variant in source:
			out[str(key)] = _serialize_value(source[key])
		return out
	if value is Array:
		var out_array: Array[Variant] = []
		var source_array: Array = value
		for item: Variant in source_array:
			out_array.append(_serialize_value(item))
		return out_array
	return value

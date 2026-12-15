class_name MatchEventData
extends RefCounted

var event_id: int = 0
var tick_index: int = 0
var match_minute: int = 0
var half: int = 1
var event_type: String = ""
var team_id: String = ""
var primary_player_id: String = ""
var secondary_player_id: String = ""
var pitch_pos: Vector2 = Vector2.ZERO
var meta: Dictionary = {}


func to_dict() -> Dictionary:
	return {
		"event_id": event_id,
		"tick_index": tick_index,
		"match_minute": match_minute,
		"half": half,
		"event_type": event_type,
		"team_id": team_id,
		"primary_player_id": primary_player_id,
		"secondary_player_id": secondary_player_id,
		"pitch_pos": {"x": pitch_pos.x, "y": pitch_pos.y},
		"meta": meta.duplicate(true),
	}


func from_dict(data: Dictionary) -> MatchEventData:
	event_id = _int_field(data, "event_id", 0)
	tick_index = _int_field(data, "tick_index", 0)
	match_minute = _int_field(data, "match_minute", 0)
	half = _int_field(data, "half", 1)
	event_type = str(data.get("event_type", ""))
	team_id = str(data.get("team_id", ""))
	primary_player_id = str(data.get("primary_player_id", ""))
	secondary_player_id = str(data.get("secondary_player_id", ""))
	var pitch_variant: Variant = data.get("pitch_pos", {})
	var pitch_value: Dictionary = pitch_variant if pitch_variant is Dictionary else {}
	pitch_pos = Vector2(float(pitch_value.get("x", 0.0)), float(pitch_value.get("y", 0.0)))
	var meta_variant: Variant = data.get("meta", {})
	meta = meta_variant.duplicate(true) if meta_variant is Dictionary else {}
	return self


func _int_field(data: Dictionary, key: String, fallback: int) -> int:
	var value: Variant = data.get(key, fallback)
	return int(value) if value is int or value is float else fallback

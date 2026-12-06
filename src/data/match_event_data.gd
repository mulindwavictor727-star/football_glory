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
	event_id = int(data.get("event_id", 0))
	tick_index = int(data.get("tick_index", 0))
	match_minute = int(data.get("match_minute", 0))
	half = int(data.get("half", 1))
	event_type = str(data.get("event_type", ""))
	team_id = str(data.get("team_id", ""))
	primary_player_id = str(data.get("primary_player_id", ""))
	secondary_player_id = str(data.get("secondary_player_id", ""))
	var pitch_value: Dictionary = data.get("pitch_pos", {})
	pitch_pos = Vector2(float(pitch_value.get("x", 0.0)), float(pitch_value.get("y", 0.0)))
	meta = data.get("meta", {}).duplicate(true)
	return self

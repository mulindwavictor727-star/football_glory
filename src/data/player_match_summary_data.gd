class_name PlayerMatchSummaryData
extends RefCounted

var player_id: String = ""
var team_id: String = ""
var rating: float = 6.0
var goals: int = 0
var assists: int = 0
var passes_completed: int = 0
var passes_attempted: int = 0
var shots: int = 0
var shots_on_target: int = 0
var tackles: int = 0
var saves: int = 0
var minutes_played: float = 0.0


func to_dict() -> Dictionary:
	return {
		"player_id": player_id,
		"team_id": team_id,
		"rating": rating,
		"goals": goals,
		"assists": assists,
		"passes_completed": passes_completed,
		"passes_attempted": passes_attempted,
		"shots": shots,
		"shots_on_target": shots_on_target,
		"tackles": tackles,
		"saves": saves,
		"minutes_played": minutes_played,
	}


func from_dict(data: Dictionary) -> PlayerMatchSummaryData:
	player_id = str(data.get("player_id", ""))
	team_id = str(data.get("team_id", ""))
	rating = _float_field(data, "rating", 6.0)
	goals = _int_field(data, "goals", 0)
	assists = _int_field(data, "assists", 0)
	passes_completed = _int_field(data, "passes_completed", 0)
	passes_attempted = _int_field(data, "passes_attempted", 0)
	shots = _int_field(data, "shots", 0)
	shots_on_target = _int_field(data, "shots_on_target", 0)
	tackles = _int_field(data, "tackles", 0)
	saves = _int_field(data, "saves", 0)
	minutes_played = _float_field(data, "minutes_played", 0.0)
	return self


func _int_field(data: Dictionary, key: String, fallback: int) -> int:
	var value: Variant = data.get(key, fallback)
	return int(value) if value is int or value is float else fallback


func _float_field(data: Dictionary, key: String, fallback: float) -> float:
	var value: Variant = data.get(key, fallback)
	return float(value) if value is int or value is float else fallback

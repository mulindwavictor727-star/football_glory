class_name PlayerMatchSummaryData
extends RefCounted

var player_id: String = ""
var team_id: String = ""
var rating: float = 6.0
var goals: int = 0
var assists: int = 0
var passes_completed: int = 0
var shots: int = 0
var tackles: int = 0


func to_dict() -> Dictionary:
	return {
		"player_id": player_id,
		"team_id": team_id,
		"rating": rating,
		"goals": goals,
		"assists": assists,
		"passes_completed": passes_completed,
		"shots": shots,
		"tackles": tackles,
	}


func from_dict(data: Dictionary) -> PlayerMatchSummaryData:
	player_id = str(data.get("player_id", ""))
	team_id = str(data.get("team_id", ""))
	var rating_variant: Variant = data.get("rating", 6.0)
	rating = float(rating_variant) if rating_variant is int or rating_variant is float else 6.0
	goals = _int_field(data, "goals", 0)
	assists = _int_field(data, "assists", 0)
	passes_completed = _int_field(data, "passes_completed", 0)
	shots = _int_field(data, "shots", 0)
	tackles = _int_field(data, "tackles", 0)
	return self


func _int_field(data: Dictionary, key: String, fallback: int) -> int:
	var value: Variant = data.get(key, fallback)
	return int(value) if value is int or value is float else fallback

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
	rating = float(data.get("rating", 6.0))
	goals = int(data.get("goals", 0))
	assists = int(data.get("assists", 0))
	passes_completed = int(data.get("passes_completed", 0))
	shots = int(data.get("shots", 0))
	tackles = int(data.get("tackles", 0))
	return self

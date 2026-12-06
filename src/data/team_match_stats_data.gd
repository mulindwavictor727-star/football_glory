class_name TeamMatchStatsData
extends RefCounted

var possession_percent: float = 0.0
var passes: int = 0
var passes_completed: int = 0
var shots: int = 0
var shots_on_target: int = 0
var goals: int = 0
var tackles: int = 0
var saves: int = 0


func to_dict() -> Dictionary:
	return {
		"possession_percent": possession_percent,
		"passes": passes,
		"passes_completed": passes_completed,
		"shots": shots,
		"shots_on_target": shots_on_target,
		"goals": goals,
		"tackles": tackles,
		"saves": saves,
	}


func from_dict(data: Dictionary) -> TeamMatchStatsData:
	possession_percent = float(data.get("possession_percent", 0.0))
	passes = int(data.get("passes", 0))
	passes_completed = int(data.get("passes_completed", 0))
	shots = int(data.get("shots", 0))
	shots_on_target = int(data.get("shots_on_target", 0))
	goals = int(data.get("goals", 0))
	tackles = int(data.get("tackles", 0))
	saves = int(data.get("saves", 0))
	return self

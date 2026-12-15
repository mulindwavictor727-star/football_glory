class_name TeamMatchStatsData
extends RefCounted

var possession_percent: float = 0.0
var passes: int = 0
var passes_completed: int = 0
var passes_short: int = 0
var passes_long: int = 0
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
		"passes_short": passes_short,
		"passes_long": passes_long,
		"shots": shots,
		"shots_on_target": shots_on_target,
		"goals": goals,
		"tackles": tackles,
		"saves": saves,
	}


func from_dict(data: Dictionary) -> TeamMatchStatsData:
	var possession_variant: Variant = data.get("possession_percent", 0.0)
	possession_percent = (
		float(possession_variant)
		if possession_variant is int or possession_variant is float
		else 0.0
	)
	passes = _int_field(data, "passes", 0)
	passes_completed = _int_field(data, "passes_completed", 0)
	passes_short = _int_field(data, "passes_short", 0)
	passes_long = _int_field(data, "passes_long", 0)
	shots = _int_field(data, "shots", 0)
	shots_on_target = _int_field(data, "shots_on_target", 0)
	goals = _int_field(data, "goals", 0)
	tackles = _int_field(data, "tackles", 0)
	saves = _int_field(data, "saves", 0)
	return self


func _int_field(data: Dictionary, key: String, fallback: int) -> int:
	var value: Variant = data.get(key, fallback)
	return int(value) if value is int or value is float else fallback

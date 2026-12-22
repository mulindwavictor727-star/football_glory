class_name AiDebugTraceData
extends RefCounted

## Nullable per player out object filled by UtilityAi only when debug capture is enabled.
## Keeps zero per player dictionary allocation when capture is off.

var utility_scores: Dictionary = {}
var hysteresis_bonus: float = 0.0
var commit_locked: bool = false
var winning_score: float = 0.0
var candidate_passes: Array[Dictionary] = []


func to_dict() -> Dictionary:
	var serialized_passes: Array[Dictionary] = []
	for entry: Dictionary in candidate_passes:
		var pos_value: Variant = entry.get("target_pos", Vector2.ZERO)
		var pos: Vector2 = pos_value if pos_value is Vector2 else Vector2.ZERO
		(
			serialized_passes
			. append(
				{
					"target_player_id": str(entry.get("target_player_id", "")),
					"target_pos": {"x": pos.x, "y": pos.y},
					"score": float(entry.get("score", 0.0)),
					"lane_danger": int(entry.get("lane_danger", 0)),
					"in_cone": bool(entry.get("in_cone", false)),
					"from_memory": bool(entry.get("from_memory", false)),
				}
			)
		)
	return {
		"utility_scores": utility_scores.duplicate(true),
		"hysteresis_bonus": hysteresis_bonus,
		"commit_locked": commit_locked,
		"winning_score": winning_score,
		"candidate_passes": serialized_passes,
	}

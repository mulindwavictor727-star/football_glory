class_name PlayerAiDebugData
extends RefCounted

## Immutable per player AI debug snapshot captured at the end of a 10 Hz AI tick.

var player_id: String = ""
var team_id: String = ""
var position: Vector2 = Vector2.ZERO
var facing_dir: Vector2 = Vector2.UP
var fsm_state: String = ""
var intent: String = ""
var previous_intent: String = ""
var winning_score: float = 0.0
var hysteresis_bonus: float = 0.0
var commit_locked: bool = false
var utility_scores: Dictionary = {}
var target_position: Vector2 = Vector2.ZERO
var pass_target_id: String = ""
var candidate_passes: Array[Dictionary] = []
var vision_cone_half_deg: float = 0.0
var vision_range_m: float = 0.0
var awareness_radius_m: float = 0.0
var ball_visible: bool = false
var ball_memory_age_sec: float = 0.0
var pressure_score: float = 0.0
var nearest_opponent_dist_m: float = 9999.0
var stamina: float = 100.0
var stagger_ticks: int = 0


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
		"player_id": player_id,
		"team_id": team_id,
		"position": {"x": position.x, "y": position.y},
		"facing_dir": {"x": facing_dir.x, "y": facing_dir.y},
		"fsm_state": fsm_state,
		"intent": intent,
		"previous_intent": previous_intent,
		"winning_score": winning_score,
		"hysteresis_bonus": hysteresis_bonus,
		"commit_locked": commit_locked,
		"utility_scores": utility_scores.duplicate(true),
		"target_position": {"x": target_position.x, "y": target_position.y},
		"pass_target_id": pass_target_id,
		"candidate_passes": serialized_passes,
		"vision_cone_half_deg": vision_cone_half_deg,
		"vision_range_m": vision_range_m,
		"awareness_radius_m": awareness_radius_m,
		"ball_visible": ball_visible,
		"ball_memory_age_sec": ball_memory_age_sec,
		"pressure_score": pressure_score,
		"nearest_opponent_dist_m": nearest_opponent_dist_m,
		"stamina": stamina,
		"stagger_ticks": stagger_ticks,
	}

class_name BallSnapshotData
extends RefCounted

var position: Vector2 = Vector2.ZERO
var velocity: Vector2 = Vector2.ZERO
var owner_player_id: String = ""


func to_dict() -> Dictionary:
	return {
		"position": {"x": position.x, "y": position.y},
		"velocity": {"x": velocity.x, "y": velocity.y},
		"owner_player_id": owner_player_id,
	}


func from_dict(data: Dictionary) -> BallSnapshotData:
	var position_value: Dictionary = data.get("position", {})
	var velocity_value: Dictionary = data.get("velocity", {})
	position = Vector2(float(position_value.get("x", 0.0)), float(position_value.get("y", 0.0)))
	velocity = Vector2(float(velocity_value.get("x", 0.0)), float(velocity_value.get("y", 0.0)))
	owner_player_id = str(data.get("owner_player_id", ""))
	return self

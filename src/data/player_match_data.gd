class_name PlayerMatchData
extends RefCounted

var player_id: String = ""
var team_id: String = ""
var position: Vector2 = Vector2.ZERO
var velocity: Vector2 = Vector2.ZERO
var stamina: float = 100.0
var state: String = "recover"
var facing_dir: Vector2 = Vector2.UP
var shirt_number: int = 1
var role_group: String = ""
var intent: String = ""
var target_position: Vector2 = Vector2.ZERO


func to_dict() -> Dictionary:
	return {
		"player_id": player_id,
		"team_id": team_id,
		"position": {"x": position.x, "y": position.y},
		"velocity": {"x": velocity.x, "y": velocity.y},
		"stamina": stamina,
		"state": state,
		"facing_dir": {"x": facing_dir.x, "y": facing_dir.y},
		"shirt_number": shirt_number,
		"role_group": role_group,
		"intent": intent,
		"target_position": {"x": target_position.x, "y": target_position.y},
	}


func from_dict(data: Dictionary) -> PlayerMatchData:
	player_id = str(data.get("player_id", ""))
	team_id = str(data.get("team_id", ""))
	var position_value: Variant = data.get("position", {})
	var position_data: Dictionary = position_value if position_value is Dictionary else {}
	position = Vector2(float(position_data.get("x", 0.0)), float(position_data.get("y", 0.0)))
	var velocity_value: Variant = data.get("velocity", {})
	var velocity_data: Dictionary = velocity_value if velocity_value is Dictionary else {}
	velocity = Vector2(float(velocity_data.get("x", 0.0)), float(velocity_data.get("y", 0.0)))
	var stamina_value: Variant = data.get("stamina", 100.0)
	stamina = float(stamina_value) if stamina_value is int or stamina_value is float else 100.0
	state = str(data.get("state", "recover"))
	var facing_value: Variant = data.get("facing_dir", {})
	var facing_data: Dictionary = facing_value if facing_value is Dictionary else {}
	facing_dir = Vector2(float(facing_data.get("x", 0.0)), float(facing_data.get("y", -1.0)))
	var shirt_value: Variant = data.get("shirt_number", 1)
	shirt_number = int(shirt_value) if shirt_value is int or shirt_value is float else 1
	role_group = str(data.get("role_group", ""))
	intent = str(data.get("intent", ""))
	var target_value: Variant = data.get("target_position", {})
	var target_data: Dictionary = target_value if target_value is Dictionary else {}
	target_position = Vector2(float(target_data.get("x", 0.0)), float(target_data.get("y", 0.0)))
	return self


func clone() -> PlayerMatchData:
	return PlayerMatchData.new().from_dict(to_dict())

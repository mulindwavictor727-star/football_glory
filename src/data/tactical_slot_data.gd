class_name TacticalSlotData
extends RefCounted

var slot_index: int = 0
var position_code: String = "GK"
var player_id: String = ""
var has_custom_anchor: bool = false
var custom_anchor: Vector2 = Vector2(0.0, 0.5)
var role_id: String = "gk"
var duty: String = "support"
var stay_back: bool = false
var get_forward: bool = false
var press_more: bool = false
var roam: bool = false


func from_dict(data: Dictionary) -> TacticalSlotData:
	var slot_variant: Variant = data.get("slot_index", 0)
	slot_index = int(slot_variant) if slot_variant is int or slot_variant is float else 0
	position_code = str(data.get("position_code", "GK"))
	player_id = str(data.get("player_id", ""))
	has_custom_anchor = bool(data.get("has_custom_anchor", false))
	var anchor_variant: Variant = data.get("custom_anchor", {})
	var anchor_value: Dictionary = anchor_variant if anchor_variant is Dictionary else {}
	var raw_x: Variant = anchor_value.get("x", 0.0)
	var raw_y: Variant = anchor_value.get("y", 0.5)
	var anchor_x: float = float(raw_x) if raw_x is int or raw_x is float else 0.0
	var anchor_y: float = float(raw_y) if raw_y is int or raw_y is float else 0.5
	custom_anchor = Vector2(anchor_x, anchor_y)
	role_id = str(data.get("role_id", "gk"))
	duty = str(data.get("duty", "support"))
	stay_back = bool(data.get("stay_back", false))
	get_forward = bool(data.get("get_forward", false))
	press_more = bool(data.get("press_more", false))
	roam = bool(data.get("roam", false))
	return self


func to_dict() -> Dictionary:
	return {
		"slot_index": slot_index,
		"position_code": position_code,
		"player_id": player_id,
		"has_custom_anchor": has_custom_anchor,
		"custom_anchor": {"x": custom_anchor.x, "y": custom_anchor.y},
		"role_id": role_id,
		"duty": duty,
		"stay_back": stay_back,
		"get_forward": get_forward,
		"press_more": press_more,
		"roam": roam,
	}


func clone() -> TacticalSlotData:
	var copied: TacticalSlotData = TacticalSlotData.new()
	copied.from_dict(to_dict())
	return copied

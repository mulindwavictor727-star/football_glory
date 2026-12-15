class_name FormationSlotData
extends RefCounted

var slot_index: int = 0
var position_code: String = "GK"
var anchor: Vector2 = Vector2.ZERO
var default_role_id: String = "gk"
var allowed_duties: Array[String] = []


func from_dict(data: Dictionary) -> FormationSlotData:
	var slot_variant: Variant = data.get("slot_index", 0)
	slot_index = int(slot_variant) if slot_variant is int or slot_variant is float else 0
	position_code = str(data.get("position_code", "GK"))
	default_role_id = str(data.get("default_role_id", "gk"))
	var anchor_variant: Variant = data.get("anchor", {})
	var anchor_value: Dictionary = anchor_variant if anchor_variant is Dictionary else {}
	var raw_x: Variant = anchor_value.get("x", 0.0)
	var raw_y: Variant = anchor_value.get("y", 0.5)
	var anchor_x: float = float(raw_x) if raw_x is int or raw_x is float else 0.0
	var anchor_y: float = float(raw_y) if raw_y is int or raw_y is float else 0.5
	anchor = Vector2(anchor_x, anchor_y)
	allowed_duties.clear()
	for duty: Variant in data.get("allowed_duties", []):
		allowed_duties.append(str(duty))
	return self


func to_dict() -> Dictionary:
	return {
		"slot_index": slot_index,
		"position_code": position_code,
		"anchor": {"x": anchor.x, "y": anchor.y},
		"default_role_id": default_role_id,
		"allowed_duties": allowed_duties.duplicate(),
	}


func clone() -> FormationSlotData:
	var copied: FormationSlotData = FormationSlotData.new()
	copied.from_dict(to_dict())
	return copied

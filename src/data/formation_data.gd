class_name FormationData
extends RefCounted

var schema_version: int = 1
var id: String = ""
var name: String = ""
var slots: Array[FormationSlotData] = []
var ext: Dictionary = {}


func from_dict(data: Dictionary) -> FormationData:
	schema_version = int(data.get("schema_version", 1))
	id = str(data.get("id", ""))
	name = str(data.get("name", ""))
	var ext_value: Variant = data.get("ext", {})
	ext = ext_value.duplicate(true) if ext_value is Dictionary else {}
	slots.clear()
	var slots_variant: Variant = data.get("slots", [])
	var slot_values: Array = slots_variant if slots_variant is Array else []
	for slot_value: Variant in slot_values:
		if slot_value is Dictionary:
			slots.append(FormationSlotData.new().from_dict(slot_value))
	return self


func to_dict() -> Dictionary:
	var slot_values: Array[Dictionary] = []
	for slot: FormationSlotData in slots:
		slot_values.append(slot.to_dict())
	return {
		"schema_version": schema_version,
		"id": id,
		"name": name,
		"slots": slot_values,
		"ext": ext.duplicate(true),
	}


func clone() -> FormationData:
	var copied: FormationData = FormationData.new()
	copied.from_dict(to_dict())
	return copied

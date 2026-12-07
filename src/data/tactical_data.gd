class_name TacticalSetupData
extends RefCounted

var schema_version: int = 1
var id: String = ""
var name: String = ""
var club_id: String = ""
var formation_id: String = ""
var is_custom: bool = false
var mentality: int = 3
var passing_style: int = 3
var attacking_width: int = 3
var pressing_intensity: int = 3
var defensive_line: int = 3
var compactness: int = 3
var slots: Array[TacticalSlotData] = []
var bench_player_ids: Array[String] = []
var ext: Dictionary = {}


func from_dict(data: Dictionary) -> TacticalSetupData:
	schema_version = int(data.get("schema_version", 1))
	id = str(data.get("id", ""))
	name = str(data.get("name", ""))
	club_id = str(data.get("club_id", ""))
	formation_id = str(data.get("formation_id", ""))
	is_custom = bool(data.get("is_custom", false))
	mentality = int(data.get("mentality", 3))
	passing_style = int(data.get("passing_style", 3))
	attacking_width = int(data.get("attacking_width", 3))
	pressing_intensity = int(data.get("pressing_intensity", 3))
	defensive_line = int(data.get("defensive_line", 3))
	compactness = int(data.get("compactness", 3))
	ext = data.get("ext", {}).duplicate(true)
	slots.clear()
	for slot_value: Variant in data.get("slots", []):
		if slot_value is Dictionary:
			slots.append(TacticalSlotData.new().from_dict(slot_value))
	bench_player_ids.clear()
	for bench_id: Variant in data.get("bench_player_ids", []):
		bench_player_ids.append(str(bench_id))
	return self


func to_dict() -> Dictionary:
	var slot_values: Array[Dictionary] = []
	for slot: TacticalSlotData in slots:
		slot_values.append(slot.to_dict())
	return {
		"schema_version": schema_version,
		"id": id,
		"name": name,
		"club_id": club_id,
		"formation_id": formation_id,
		"is_custom": is_custom,
		"mentality": mentality,
		"passing_style": passing_style,
		"attacking_width": attacking_width,
		"pressing_intensity": pressing_intensity,
		"defensive_line": defensive_line,
		"compactness": compactness,
		"slots": slot_values,
		"bench_player_ids": bench_player_ids.duplicate(),
		"ext": ext.duplicate(true),
	}


func clone() -> TacticalSetupData:
	var copied: TacticalSetupData = TacticalSetupData.new()
	copied.from_dict(to_dict())
	return copied

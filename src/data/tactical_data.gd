class_name TacticalSetupData
extends RefCounted

const ROLE_CATALOG: Dictionary = {
	"GK": ["gk"],
	"CB": ["cb", "ball_playing_cb"],
	"FB": ["fb", "wing_back"],
	"DM": ["dm"],
	"CM": ["cm", "box_to_box", "am"],
	"AM": ["am", "inside_forward"],
	"W": ["winger", "inside_forward", "wing_back"],
	"ST": ["striker", "target_forward", "inside_forward"],
}
const MUTUALLY_EXCLUSIVE_FLAGS: Array[String] = ["stay_back", "get_forward"]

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
	var schema_variant: Variant = data.get("schema_version", 1)
	schema_version = int(schema_variant) if schema_variant is int or schema_variant is float else 1
	id = str(data.get("id", ""))
	name = str(data.get("name", ""))
	club_id = str(data.get("club_id", ""))
	formation_id = str(data.get("formation_id", ""))
	var is_custom_variant: Variant = data.get("is_custom", false)
	is_custom = bool(is_custom_variant) if is_custom_variant is bool else false
	mentality = _int_field(data, "mentality", 3)
	passing_style = _int_field(data, "passing_style", 3)
	attacking_width = _int_field(data, "attacking_width", 3)
	pressing_intensity = _int_field(data, "pressing_intensity", 3)
	defensive_line = _int_field(data, "defensive_line", 3)
	compactness = _int_field(data, "compactness", 3)
	var ext_value: Variant = data.get("ext", {})
	ext = ext_value.duplicate(true) if ext_value is Dictionary else {}
	slots.clear()
	var slots_variant: Variant = data.get("slots", [])
	var slot_values: Array = slots_variant if slots_variant is Array else []
	for slot_value: Variant in slot_values:
		if slot_value is Dictionary:
			slots.append(TacticalSlotData.new().from_dict(slot_value))
	bench_player_ids.clear()
	var bench_variant: Variant = data.get("bench_player_ids", [])
	var bench_values: Array = bench_variant if bench_variant is Array else []
	for bench_id: Variant in bench_values:
		if bench_id is String:
			bench_player_ids.append(bench_id)
	return self


func _int_field(data: Dictionary, key: String, fallback: int) -> int:
	var value: Variant = data.get(key, fallback)
	return int(value) if value is int or value is float else fallback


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

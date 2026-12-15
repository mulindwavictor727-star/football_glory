class_name PlayerData
extends RefCounted

var schema_version: int = 1
var id: String = ""
var name: String = ""
var shirt_number: int = 1
var natural_position: String = ""
var secondary_positions: Array[String] = []
var outfield_attrs: OutfieldAttrsData = OutfieldAttrsData.new()
var gk_attrs: GoalkeeperAttrsData = GoalkeeperAttrsData.new()
var personality: PersonalityData = PersonalityData.new()
var ext: Dictionary = {}


func from_dict(data: Dictionary) -> PlayerData:
	var schema_variant: Variant = data.get("schema_version", 1)
	schema_version = int(schema_variant) if schema_variant is int or schema_variant is float else 1
	id = str(data.get("id", ""))
	name = str(data.get("name", ""))
	var shirt_variant: Variant = data.get("shirt_number", 1)
	shirt_number = int(shirt_variant) if shirt_variant is int or shirt_variant is float else 1
	natural_position = str(data.get("natural_position", ""))
	secondary_positions.clear()
	var positions_variant: Variant = data.get("secondary_positions", [])
	var position_values: Array = positions_variant if positions_variant is Array else []
	for position: Variant in position_values:
		if position is String:
			secondary_positions.append(position)
	var outfield_variant: Variant = data.get("outfield_attrs", {})
	outfield_attrs = OutfieldAttrsData.new().from_dict(
		outfield_variant if outfield_variant is Dictionary else {}
	)
	var gk_variant: Variant = data.get("gk_attrs", {})
	gk_attrs = GoalkeeperAttrsData.new().from_dict(gk_variant if gk_variant is Dictionary else {})
	var personality_variant: Variant = data.get("personality", {})
	personality = PersonalityData.new().from_dict(
		personality_variant if personality_variant is Dictionary else {}
	)
	var ext_value: Variant = data.get("ext", {})
	ext = ext_value.duplicate(true) if ext_value is Dictionary else {}
	return self


func to_dict() -> Dictionary:
	return {
		"schema_version": schema_version,
		"id": id,
		"name": name,
		"shirt_number": shirt_number,
		"natural_position": natural_position,
		"secondary_positions": secondary_positions.duplicate(),
		"outfield_attrs": outfield_attrs.to_dict(),
		"gk_attrs": gk_attrs.to_dict(),
		"personality": personality.to_dict(),
		"ext": ext.duplicate(true),
	}


func clone() -> PlayerData:
	var copied: PlayerData = PlayerData.new()
	copied.from_dict(to_dict())
	return copied

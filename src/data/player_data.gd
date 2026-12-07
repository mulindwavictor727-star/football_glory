class_name PlayerData
extends RefCounted

var schema_version: int = 1
var id: String = ""
var name: String = ""
var shirt_number: int = 1
var natural_position: String = ""
var secondary_positions: Array[String] = []
var outfield_attrs: OutfieldAttrsData = null
var gk_attrs: GoalkeeperAttrsData = null
var personality: PersonalityData = null
var ext: Dictionary = {}


func from_dict(data: Dictionary) -> PlayerData:
	schema_version = int(data.get("schema_version", 1))
	id = str(data.get("id", ""))
	name = str(data.get("name", ""))
	shirt_number = int(data.get("shirt_number", 1))
	natural_position = str(data.get("natural_position", ""))
	secondary_positions.clear()
	for position: Variant in data.get("secondary_positions", []):
		secondary_positions.append(str(position))
	outfield_attrs = OutfieldAttrsData.new().from_dict(data.get("outfield_attrs", {}))
	gk_attrs = GoalkeeperAttrsData.new().from_dict(data.get("gk_attrs", {}))
	personality = PersonalityData.new().from_dict(data.get("personality", {}))
	ext = data.get("ext", {}).duplicate(true)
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

class_name OutfieldAttrsData
extends RefCounted

var passing: int = 50
var shooting: int = 50
var dribbling: int = 50
var ball_control: int = 50
var tackling: int = 50
var positioning: int = 50
var vision: int = 50
var pace: int = 50
var stamina: int = 50
var strength: int = 50
var composure: int = 50


func from_dict(data: Dictionary) -> OutfieldAttrsData:
	passing = _int_field(data, "passing", 50)
	shooting = _int_field(data, "shooting", 50)
	dribbling = _int_field(data, "dribbling", 50)
	ball_control = _int_field(data, "ball_control", 50)
	tackling = _int_field(data, "tackling", 50)
	positioning = _int_field(data, "positioning", 50)
	vision = _int_field(data, "vision", 50)
	pace = _int_field(data, "pace", 50)
	stamina = _int_field(data, "stamina", 50)
	strength = _int_field(data, "strength", 50)
	composure = _int_field(data, "composure", 50)
	return self


func _int_field(data: Dictionary, key: String, fallback: int) -> int:
	var value: Variant = data.get(key, fallback)
	return int(value) if value is int or value is float else fallback


func to_dict() -> Dictionary:
	return {
		"passing": passing,
		"shooting": shooting,
		"dribbling": dribbling,
		"ball_control": ball_control,
		"tackling": tackling,
		"positioning": positioning,
		"vision": vision,
		"pace": pace,
		"stamina": stamina,
		"strength": strength,
		"composure": composure,
	}


func clone() -> OutfieldAttrsData:
	var copied: OutfieldAttrsData = OutfieldAttrsData.new()
	copied.from_dict(to_dict())
	return copied

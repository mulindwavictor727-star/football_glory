class_name PersonalityData
extends RefCounted

var creative: int = 50
var aggressive: int = 50
var cautious: int = 50
var team_oriented: int = 50
var determined: int = 50
var composed: int = 50
var tactical_awareness: int = 50


func from_dict(data: Dictionary) -> PersonalityData:
	creative = _int_field(data, "creative", 50)
	aggressive = _int_field(data, "aggressive", 50)
	cautious = _int_field(data, "cautious", 50)
	team_oriented = _int_field(data, "team_oriented", 50)
	determined = _int_field(data, "determined", 50)
	composed = _int_field(data, "composed", 50)
	tactical_awareness = _int_field(data, "tactical_awareness", 50)
	return self


func _int_field(data: Dictionary, key: String, fallback: int) -> int:
	var value: Variant = data.get(key, fallback)
	return int(value) if value is int or value is float else fallback


func to_dict() -> Dictionary:
	return {
		"creative": creative,
		"aggressive": aggressive,
		"cautious": cautious,
		"team_oriented": team_oriented,
		"determined": determined,
		"composed": composed,
		"tactical_awareness": tactical_awareness,
	}


func clone() -> PersonalityData:
	var copied: PersonalityData = PersonalityData.new()
	copied.from_dict(to_dict())
	return copied

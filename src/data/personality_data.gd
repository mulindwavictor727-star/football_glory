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
	creative = int(data.get("creative", 50))
	aggressive = int(data.get("aggressive", 50))
	cautious = int(data.get("cautious", 50))
	team_oriented = int(data.get("team_oriented", 50))
	determined = int(data.get("determined", 50))
	composed = int(data.get("composed", 50))
	tactical_awareness = int(data.get("tactical_awareness", 50))
	return self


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

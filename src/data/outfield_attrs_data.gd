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
	passing = int(data.get("passing", 50))
	shooting = int(data.get("shooting", 50))
	dribbling = int(data.get("dribbling", 50))
	ball_control = int(data.get("ball_control", 50))
	tackling = int(data.get("tackling", 50))
	positioning = int(data.get("positioning", 50))
	vision = int(data.get("vision", 50))
	pace = int(data.get("pace", 50))
	stamina = int(data.get("stamina", 50))
	strength = int(data.get("strength", 50))
	composure = int(data.get("composure", 50))
	return self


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

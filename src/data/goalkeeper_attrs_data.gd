class_name GoalkeeperAttrsData
extends RefCounted

var reflexes: int = 50
var handling: int = 50
var distribution: int = 50


func from_dict(data: Dictionary) -> GoalkeeperAttrsData:
	reflexes = int(data.get("reflexes", 50))
	handling = int(data.get("handling", 50))
	distribution = int(data.get("distribution", 50))
	return self


func to_dict() -> Dictionary:
	return {"reflexes": reflexes, "handling": handling, "distribution": distribution}


func clone() -> GoalkeeperAttrsData:
	var copied: GoalkeeperAttrsData = GoalkeeperAttrsData.new()
	copied.from_dict(to_dict())
	return copied

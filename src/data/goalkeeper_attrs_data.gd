class_name GoalkeeperAttrsData
extends RefCounted

var reflexes: int = 50
var handling: int = 50
var distribution: int = 50


func from_dict(data: Dictionary) -> GoalkeeperAttrsData:
	reflexes = _int_field(data, "reflexes", 50)
	handling = _int_field(data, "handling", 50)
	distribution = _int_field(data, "distribution", 50)
	return self


func _int_field(data: Dictionary, key: String, fallback: int) -> int:
	var value: Variant = data.get(key, fallback)
	return int(value) if value is int or value is float else fallback


func to_dict() -> Dictionary:
	return {"reflexes": reflexes, "handling": handling, "distribution": distribution}


func clone() -> GoalkeeperAttrsData:
	var copied: GoalkeeperAttrsData = GoalkeeperAttrsData.new()
	copied.from_dict(to_dict())
	return copied

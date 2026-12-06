class_name KitPaletteData
extends RefCounted

var primary_hex: String = "#000000"
var secondary_hex: String = "#FFFFFF"
var number_hex: String = "#FFFFFF"


func from_dict(data: Dictionary) -> KitPaletteData:
	primary_hex = str(data.get("primary_hex", "#000000"))
	secondary_hex = str(data.get("secondary_hex", "#FFFFFF"))
	number_hex = str(data.get("number_hex", "#FFFFFF"))
	return self


func to_dict() -> Dictionary:
	return {
		"primary_hex": primary_hex,
		"secondary_hex": secondary_hex,
		"number_hex": number_hex,
	}


func clone() -> KitPaletteData:
	var copied: KitPaletteData = KitPaletteData.new()
	copied.from_dict(to_dict())
	return copied

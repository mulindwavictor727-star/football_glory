class_name ClubData
extends RefCounted

var schema_version: int = 1
var id: String = ""
var name: String = ""
var short_name: String = ""
var style_tag: String = ""
var home_kit: KitPaletteData = null
var away_kit: KitPaletteData = null
var players: Array[PlayerData] = []
var default_setup_id: String = ""
var ext: Dictionary = {}


func from_dict(data: Dictionary) -> ClubData:
	schema_version = int(data.get("schema_version", 1))
	id = str(data.get("id", ""))
	name = str(data.get("name", ""))
	short_name = str(data.get("short_name", ""))
	style_tag = str(data.get("style_tag", ""))
	home_kit = KitPaletteData.new().from_dict(data.get("home_kit", {}))
	away_kit = KitPaletteData.new().from_dict(data.get("away_kit", {}))
	default_setup_id = str(data.get("default_setup_id", ""))
	ext = data.get("ext", {}).duplicate(true)
	players.clear()
	for player_value: Variant in data.get("players", []):
		if player_value is Dictionary:
			players.append(PlayerData.new().from_dict(player_value))
	return self


func to_dict() -> Dictionary:
	var player_values: Array[Dictionary] = []
	for player: PlayerData in players:
		player_values.append(player.to_dict())
	return {
		"schema_version": schema_version,
		"id": id,
		"name": name,
		"short_name": short_name,
		"style_tag": style_tag,
		"home_kit": home_kit.to_dict(),
		"away_kit": away_kit.to_dict(),
		"players": player_values,
		"default_setup_id": default_setup_id,
		"ext": ext.duplicate(true),
	}


func clone() -> ClubData:
	var copied: ClubData = ClubData.new()
	copied.from_dict(to_dict())
	return copied

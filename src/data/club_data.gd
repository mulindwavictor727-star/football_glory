class_name ClubData
extends RefCounted

var schema_version: int = 1
var id: String = ""
var name: String = ""
var short_name: String = ""
var style_tag: String = ""
var home_kit: KitPaletteData = KitPaletteData.new()
var away_kit: KitPaletteData = KitPaletteData.new()
var players: Array[PlayerData] = []
var default_setup_id: String = ""
var ext: Dictionary = {}


func from_dict(data: Dictionary) -> ClubData:
	var schema_variant: Variant = data.get("schema_version", 1)
	schema_version = int(schema_variant) if schema_variant is int or schema_variant is float else 1
	id = str(data.get("id", ""))
	name = str(data.get("name", ""))
	short_name = str(data.get("short_name", ""))
	style_tag = str(data.get("style_tag", ""))
	var home_kit_variant: Variant = data.get("home_kit", {})
	home_kit = KitPaletteData.new().from_dict(
		home_kit_variant if home_kit_variant is Dictionary else {}
	)
	var away_kit_variant: Variant = data.get("away_kit", {})
	away_kit = KitPaletteData.new().from_dict(
		away_kit_variant if away_kit_variant is Dictionary else {}
	)
	default_setup_id = str(data.get("default_setup_id", ""))
	var ext_value: Variant = data.get("ext", {})
	ext = ext_value.duplicate(true) if ext_value is Dictionary else {}
	players.clear()
	var players_variant: Variant = data.get("players", [])
	var player_values: Array = players_variant if players_variant is Array else []
	for player_value: Variant in player_values:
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

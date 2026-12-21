class_name SquadEntry
extends RefCounted

## Pure helpers for squad selection entries: the kind/index dictionaries
## used to identify lineup slots, bench players, and reserves across the
## squad list, tactics pitch, and slot inspector.


static func slot_entry(slot_index: int) -> Dictionary:
	return {"kind": "slot", "index": slot_index}


static func bench_entry(index: int) -> Dictionary:
	return {"kind": "bench", "index": index}


static func reserve_entry(player_id: String) -> Dictionary:
	return {"kind": "reserve", "player_id": player_id}


static func entry_key(entry: Dictionary) -> String:
	return (
		"%s:%s" % [str(entry.get("kind", "")), str(entry.get("index", entry.get("player_id", "")))]
	)


static func same_entry(first: Dictionary, second: Dictionary) -> bool:
	return entry_key(first) == entry_key(second)


static func entry_text(club: ClubData, slot: TacticalSlotData) -> String:
	var player: PlayerData = find_player(club, slot.player_id)
	var name_text: String = player.name if player != null else slot.player_id
	var number_text: String = "#%d " % player.shirt_number if player != null else ""
	return "%d %s %s%s" % [slot.slot_index + 1, slot.position_code, number_text, name_text]


static func player_text(club: ClubData, player_id: String) -> String:
	var player: PlayerData = find_player(club, player_id)
	if player == null:
		return player_id
	return "#%d %s" % [player.shirt_number, player.name]


static func find_player(club: ClubData, player_id: String) -> PlayerData:
	if club == null:
		return null
	for player: PlayerData in club.players:
		if player.id == player_id:
			return player
	return null

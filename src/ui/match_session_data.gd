class_name MatchSessionData
extends RefCounted

## Transient pre match session shared between SquadTacticsScreen and
## MatchScreen. Setups are deep clones so DataRegistry presets and
## SaveRepository files are never mutated by UI edits. Never persisted.

var home_club_id: String = ""
var away_club_id: String = ""
var home_setup: TacticalSetupData = null
var base_home_setup: TacticalSetupData = null
var away_setup: TacticalSetupData = null
var master_seed: int = 1
var seed_text: String = ""
var home_dirty: bool = false
var selected_slot_index: int = -1


func reset_base_home_setup() -> void:
	if base_home_setup != null:
		home_setup = base_home_setup.clone()
		home_dirty = false


func mark_home_dirty() -> void:
	home_dirty = true

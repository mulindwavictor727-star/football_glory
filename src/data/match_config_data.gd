class_name MatchConfigData
extends RefCounted

var match_id: String = ""
var master_seed: int = 1
var home_club_id: String = ""
var away_club_id: String = ""
var tuning_id: String = ""
var home_club: ClubData = null
var away_club: ClubData = null
var home_setup: TacticalSetupData = null
var away_setup: TacticalSetupData = null
var home_kit_resolved: KitPaletteData = null
var away_kit_resolved: KitPaletteData = null
var use_away_kit_for_away: bool = false
var tuning: MatchTuningData = null


func clone() -> MatchConfigData:
	var copied: MatchConfigData = MatchConfigData.new()
	copied.match_id = match_id
	copied.master_seed = master_seed
	copied.home_club_id = home_club_id
	copied.away_club_id = away_club_id
	copied.tuning_id = tuning_id
	copied.home_club = home_club.clone()
	copied.away_club = away_club.clone()
	copied.home_setup = home_setup.clone()
	copied.away_setup = away_setup.clone()
	copied.home_kit_resolved = home_kit_resolved.clone()
	copied.away_kit_resolved = away_kit_resolved.clone()
	copied.use_away_kit_for_away = use_away_kit_for_away
	copied.tuning = tuning.clone()
	return copied

class_name MatchConfigData
extends RefCounted

var match_id: String = ""
var master_seed: int = 1
var home_club_id: String = ""
var away_club_id: String = ""
var tuning_id: String = ""
var home_club: ClubData = ClubData.new()
var away_club: ClubData = ClubData.new()
var home_setup: TacticalSetupData = TacticalSetupData.new()
var away_setup: TacticalSetupData = TacticalSetupData.new()
var home_formation: FormationData = FormationData.new()
var away_formation: FormationData = FormationData.new()
var home_kit_resolved: KitPaletteData = KitPaletteData.new()
var away_kit_resolved: KitPaletteData = KitPaletteData.new()
var use_away_kit_for_away: bool = false
var tuning: MatchTuningData = MatchTuningData.new()


func clone() -> MatchConfigData:
	var copied: MatchConfigData = MatchConfigData.new()
	copied.match_id = match_id
	copied.master_seed = master_seed
	copied.home_club_id = home_club_id
	copied.away_club_id = away_club_id
	copied.tuning_id = tuning_id
	copied.home_club = home_club.clone() if home_club != null else ClubData.new()
	copied.away_club = away_club.clone() if away_club != null else ClubData.new()
	copied.home_setup = home_setup.clone() if home_setup != null else TacticalSetupData.new()
	copied.away_setup = away_setup.clone() if away_setup != null else TacticalSetupData.new()
	copied.home_formation = (
		home_formation.clone() if home_formation != null else FormationData.new()
	)
	copied.away_formation = (
		away_formation.clone() if away_formation != null else FormationData.new()
	)
	copied.home_kit_resolved = (
		home_kit_resolved.clone() if home_kit_resolved != null else KitPaletteData.new()
	)
	copied.away_kit_resolved = (
		away_kit_resolved.clone() if away_kit_resolved != null else KitPaletteData.new()
	)
	copied.use_away_kit_for_away = use_away_kit_for_away
	copied.tuning = tuning.clone() if tuning != null else MatchTuningData.new()
	return copied

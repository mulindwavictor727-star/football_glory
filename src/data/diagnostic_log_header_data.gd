class_name DiagnosticLogHeaderData
extends RefCounted

## Reproducibility header written as line 1 of an exported diagnostic JSONL file.

const SCHEMA_VERSION: int = 1

var schema_version: int = SCHEMA_VERSION
var match_id: String = ""
var master_seed: int = 0
var home_club_id: String = ""
var away_club_id: String = ""
var kickoff_home_formation_id: String = ""
var kickoff_away_formation_id: String = ""
var home_formation_id: String = ""
var away_formation_id: String = ""
var tuning_version: String = ""
var exported_utc: String = ""
var dropped_count: int = 0
var total_captured: int = 0


func to_dict() -> Dictionary:
	return {
		"schema_version": schema_version,
		"match_id": match_id,
		"master_seed": master_seed,
		"home_club_id": home_club_id,
		"away_club_id": away_club_id,
		"kickoff_home_formation_id": kickoff_home_formation_id,
		"kickoff_away_formation_id": kickoff_away_formation_id,
		"home_formation_id": home_formation_id,
		"away_formation_id": away_formation_id,
		"tuning_version": tuning_version,
		"exported_utc": exported_utc,
		"dropped_count": dropped_count,
		"total_captured": total_captured,
	}

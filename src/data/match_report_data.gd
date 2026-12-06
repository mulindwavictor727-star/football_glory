class_name MatchReportData
extends RefCounted

var schema_version: int = 1
var match_id: String = ""
var played_at_utc: String = ""
var master_seed: int = 1
var home_club_id: String = ""
var away_club_id: String = ""
var home_score: int = 0
var away_score: int = 0
var home_stats: TeamMatchStatsData = null
var away_stats: TeamMatchStatsData = null
var player_ratings: Array[PlayerMatchSummaryData] = []
var key_events: Array[MatchEventData] = []
var ext: Dictionary = {}


func to_dict() -> Dictionary:
	var rating_values: Array[Dictionary] = []
	for rating: PlayerMatchSummaryData in player_ratings:
		rating_values.append(rating.to_dict())
	var event_values: Array[Dictionary] = []
	for event: MatchEventData in key_events:
		event_values.append(event.to_dict())
	return {
		"schema_version": schema_version,
		"match_id": match_id,
		"played_at_utc": played_at_utc,
		"master_seed": master_seed,
		"home_club_id": home_club_id,
		"away_club_id": away_club_id,
		"home_score": home_score,
		"away_score": away_score,
		"home_stats": home_stats.to_dict(),
		"away_stats": away_stats.to_dict(),
		"player_ratings": rating_values,
		"key_events": event_values,
		"ext": ext.duplicate(true),
	}


func from_dict(data: Dictionary) -> MatchReportData:
	schema_version = int(data.get("schema_version", 1))
	match_id = str(data.get("match_id", ""))
	played_at_utc = str(data.get("played_at_utc", ""))
	master_seed = int(data.get("master_seed", 1))
	home_club_id = str(data.get("home_club_id", ""))
	away_club_id = str(data.get("away_club_id", ""))
	home_score = int(data.get("home_score", 0))
	away_score = int(data.get("away_score", 0))
	home_stats = TeamMatchStatsData.new().from_dict(data.get("home_stats", {}))
	away_stats = TeamMatchStatsData.new().from_dict(data.get("away_stats", {}))
	player_ratings.clear()
	for rating_value: Variant in data.get("player_ratings", []):
		if rating_value is Dictionary:
			player_ratings.append(PlayerMatchSummaryData.new().from_dict(rating_value))
	key_events.clear()
	for event_value: Variant in data.get("key_events", []):
		if event_value is Dictionary:
			key_events.append(MatchEventData.new().from_dict(event_value))
	ext = data.get("ext", {}).duplicate(true)
	return self

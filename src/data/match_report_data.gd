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
var home_stats: TeamMatchStatsData = TeamMatchStatsData.new()
var away_stats: TeamMatchStatsData = TeamMatchStatsData.new()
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
	var schema_variant: Variant = data.get("schema_version", 1)
	schema_version = int(schema_variant) if schema_variant is int or schema_variant is float else 1
	match_id = str(data.get("match_id", ""))
	played_at_utc = str(data.get("played_at_utc", ""))
	var seed_variant: Variant = data.get("master_seed", 1)
	master_seed = int(seed_variant) if seed_variant is int or seed_variant is float else 1
	home_club_id = str(data.get("home_club_id", ""))
	away_club_id = str(data.get("away_club_id", ""))
	var home_variant: Variant = data.get("home_score", 0)
	home_score = int(home_variant) if home_variant is int or home_variant is float else 0
	var away_variant: Variant = data.get("away_score", 0)
	away_score = int(away_variant) if away_variant is int or away_variant is float else 0
	var home_stats_value: Variant = data.get("home_stats", {})
	home_stats = TeamMatchStatsData.new().from_dict(
		home_stats_value if home_stats_value is Dictionary else {}
	)
	var away_stats_value: Variant = data.get("away_stats", {})
	away_stats = TeamMatchStatsData.new().from_dict(
		away_stats_value if away_stats_value is Dictionary else {}
	)
	player_ratings.clear()
	var ratings_variant: Variant = data.get("player_ratings", [])
	var rating_values: Array = ratings_variant if ratings_variant is Array else []
	for rating_value: Variant in rating_values:
		if rating_value is Dictionary:
			player_ratings.append(PlayerMatchSummaryData.new().from_dict(rating_value))
	key_events.clear()
	var events_variant: Variant = data.get("key_events", [])
	var event_values: Array = events_variant if events_variant is Array else []
	for event_value: Variant in event_values:
		if event_value is Dictionary:
			key_events.append(MatchEventData.new().from_dict(event_value))
	var ext_value: Variant = data.get("ext", {})
	ext = ext_value.duplicate(true) if ext_value is Dictionary else {}
	return self


func clone() -> MatchReportData:
	var copied: MatchReportData = MatchReportData.new()
	copied.from_dict(to_dict())
	return copied

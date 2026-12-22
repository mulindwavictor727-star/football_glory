class_name MatchStatsTracker
extends RefCounted

## Tracks per player match statistics, live ratings, key events, and
## builds MatchReportData snapshots for headless and UI consumers.

const KEY_EVENT_TYPES: Array[String] = ["goal", "substitution", "half_time", "full_time"]

var _summaries_by_id: Dictionary = {}
var _goals_conceded_gk: Dictionary = {}
var _last_passer_id: String = ""
var _last_passer_team_id: String = ""
var _key_events: Array[MatchEventData] = []


func initialize(state: MatchStateData) -> void:
	_summaries_by_id.clear()
	_goals_conceded_gk.clear()
	_last_passer_id = ""
	_last_passer_team_id = ""
	_key_events.clear()
	if state == null:
		return
	state.player_summaries.clear()
	for player: PlayerMatchData in state.players:
		_ensure_summary(player.player_id, player.team_id, state)


func record_substitution(in_player_id: String, team_id: String, state: MatchStateData) -> void:
	if state == null or in_player_id.is_empty():
		return
	_ensure_summary(in_player_id, team_id, state)


func record_pass_attempt(passer_id: String) -> void:
	var summary: PlayerMatchSummaryData = _summaries_by_id.get(passer_id)
	if summary != null:
		summary.passes_attempted += 1


func record_pass_completed(passer_id: String, receiver_id: String, team_id: String) -> void:
	if passer_id.is_empty() or receiver_id.is_empty() or receiver_id == passer_id:
		return
	var summary: PlayerMatchSummaryData = _summaries_by_id.get(passer_id)
	if summary != null:
		summary.passes_completed += 1
	_last_passer_id = passer_id
	_last_passer_team_id = team_id


func clear_assist_chain() -> void:
	_last_passer_id = ""
	_last_passer_team_id = ""


func get_last_passer_team_id() -> String:
	return _last_passer_team_id


func record_shot(shooter_id: String, on_target: bool) -> void:
	var summary: PlayerMatchSummaryData = _summaries_by_id.get(shooter_id)
	if summary == null:
		return
	summary.shots += 1
	if on_target:
		summary.shots_on_target += 1


func record_tackle(tackler_id: String) -> void:
	var summary: PlayerMatchSummaryData = _summaries_by_id.get(tackler_id)
	if summary != null:
		summary.tackles += 1
	clear_assist_chain()


func record_save(gk_id: String) -> void:
	var summary: PlayerMatchSummaryData = _summaries_by_id.get(gk_id)
	if summary != null:
		summary.saves += 1
	clear_assist_chain()


func record_goal(
	scoring_team_id: String, scorer_id: String, players: Array[PlayerMatchData]
) -> void:
	var scorer_summary: PlayerMatchSummaryData = _summaries_by_id.get(scorer_id)
	if scorer_summary != null:
		scorer_summary.goals += 1
	if (
		not _last_passer_id.is_empty()
		and _last_passer_team_id == scoring_team_id
		and _last_passer_id != scorer_id
	):
		var assister_summary: PlayerMatchSummaryData = _summaries_by_id.get(_last_passer_id)
		if assister_summary != null:
			assister_summary.assists += 1
	for player: PlayerMatchData in players:
		if player.team_id != scoring_team_id and player.role_group == "GK":
			_goals_conceded_gk[player.player_id] = (
				int(_goals_conceded_gk.get(player.player_id, 0)) + 1
			)
			break
	clear_assist_chain()


func accumulate_minutes(
	state: MatchStateData, half_duration_sec: float, delta_seconds: float
) -> void:
	if state == null or half_duration_sec <= 0.0 or delta_seconds <= 0.0:
		return
	if state.phase not in ["first_half", "second_half", "throw_in", "corner", "goal_kick"]:
		return
	var mins: float = (delta_seconds / (half_duration_sec * 2.0)) * 90.0
	for player: PlayerMatchData in state.players:
		var summary: PlayerMatchSummaryData = _summaries_by_id.get(player.player_id)
		if summary != null:
			summary.minutes_played += mins


func update_ratings(state: MatchStateData) -> void:
	if state == null:
		return
	for summary: PlayerMatchSummaryData in state.player_summaries:
		var conceded: int = int(_goals_conceded_gk.get(summary.player_id, 0))
		var raw: float = (
			6.0
			+ 1.0 * float(summary.goals)
			+ 0.6 * float(summary.assists)
			+ 0.25 * float(summary.shots_on_target)
			+ 0.04 * float(summary.passes_completed)
			+ 0.15 * float(summary.tackles)
			+ 0.35 * float(summary.saves)
			- 0.30 * float(conceded)
		)
		summary.rating = snappedf(clampf(raw, 1.0, 10.0), 0.1)


func record_events(events: Array[MatchEventData]) -> void:
	for event: MatchEventData in events:
		if event != null and event.event_type in KEY_EVENT_TYPES:
			var copy: MatchEventData = MatchEventData.new()
			copy.from_dict(event.to_dict())
			_key_events.append(copy)


func build_match_report(state: MatchStateData, config: MatchConfigData) -> MatchReportData:
	var report: MatchReportData = MatchReportData.new()
	if state == null or config == null:
		return report
	update_ratings(state)
	report.match_id = state.match_id
	report.played_at_utc = ""
	report.master_seed = config.master_seed
	report.home_club_id = config.home_club_id
	report.away_club_id = config.away_club_id
	report.home_score = state.home_score
	report.away_score = state.away_score
	if state.home_stats != null:
		report.home_stats = TeamMatchStatsData.new().from_dict(state.home_stats.to_dict())
	if state.away_stats != null:
		report.away_stats = TeamMatchStatsData.new().from_dict(state.away_stats.to_dict())
	for summary: PlayerMatchSummaryData in state.player_summaries:
		if summary.minutes_played > 0.0:
			var copy: PlayerMatchSummaryData = PlayerMatchSummaryData.new()
			copy.from_dict(summary.to_dict())
			report.player_ratings.append(copy)
	for event: MatchEventData in _key_events:
		var ev_copy: MatchEventData = MatchEventData.new()
		ev_copy.from_dict(event.to_dict())
		report.key_events.append(ev_copy)
	return report


func _ensure_summary(player_id: String, team_id: String, state: MatchStateData) -> void:
	if _summaries_by_id.has(player_id):
		return
	var summary: PlayerMatchSummaryData = PlayerMatchSummaryData.new()
	summary.player_id = player_id
	summary.team_id = team_id
	summary.rating = 6.0
	_summaries_by_id[player_id] = summary
	state.player_summaries.append(summary)

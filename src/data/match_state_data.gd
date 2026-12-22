class_name MatchStateData
extends RefCounted

var match_id: String = ""
var tick_index: int = 0
var phase: String = "pre_kickoff"
var clock_seconds: float = 0.0
var home_score: int = 0
var away_score: int = 0
var possession_team_id: String = ""
var subs_used_home: int = 0
var subs_used_away: int = 0
var ball: BallSnapshotData = null
var players: Array[PlayerMatchData] = []
var home_stats: TeamMatchStatsData = null
var away_stats: TeamMatchStatsData = null
var ext: Dictionary = {}
var half_number: int = 1
var set_piece: SetPieceStateData = null
var pending_subs: Array[SubstitutionCommand] = []
var player_summaries: Array[PlayerMatchSummaryData] = []

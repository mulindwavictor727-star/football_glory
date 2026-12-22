class_name HighlightClipData
extends RefCounted

var clip_id: int = 0
var event_type: String = "goal"
var team_id: String = ""
var scorer_player_id: String = ""
var scorer_name: String = ""
var home_score: int = 0
var away_score: int = 0
var half_number: int = 1
var match_minute: int = 0
var trigger_tick_index: int = 0
var frames: Array[HighlightFrameData] = []

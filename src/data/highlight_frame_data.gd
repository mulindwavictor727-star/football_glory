class_name HighlightFrameData
extends RefCounted

var tick_index: int = 0
var half_number: int = 1
var clock_seconds: float = 0.0
var home_score: int = 0
var away_score: int = 0
var phase: String = "first_half"
var ball_position: Vector2 = Vector2.ZERO
var ball_velocity: Vector2 = Vector2.ZERO
var ball_owner_player_id: String = ""
var ball_kick_cooldown_ticks: int = 0
var players: Array[HighlightPlayerFrameData] = []


static func from_match_state(state: MatchStateData) -> HighlightFrameData:
	var frame: HighlightFrameData = HighlightFrameData.new()
	if state == null:
		return frame
	frame.tick_index = state.tick_index
	frame.half_number = state.half_number
	frame.clock_seconds = state.clock_seconds
	frame.home_score = state.home_score
	frame.away_score = state.away_score
	frame.phase = state.phase
	if state.ball != null:
		frame.ball_position = state.ball.position
		frame.ball_velocity = state.ball.velocity
		frame.ball_owner_player_id = state.ball.owner_player_id
		frame.ball_kick_cooldown_ticks = state.ball.kick_cooldown_ticks
	for player: PlayerMatchData in state.players:
		if player != null:
			frame.players.append(HighlightPlayerFrameData.from_player_match_data(player))
	return frame


func to_match_state_data(match_id: String = "") -> MatchStateData:
	var state: MatchStateData = MatchStateData.new()
	state.match_id = match_id
	state.tick_index = tick_index
	state.half_number = half_number
	state.clock_seconds = clock_seconds
	state.home_score = home_score
	state.away_score = away_score
	state.phase = phase
	var ball: BallSnapshotData = BallSnapshotData.new()
	ball.position = ball_position
	ball.velocity = ball_velocity
	ball.owner_player_id = ball_owner_player_id
	ball.kick_cooldown_ticks = ball_kick_cooldown_ticks
	state.ball = ball
	for player_frame: HighlightPlayerFrameData in players:
		if player_frame != null:
			state.players.append(player_frame.to_player_match_data())
	return state

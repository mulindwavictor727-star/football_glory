class_name HighlightPlayerFrameData
extends RefCounted

var player_id: String = ""
var team_id: String = ""
var position: Vector2 = Vector2.ZERO
var facing_dir: Vector2 = Vector2.UP
var shirt_number: int = 1
var role_group: String = ""
var state: String = "recover"
var stamina: float = 100.0


static func from_player_match_data(player: PlayerMatchData) -> HighlightPlayerFrameData:
	var frame: HighlightPlayerFrameData = HighlightPlayerFrameData.new()
	if player == null:
		return frame
	frame.player_id = player.player_id
	frame.team_id = player.team_id
	frame.position = player.position
	frame.facing_dir = player.facing_dir
	frame.shirt_number = player.shirt_number
	frame.role_group = player.role_group
	frame.state = player.state
	frame.stamina = player.stamina
	return frame


func to_player_match_data() -> PlayerMatchData:
	var player: PlayerMatchData = PlayerMatchData.new()
	player.player_id = player_id
	player.team_id = team_id
	player.position = position
	player.facing_dir = facing_dir
	player.shirt_number = shirt_number
	player.role_group = role_group
	player.state = state
	player.stamina = stamina
	return player

class_name SetPieceStateData
extends RefCounted

var active: bool = false
var restart_type: String = ""
var team_id: String = ""
var taker_player_id: String = ""
var spot_pos: Vector2 = Vector2.ZERO
var setup_elapsed_sec: float = 0.0
var ready_elapsed_sec: float = 0.0
var substate: String = ""


func clone() -> SetPieceStateData:
	var copied: SetPieceStateData = SetPieceStateData.new()
	copied.active = active
	copied.restart_type = restart_type
	copied.team_id = team_id
	copied.taker_player_id = taker_player_id
	copied.spot_pos = spot_pos
	copied.setup_elapsed_sec = setup_elapsed_sec
	copied.ready_elapsed_sec = ready_elapsed_sec
	copied.substate = substate
	return copied


func reset() -> void:
	active = false
	restart_type = ""
	team_id = ""
	taker_player_id = ""
	spot_pos = Vector2.ZERO
	setup_elapsed_sec = 0.0
	ready_elapsed_sec = 0.0
	substate = ""

class_name AiDebugSnapshotData
extends RefCounted

## Read only debug snapshot captured once per 10 Hz AI tick when capture is enabled.

var tick_index: int = 0
var ai_tick_index: int = 0
var clock_seconds: float = 0.0
var half_number: int = 1
var phase: String = ""
var players: Array[PlayerAiDebugData] = []
var teams: Array[TeamTacticsDebugData] = []


func to_dict() -> Dictionary:
	var serialized_players: Array[Dictionary] = []
	for player: PlayerAiDebugData in players:
		if player != null:
			serialized_players.append(player.to_dict())
	var serialized_teams: Array[Dictionary] = []
	for team: TeamTacticsDebugData in teams:
		if team != null:
			serialized_teams.append(team.to_dict())
	return {
		"tick_index": tick_index,
		"ai_tick_index": ai_tick_index,
		"clock_seconds": clock_seconds,
		"half_number": half_number,
		"phase": phase,
		"players": serialized_players,
		"teams": serialized_teams,
	}

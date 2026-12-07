class_name SubstitutionCommand
extends RefCounted

var team_id: String = ""
var out_player_id: String = ""
var in_player_id: String = ""


func validate(state: MatchStateData, tuning: MatchTuningData) -> Array[String]:
	var errors: Array[String] = []
	var subs_used: int = state.subs_used_home if team_id == "home" else state.subs_used_away
	if subs_used >= tuning.max_substitutions:
		errors.append("maximum substitutions reached")
	if out_player_id.is_empty() or in_player_id.is_empty():
		errors.append("substitution player ids are required")
	if out_player_id == in_player_id:
		errors.append("substitution player ids must differ")
	return errors

class_name SubstitutionCommand
extends RefCounted

var team_id: String = ""
var out_player_id: String = ""
var in_player_id: String = ""


func validate(
	state: MatchStateData,
	setup: TacticalSetupData,
	tuning: MatchTuningData,
	substitution_history: Array[String] = []
) -> Array[String]:
	var errors: Array[String] = []
	if state == null:
		errors.append("substitution requires match state")
		return errors
	if setup == null:
		errors.append("substitution requires tactical setup")
		return errors
	if tuning == null:
		errors.append("substitution requires match tuning")
		return errors
	if team_id != "home" and team_id != "away":
		errors.append("substitution team id must be home or away")
		return errors
	var subs_used: int = state.subs_used_home if team_id == "home" else state.subs_used_away
	if subs_used >= tuning.max_substitutions:
		errors.append("maximum substitutions reached")
	if out_player_id.is_empty() or in_player_id.is_empty():
		errors.append("substitution player ids are required")
		return errors
	if out_player_id == in_player_id:
		errors.append("substitution player ids must differ")
	var starter_ids: Dictionary = {}
	for slot: TacticalSlotData in setup.slots:
		starter_ids[slot.player_id] = true
	if not starter_ids.has(out_player_id):
		errors.append("substitution out player is not a current starter")
	if not setup.bench_player_ids.has(in_player_id):
		errors.append("substitution in player is not an eligible bench player")
	if substitution_history.has(in_player_id):
		errors.append("substitution in player has already been substituted")
	return errors

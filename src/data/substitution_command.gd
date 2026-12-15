class_name SubstitutionCommand
extends RefCounted

var team_id: String = ""
var out_player_id: String = ""
var in_player_id: String = ""


func validate(
	state: MatchStateData,
	setup: TacticalSetupData,
	tuning: MatchTuningData,
	active_lineup: Array[String] = [],
	substitution_history: Array[SubstitutionCommand] = []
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

	var on_pitch: Dictionary = {}
	if active_lineup.is_empty():
		for slot: TacticalSlotData in setup.slots:
			on_pitch[slot.player_id] = true
	else:
		for player_id: String in active_lineup:
			on_pitch[player_id] = true

	var subbed_off: Dictionary = {}
	var subbed_in: Dictionary = {}
	for past_sub: SubstitutionCommand in substitution_history:
		if past_sub == null or past_sub.team_id != team_id:
			continue
		if not past_sub.out_player_id.is_empty():
			subbed_off[past_sub.out_player_id] = true
		if not past_sub.in_player_id.is_empty():
			subbed_in[past_sub.in_player_id] = true

	if not on_pitch.has(out_player_id) or subbed_off.has(out_player_id):
		errors.append("substitution out player is not on the pitch")
	if subbed_in.has(in_player_id) or on_pitch.has(in_player_id):
		errors.append("substitution in player is not an unused substitute")
	elif not setup.bench_player_ids.has(in_player_id):
		errors.append("substitution in player is not an eligible bench player")
	return errors

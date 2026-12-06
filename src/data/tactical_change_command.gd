class_name TacticalChangeCommand
extends RefCounted

var team_id: String = ""
var new_setup: TacticalSetupData = null


func validate(_state: Variant, setup: TacticalSetupData, tuning: MatchTuningData) -> Array[String]:
	var errors: Array[String] = []
	if setup.slots.size() != 11:
		errors.append("tactical change must contain exactly 11 slots")
	if setup.bench_player_ids.size() > tuning.max_bench_size:
		errors.append("tactical change exceeds maximum bench size")
	if new_setup == null:
		errors.append("tactical change has no new setup")
	elif new_setup.slots.size() != 11:
		errors.append("new setup must contain exactly 11 slots")
	return errors

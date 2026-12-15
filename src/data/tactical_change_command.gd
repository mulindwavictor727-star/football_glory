class_name TacticalChangeCommand
extends RefCounted

var team_id: String = ""
var new_setup: TacticalSetupData = null


func validate(_state: Variant, setup: TacticalSetupData, tuning: MatchTuningData) -> Array[String]:
	var errors: Array[String] = []
	if setup == null:
		errors.append("tactical change requires active setup")
		return errors
	if tuning == null:
		errors.append("tactical change requires match tuning")
		return errors
	if setup.slots.size() != 11:
		errors.append("tactical change must contain exactly 11 slots")
	if setup.bench_player_ids.size() > tuning.max_bench_size:
		errors.append("tactical change exceeds maximum bench size")
	if not team_id.is_empty() and team_id != "home" and team_id != "away":
		errors.append("tactical change team id must be home or away")
	if new_setup == null:
		errors.append("tactical change has no new setup")
		return errors
	if new_setup.slots.size() != 11:
		errors.append("new setup must contain exactly 11 slots")
	if new_setup.club_id != setup.club_id:
		errors.append("tactical change must preserve club id")
	if new_setup.bench_player_ids.size() > tuning.max_bench_size:
		errors.append("new setup exceeds maximum bench size")
	var sliders: Array[int] = [
		new_setup.mentality,
		new_setup.passing_style,
		new_setup.attacking_width,
		new_setup.pressing_intensity,
		new_setup.defensive_line,
		new_setup.compactness,
	]
	for slider: int in sliders:
		if slider < 1 or slider > 5:
			errors.append("tactical change has out of range tactical slider")
			break
	var active_starters: Dictionary = {}
	for slot: TacticalSlotData in setup.slots:
		active_starters[slot.player_id] = true
	var new_starters: Dictionary = {}
	var new_slot_indexes: Dictionary = {}
	var has_gk_zero: bool = false
	for slot: TacticalSlotData in new_setup.slots:
		if new_starters.has(slot.player_id):
			errors.append("new setup contains duplicate starter")
		new_starters[slot.player_id] = true
		if new_slot_indexes.has(slot.slot_index):
			errors.append("new setup has duplicate slot index")
		new_slot_indexes[slot.slot_index] = true
		if slot.slot_index < 0 or slot.slot_index > 10:
			errors.append("new setup has invalid slot index")
		if slot.slot_index == 0 and slot.position_code == "GK":
			has_gk_zero = true
		if slot.has_custom_anchor:
			if not is_finite(slot.custom_anchor.x) or not is_finite(slot.custom_anchor.y):
				errors.append("new setup has invalid custom anchor")
			elif (
				slot.custom_anchor.x < 0.0
				or slot.custom_anchor.x > 1.0
				or slot.custom_anchor.y < 0.0
				or slot.custom_anchor.y > 1.0
			):
				errors.append("new setup has invalid custom anchor")
	if new_setup.slots.size() == 11 and not has_gk_zero:
		errors.append("new setup slot 0 must be GK")
	var active_bench: Dictionary = {}
	for bench_id: String in setup.bench_player_ids:
		active_bench[bench_id] = true
	var new_bench: Dictionary = {}
	for bench_id: String in new_setup.bench_player_ids:
		if new_bench.has(bench_id):
			errors.append("new setup contains duplicate bench player")
		if new_starters.has(bench_id):
			errors.append("new setup bench player overlaps starter")
		new_bench[bench_id] = true
	for bench_id: Variant in active_bench:
		if not new_bench.has(bench_id):
			errors.append("tactical change removes bench player %s" % bench_id)
	for bench_id: Variant in new_bench:
		if not active_bench.has(bench_id):
			errors.append("tactical change adds bench player %s" % bench_id)
	for player_id: Variant in active_starters:
		if not new_starters.has(player_id):
			errors.append("tactical change changes active player %s" % player_id)
	for player_id: Variant in new_starters:
		if not active_starters.has(player_id):
			errors.append("tactical change adds player %s without substitution" % player_id)
	return errors

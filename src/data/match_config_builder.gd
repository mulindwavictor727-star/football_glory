class_name MatchConfigBuilder
extends RefCounted

static var _match_id_serial: int = 0


func build(
	home_club: ClubData,
	home_setup: TacticalSetupData,
	away_club: ClubData,
	away_setup: TacticalSetupData,
	tuning: MatchTuningData,
	seed: int
) -> MatchConfigResultData:
	var result: MatchConfigResultData = MatchConfigResultData.new()
	if (
		home_club == null
		or home_setup == null
		or away_club == null
		or away_setup == null
		or tuning == null
	):
		result.errors = ["match config build received null input"]
		return result
	var errors: Array[String] = _validate_lineup(home_club, home_setup)
	errors.append_array(_validate_lineup(away_club, away_setup))
	if home_club.id == away_club.id:
		errors.append("match config cannot use the same club twice")
	var home_player_ids: Dictionary = {}
	for player: PlayerData in home_club.players:
		home_player_ids[player.id] = true
	for player: PlayerData in away_club.players:
		if home_player_ids.has(player.id):
			errors.append("match config contains shared player id %s" % player.id)
	if not errors.is_empty():
		result.errors = errors
		return result

	var config: MatchConfigData = MatchConfigData.new()
	config.match_id = _generate_match_id(home_club.id, away_club.id)
	config.master_seed = seed
	config.home_club_id = home_club.id
	config.away_club_id = away_club.id
	config.tuning_id = tuning.id
	config.home_club = home_club.clone()
	config.away_club = away_club.clone()
	config.home_setup = home_setup.clone()
	config.away_setup = away_setup.clone()
	config.tuning = tuning.clone()
	config.home_kit_resolved = home_club.home_kit.clone()
	config.away_kit_resolved = away_club.home_kit.clone()
	config.use_away_kit_for_away = _kit_clash(
		home_club.home_kit, away_club.home_kit, tuning.kit_clash_distance
	)
	if config.use_away_kit_for_away:
		config.away_kit_resolved = away_club.away_kit.clone()
	result.config = config
	return result


func _validate_lineup(club: ClubData, setup: TacticalSetupData) -> Array[String]:
	var errors: Array[String] = []
	if club == null:
		errors.append("match lineup club is null")
		return errors
	if setup == null:
		errors.append("match lineup setup is null")
		return errors
	if setup.club_id != club.id:
		errors.append("setup club id does not match club")
	if setup.slots.size() != 11:
		errors.append("match lineup must contain exactly 11 starters")
	var roster_ids: Dictionary = {}
	for player: PlayerData in club.players:
		roster_ids[player.id] = true
	var slot_indexes: Dictionary = {}
	var ids: Dictionary = {}
	for slot: TacticalSlotData in setup.slots:
		if slot.slot_index < 0 or slot.slot_index > 10:
			errors.append("match lineup has invalid slot index")
		if slot_indexes.has(slot.slot_index):
			errors.append("match lineup has duplicate slot index %d" % slot.slot_index)
		slot_indexes[slot.slot_index] = true
		if slot.has_custom_anchor:
			if not is_finite(slot.custom_anchor.x) or not is_finite(slot.custom_anchor.y):
				errors.append("match lineup has invalid custom anchor")
			elif (
				slot.custom_anchor.x < 0.0
				or slot.custom_anchor.x > 1.0
				or slot.custom_anchor.y < 0.0
				or slot.custom_anchor.y > 1.0
			):
				errors.append("match lineup has invalid custom anchor")
		if ids.has(slot.player_id):
			errors.append("match lineup contains duplicate starter %s" % slot.player_id)
		ids[slot.player_id] = true
	var bench_ids: Dictionary = {}
	for bench_id: String in setup.bench_player_ids:
		if bench_ids.has(bench_id):
			errors.append("match lineup contains duplicate bench player %s" % bench_id)
		if ids.has(bench_id):
			errors.append("match lineup bench player overlaps starter %s" % bench_id)
		if not roster_ids.has(bench_id):
			errors.append("match lineup contains non roster bench player %s" % bench_id)
		bench_ids[bench_id] = true
	if setup.bench_player_ids.size() > 7:
		errors.append("match lineup has more than 7 bench players")
	for player_id: Variant in ids:
		if not roster_ids.has(player_id):
			errors.append("match lineup contains non roster player %s" % player_id)
	return errors


static func _generate_match_id(home_club_id: String, away_club_id: String) -> String:
	_match_id_serial += 1
	var base: String = (
		"match_%s_%s" % [_slug_component(home_club_id), _slug_component(away_club_id)]
	)
	var suffix: String = (
		"_%d_%d" % [int(Time.get_unix_time_from_system() * 1000.0), _match_id_serial]
	)
	var max_base_len: int = 64 - suffix.length()
	if base.length() > max_base_len:
		base = base.substr(0, maxi(1, max_base_len))
	return base + suffix


static func _slug_component(value: String) -> String:
	var regex: RegEx = RegEx.new()
	regex.compile("[^a-z0-9_-]")
	return regex.sub(value.to_lower(), "_")


func _kit_clash(home_kit: KitPaletteData, away_kit: KitPaletteData, clash_distance: float) -> bool:
	if home_kit == null or away_kit == null:
		return false
	var home_rgb: Array[int] = _hex_rgb(home_kit.primary_hex)
	var away_rgb: Array[int] = _hex_rgb(away_kit.primary_hex)
	var dr: float = float(home_rgb[0] - away_rgb[0]) / 255.0
	var dg: float = float(home_rgb[1] - away_rgb[1]) / 255.0
	var db: float = float(home_rgb[2] - away_rgb[2]) / 255.0
	var distance: float = sqrt(dr * dr + dg * dg + db * db)
	return distance < clash_distance


func _hex_rgb(hex_value: String) -> Array[int]:
	var clean: String = hex_value.trim_prefix("#")
	if clean.length() != 6:
		return [0, 0, 0]
	var regex: RegEx = RegEx.new()
	regex.compile("^[0-9A-Fa-f]{6}$")
	if regex.search(clean) == null:
		return [0, 0, 0]
	return [
		("0x" + clean.substr(0, 2)).hex_to_int(),
		("0x" + clean.substr(2, 2)).hex_to_int(),
		("0x" + clean.substr(4, 2)).hex_to_int(),
	]

class_name MatchConfigBuilder
extends RefCounted


func build(
	home_club: ClubData,
	home_setup: TacticalSetupData,
	away_club: ClubData,
	away_setup: TacticalSetupData,
	tuning: MatchTuningData,
	seed: int
) -> MatchConfigResultData:
	var result: MatchConfigResultData = MatchConfigResultData.new()
	var errors: Array[String] = _validate_lineup(home_club, home_setup)
	errors.append_array(_validate_lineup(away_club, away_setup))
	if not errors.is_empty():
		result.errors = errors
		return result

	var config: MatchConfigData = MatchConfigData.new()
	config.match_id = "%d_%d" % [seed, Time.get_unix_time_from_system()]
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
	if setup.club_id != club.id:
		errors.append("setup club id does not match club")
	if setup.slots.size() != 11:
		errors.append("match lineup must contain exactly 11 starters")
	var ids: Dictionary = {}
	for slot: TacticalSlotData in setup.slots:
		if ids.has(slot.player_id):
			errors.append("match lineup contains duplicate starter %s" % slot.player_id)
		ids[slot.player_id] = true
	var bench_ids: Dictionary = {}
	for bench_id: String in setup.bench_player_ids:
		if bench_ids.has(bench_id):
			errors.append("match lineup contains duplicate bench player %s" % bench_id)
		if ids.has(bench_id):
			errors.append("match lineup bench player overlaps starter %s" % bench_id)
		bench_ids[bench_id] = true
	if setup.bench_player_ids.size() > 7:
		errors.append("match lineup has more than 7 bench players")
	var roster_ids: Dictionary = {}
	for player: PlayerData in club.players:
		roster_ids[player.id] = true
	for player_id: Variant in ids:
		if not roster_ids.has(player_id):
			errors.append("match lineup contains non roster player %s" % player_id)
	return errors


func _kit_clash(home_kit: KitPaletteData, away_kit: KitPaletteData, clash_distance: float) -> bool:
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
	return [
		("0x" + clean.substr(0, 2)).hex_to_int(),
		("0x" + clean.substr(2, 2)).hex_to_int(),
		("0x" + clean.substr(4, 2)).hex_to_int(),
	]

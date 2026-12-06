class_name DataRegistry
extends RefCounted

var clubs: Dictionary = {}
var formations: Dictionary = {}
var tactics: Dictionary = {}
var tuning: MatchTuningData = null


func load_all(base_dir: String = "res://data") -> LoadResultData:
	var result: LoadResultData = LoadResultData.new()
	clubs.clear()
	formations.clear()
	tactics.clear()
	tuning = null

	var tuning_path: String = base_dir + "/tuning/match_tuning.json"
	if FileAccess.file_exists(tuning_path):
		var tuning_data: Dictionary = _load_json(tuning_path, result.errors)
		if not tuning_data.is_empty():
			tuning = MatchTuningData.new().from_dict(tuning_data)
			result.tuning = tuning
	else:
		result.errors.append("missing tuning file: " + tuning_path)

	_load_directory(base_dir + "/formations", result, "formation")
	_load_directory(base_dir + "/clubs", result, "club")
	_load_directory(base_dir + "/tactics", result, "tactic")
	_validate_cross_references(result)
	return result


func get_club(id: String) -> ClubData:
	return clubs.get(id)


func list_clubs() -> Array[ClubData]:
	var values: Array[ClubData] = []
	for club_id: Variant in clubs:
		var club: ClubData = clubs[club_id]
		values.append(club)
	return values


func get_formation(id: String) -> FormationData:
	return formations.get(id)


func get_tactic(id: String) -> TacticalSetupData:
	return tactics.get(id)


func get_tuning() -> MatchTuningData:
	return tuning


func _load_directory(directory_path: String, result: LoadResultData, kind: String) -> void:
	var directory: DirAccess = DirAccess.open(directory_path)
	if directory == null:
		result.errors.append("missing directory: " + directory_path)
		return
	directory.list_dir_begin()
	var file_name: String = directory.get_next()
	while not file_name.is_empty():
		if not file_name.begins_with(".") and file_name.ends_with(".json"):
			var data: Dictionary = _load_json(directory_path + "/" + file_name, result.errors)
			if not data.is_empty():
				_parse_entity(data, kind, result)
		file_name = directory.get_next()
	directory.list_dir_end()


func _parse_entity(data: Dictionary, kind: String, result: LoadResultData) -> void:
	if kind == "formation":
		var formation: FormationData = FormationData.new().from_dict(data)
		var errors: Array[String] = _validate_formation(formation)
		if errors.is_empty():
			formations[formation.id] = formation
			result.formations.append(formation)
		else:
			result.errors.append_array(errors)
	elif kind == "club":
		var club: ClubData = ClubData.new().from_dict(data)
		var errors: Array[String] = _validate_club(club)
		if errors.is_empty():
			clubs[club.id] = club
			result.clubs.append(club)
		else:
			result.errors.append_array(errors)
	elif kind == "tactic":
		var tactic: TacticalSetupData = TacticalSetupData.new().from_dict(data)
		var errors: Array[String] = _validate_tactic(tactic)
		if errors.is_empty():
			tactics[tactic.id] = tactic
			result.tactics.append(tactic)
		else:
			result.errors.append_array(errors)


func _load_json(path: String, errors: Array[String]) -> Dictionary:
	var content: String = FileAccess.get_file_as_string(path)
	if content.is_empty():
		errors.append("empty JSON file: " + path)
		return {}
	var parser: JSON = JSON.new()
	if parser.parse(content) != OK:
		errors.append("invalid JSON root: " + path)
		return {}
	var parsed: Variant = parser.data
	if not parsed is Dictionary:
		errors.append("invalid JSON root: " + path)
		return {}
	return parsed


func _validate_formation(formation: FormationData) -> Array[String]:
	var errors: Array[String] = []
	if formation.slots.size() != 11:
		errors.append("formation %s must contain 11 slots" % formation.id)
	if not formation.slots.is_empty() and formation.slots[0].position_code != "GK":
		errors.append("formation %s slot 0 must be GK" % formation.id)
	for slot: FormationSlotData in formation.slots:
		if slot.slot_index < 0 or slot.slot_index > 10:
			errors.append("formation %s has invalid slot index" % formation.id)
		if slot.anchor.x < 0.0 or slot.anchor.x > 1.0 or slot.anchor.y < 0.0 or slot.anchor.y > 1.0:
			errors.append("formation %s has invalid anchor" % formation.id)
	return errors


func _validate_club(club: ClubData) -> Array[String]:
	var errors: Array[String] = []
	if club.players.size() < 11 or club.players.size() > 25:
		errors.append("club %s must contain 11 to 25 players" % club.id)
	var ids: Dictionary = {}
	var shirts: Dictionary = {}
	for player: PlayerData in club.players:
		if ids.has(player.id):
			errors.append("club %s has duplicate player id %s" % [club.id, player.id])
		if shirts.has(player.shirt_number):
			errors.append("club %s has duplicate shirt number %d" % [club.id, player.shirt_number])
		ids[player.id] = true
		shirts[player.shirt_number] = true
		errors.append_array(_validate_player(player))
	return errors


func _validate_player(player: PlayerData) -> Array[String]:
	var errors: Array[String] = []
	for value: int in [
		player.outfield_attrs.passing,
		player.outfield_attrs.shooting,
		player.outfield_attrs.dribbling,
		player.outfield_attrs.ball_control,
		player.outfield_attrs.tackling,
		player.outfield_attrs.positioning,
		player.outfield_attrs.vision,
		player.outfield_attrs.pace,
		player.outfield_attrs.stamina,
		player.outfield_attrs.strength,
		player.outfield_attrs.composure,
	]:
		if value < 1 or value > 100:
			errors.append("player %s has out of range outfield attribute" % player.id)
			break
	for value: int in [
		player.gk_attrs.reflexes,
		player.gk_attrs.handling,
		player.gk_attrs.distribution,
	]:
		if value < 1 or value > 100:
			errors.append("player %s has out of range goalkeeper attribute" % player.id)
			break
	var personality_values: Array[int] = [
		player.personality.creative,
		player.personality.aggressive,
		player.personality.cautious,
		player.personality.team_oriented,
		player.personality.determined,
		player.personality.composed,
		player.personality.tactical_awareness,
	]
	for value: int in personality_values:
		if value < 1 or value > 100:
			errors.append("player %s has out of range personality trait" % player.id)
			break
	return errors


func _validate_tactic(tactic: TacticalSetupData) -> Array[String]:
	var errors: Array[String] = []
	if tactic.slots.size() != 11:
		errors.append("tactic %s must contain 11 slots" % tactic.id)
	var sliders: Array[int] = [
		tactic.mentality,
		tactic.passing_style,
		tactic.attacking_width,
		tactic.pressing_intensity,
		tactic.defensive_line,
		tactic.compactness,
	]
	for slider: int in sliders:
		if slider < 1 or slider > 5:
			errors.append("tactic %s has out of range tactical slider" % tactic.id)
			break
	if tactic.bench_player_ids.size() > 7:
		errors.append("tactic %s has more than 7 bench players" % tactic.id)
	return errors


func _validate_cross_references(result: LoadResultData) -> void:
	for tactic_id: Variant in tactics:
		var tactic: TacticalSetupData = tactics[tactic_id]
		if not clubs.has(tactic.club_id):
			result.errors.append(
				"tactic %s references unknown club %s" % [tactic.id, tactic.club_id]
			)
		if not formations.has(tactic.formation_id):
			result.errors.append(
				"tactic %s references unknown formation %s" % [tactic.id, tactic.formation_id]
			)
		var club: ClubData = clubs.get(tactic.club_id)
		if club == null:
			continue
		var roster_ids: Dictionary = {}
		for player: PlayerData in club.players:
			roster_ids[player.id] = true
		var starter_ids: Dictionary = {}
		for slot: TacticalSlotData in tactic.slots:
			if not roster_ids.has(slot.player_id):
				result.errors.append(
					"tactic %s has unknown starter %s" % [tactic.id, slot.player_id]
				)
			if starter_ids.has(slot.player_id):
				result.errors.append(
					"tactic %s has duplicate starter %s" % [tactic.id, slot.player_id]
				)
			starter_ids[slot.player_id] = true
			if slot.has_custom_anchor:
				if slot.custom_anchor.x < 0.0 or slot.custom_anchor.x > 1.0:
					result.errors.append("tactic %s has invalid custom anchor" % tactic.id)
				if slot.custom_anchor.y < 0.0 or slot.custom_anchor.y > 1.0:
					result.errors.append("tactic %s has invalid custom anchor" % tactic.id)
		for bench_id: String in tactic.bench_player_ids:
			if not roster_ids.has(bench_id):
				result.errors.append(
					"tactic %s has unknown bench player %s" % [tactic.id, bench_id]
				)
			if starter_ids.has(bench_id):
				result.errors.append(
					"tactic %s bench player overlaps starter %s" % [tactic.id, bench_id]
				)

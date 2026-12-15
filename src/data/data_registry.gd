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
			if not _has_supported_schema_version(tuning_data):
				result.errors.append("match tuning has incompatible schema_version")
			elif not tuning_data.get("ext", {}) is Dictionary:
				result.errors.append("match tuning has invalid ext field")
			else:
				tuning = MatchTuningData.new().from_dict(tuning_data)
				var tuning_errors: Array[String] = _validate_tuning(tuning)
				if tuning_errors.is_empty():
					result.tuning = tuning
				else:
					tuning = null
					result.errors.append_array(tuning_errors)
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
	if not _has_supported_schema_version(data):
		result.errors.append("%s has incompatible schema_version" % kind)
		return
	if not _raw_types_supported(data, kind):
		result.errors.append("%s has invalid field types" % kind)
		return
	if kind == "formation":
		var formation: FormationData = FormationData.new().from_dict(data)
		var errors: Array[String] = _validate_formation(formation)
		if errors.is_empty():
			if formations.has(formation.id):
				result.errors.append("duplicate formation id: " + formation.id)
				return
			formations[formation.id] = formation
			result.formations.append(formation)
		else:
			result.errors.append_array(errors)
	elif kind == "club":
		var club: ClubData = ClubData.new().from_dict(data)
		var errors: Array[String] = _validate_club(club)
		if errors.is_empty():
			if clubs.has(club.id):
				result.errors.append("duplicate club id: " + club.id)
				return
			clubs[club.id] = club
			result.clubs.append(club)
		else:
			result.errors.append_array(errors)
	elif kind == "tactic":
		var tactic: TacticalSetupData = TacticalSetupData.new().from_dict(data)
		var errors: Array[String] = _validate_tactic(tactic)
		if errors.is_empty():
			if tactics.has(tactic.id):
				result.errors.append("duplicate tactic id: " + tactic.id)
				return
			tactics[tactic.id] = tactic
			result.tactics.append(tactic)
		else:
			result.errors.append_array(errors)


func _has_supported_schema_version(data: Dictionary) -> bool:
	var schema_variant: Variant = data.get("schema_version")
	return (schema_variant is int or schema_variant is float) and schema_variant == 1


func _raw_types_supported(data: Dictionary, kind: String) -> bool:
	var supported: bool = true
	if data.has("ext") and not data["ext"] is Dictionary:
		supported = false
	elif kind == "formation":
		supported = _slots_raw_types_supported(data.get("slots", []), "anchor", "allowed_duties")
	elif kind == "tactic":
		var bench_variant: Variant = data.get("bench_player_ids", [])
		supported = (
			bench_variant is Array
			and _slots_raw_types_supported(data.get("slots", []), "custom_anchor", "")
		)
	elif kind == "club":
		supported = _club_raw_types_supported(data)
	return supported


func _club_raw_types_supported(data: Dictionary) -> bool:
	for kit_key: String in ["home_kit", "away_kit"]:
		var kit_variant: Variant = data.get(kit_key, {})
		if not kit_variant is Dictionary:
			return false
	var players_variant: Variant = data.get("players", [])
	if not players_variant is Array:
		return false
	for player_value: Variant in players_variant:
		if not player_value is Dictionary:
			return false
		var player_dict: Dictionary = player_value
		if not _has_supported_schema_version(player_dict):
			return false
	return true


func _slots_raw_types_supported(
	slots_variant: Variant, anchor_key: String, list_key: String
) -> bool:
	if not slots_variant is Array:
		return false
	for slot_value: Variant in slots_variant:
		if not slot_value is Dictionary:
			return false
		var slot_dict: Dictionary = slot_value
		var anchor_variant: Variant = slot_dict.get(anchor_key, {})
		if anchor_key != "" and not _anchor_raw_types_supported(anchor_variant):
			return false
		if not _slot_raw_fields_supported(slot_dict):
			return false
		if list_key != "":
			var list_variant: Variant = slot_dict.get(list_key, [])
			if not list_variant is Array:
				return false
	return true


func _anchor_raw_types_supported(anchor_variant: Variant) -> bool:
	if not anchor_variant is Dictionary:
		return false
	return _point_raw_types_supported(anchor_variant)


func _slot_raw_fields_supported(slot: Dictionary) -> bool:
	for string_key: String in [
		"position_code",
		"player_id",
		"role_id",
		"duty",
		"default_role_id",
	]:
		if slot.has(string_key) and not slot[string_key] is String:
			return false
	for flag_key: String in [
		"has_custom_anchor",
		"stay_back",
		"get_forward",
		"press_more",
		"roam",
	]:
		if slot.has(flag_key) and not slot[flag_key] is bool:
			return false
	return true


func _point_raw_types_supported(point_variant: Variant) -> bool:
	var point: Dictionary = point_variant
	for axis: String in ["x", "y"]:
		if point.has(axis) and not (point[axis] is int or point[axis] is float):
			return false
	return true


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
	if formation.schema_version != 1:
		errors.append("formation %s has incompatible schema_version" % formation.id)
	if not _valid_slug(formation.id):
		errors.append("formation %s has invalid id" % formation.id)
	if formation.slots.size() != 11:
		errors.append("formation %s must contain 11 slots" % formation.id)
	var slot_indexes: Dictionary = {}
	var gk_slot_found: bool = false
	for array_index: int in range(formation.slots.size()):
		var slot: FormationSlotData = formation.slots[array_index]
		if slot.slot_index != array_index:
			errors.append("formation %s slots must be ordered by slot_index" % formation.id)
		if slot_indexes.has(slot.slot_index):
			errors.append(
				"formation %s has duplicate slot index %d" % [formation.id, slot.slot_index]
			)
		slot_indexes[slot.slot_index] = true
		if slot.slot_index == 0:
			gk_slot_found = slot.position_code == "GK"
		if slot.slot_index < 0 or slot.slot_index > 10:
			errors.append("formation %s has invalid slot index" % formation.id)
		if slot.anchor.x < 0.0 or slot.anchor.x > 1.0 or slot.anchor.y < 0.0 or slot.anchor.y > 1.0:
			errors.append("formation %s has invalid anchor" % formation.id)
		for duty: String in slot.allowed_duties:
			if duty != "defend" and duty != "support" and duty != "attack":
				errors.append("formation %s has invalid duty %s" % [formation.id, duty])
	if formation.slots.size() == 11:
		if slot_indexes.size() != 11:
			errors.append("formation %s must contain slot indexes 0 through 10" % formation.id)
		if not gk_slot_found:
			errors.append("formation %s slot 0 must be GK" % formation.id)
	return errors


func _validate_club(club: ClubData) -> Array[String]:
	var errors: Array[String] = []
	if club.schema_version != 1:
		errors.append("club %s has incompatible schema_version" % club.id)
	if not _valid_slug(club.id):
		errors.append("club %s has invalid id" % club.id)
	if club.players.size() < 11 or club.players.size() > 25:
		errors.append("club %s must contain 11 to 25 players" % club.id)
	if club.home_kit == null or club.away_kit == null:
		errors.append("club %s requires home and away kits" % club.id)
	if club.home_kit != null:
		if (
			not _valid_hex(club.home_kit.primary_hex)
			or not _valid_hex(club.home_kit.secondary_hex)
			or not _valid_hex(club.home_kit.number_hex)
		):
			errors.append("club %s has invalid home kit hex" % club.id)
	if club.away_kit != null:
		if (
			not _valid_hex(club.away_kit.primary_hex)
			or not _valid_hex(club.away_kit.secondary_hex)
			or not _valid_hex(club.away_kit.number_hex)
		):
			errors.append("club %s has invalid away kit hex" % club.id)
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
	if player.schema_version != 1:
		errors.append("player %s has incompatible schema_version" % player.id)
	if not _valid_slug(player.id):
		errors.append("player %s has invalid id" % player.id)
	if player.shirt_number < 1 or player.shirt_number > 99:
		errors.append("player %s has out of range shirt number" % player.id)
	var allowed_positions: Dictionary = {
		"GK": true,
		"CB": true,
		"FB": true,
		"DM": true,
		"CM": true,
		"AM": true,
		"W": true,
		"ST": true,
	}
	if not allowed_positions.has(player.natural_position):
		errors.append("player %s has invalid natural position" % player.id)
	for position: String in player.secondary_positions:
		if not allowed_positions.has(position):
			errors.append("player %s has invalid secondary position %s" % [player.id, position])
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
	if tactic.schema_version != 1:
		errors.append("tactic %s has incompatible schema_version" % tactic.id)
	if not _valid_slug(tactic.id):
		errors.append("tactic %s has invalid id" % tactic.id)
	if not _valid_slug(tactic.club_id):
		errors.append("tactic %s has invalid club id" % tactic.id)
	if not _valid_slug(tactic.formation_id):
		errors.append("tactic %s has invalid formation id" % tactic.id)
	if tactic.slots.size() != 11:
		errors.append("tactic %s must contain 11 slots" % tactic.id)
	var slot_indexes: Dictionary = {}
	var bench_ids: Dictionary = {}
	var gk_slot_found: bool = false
	for array_index: int in range(tactic.slots.size()):
		var slot: TacticalSlotData = tactic.slots[array_index]
		if slot.slot_index != array_index:
			errors.append("tactic %s slots must be ordered by slot_index" % tactic.id)
		if slot_indexes.has(slot.slot_index):
			errors.append("tactic %s has duplicate slot index" % tactic.id)
		slot_indexes[slot.slot_index] = true
		if slot.slot_index == 0:
			gk_slot_found = slot.position_code == "GK"
		if slot.slot_index < 0 or slot.slot_index > 10:
			errors.append("tactic %s has invalid slot index" % tactic.id)
		if slot.duty != "defend" and slot.duty != "support" and slot.duty != "attack":
			errors.append("tactic %s has invalid duty" % tactic.id)
	if tactic.slots.size() == 11:
		if slot_indexes.size() != 11:
			errors.append("tactic %s must contain slot indexes 0 through 10" % tactic.id)
		if not gk_slot_found:
			errors.append("tactic %s slot 0 must be GK" % tactic.id)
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
	for bench_id: String in tactic.bench_player_ids:
		if bench_ids.has(bench_id):
			errors.append("tactic %s has duplicate bench player" % tactic.id)
		bench_ids[bench_id] = true
	return errors


func _validate_cross_references(result: LoadResultData) -> void:
	var global_player_ids: Dictionary = {}
	for club_id: Variant in clubs:
		var club: ClubData = clubs[club_id]
		for player: PlayerData in club.players:
			if global_player_ids.has(player.id):
				result.errors.append("duplicate global player id: " + player.id)
			global_player_ids[player.id] = true
		if not club.default_setup_id.is_empty():
			if not tactics.has(club.default_setup_id):
				result.errors.append(
					"club %s references unknown default setup %s" % [club.id, club.default_setup_id]
				)
			else:
				var default_setup: TacticalSetupData = tactics[club.default_setup_id]
				if default_setup.club_id != club.id:
					result.errors.append(
						"club %s default setup belongs to %s" % [club.id, default_setup.club_id]
					)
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


func _validate_tuning(tuning: MatchTuningData) -> Array[String]:
	var errors: Array[String] = []
	if tuning == null:
		errors.append("missing match tuning")
		return errors
	if tuning.schema_version != 1:
		errors.append("match tuning has incompatible schema_version")
	if not _valid_slug(tuning.id):
		errors.append("match tuning has invalid id")
	if tuning.pitch_length_m <= 0.0 or tuning.pitch_width_m <= 0.0:
		errors.append("match tuning has invalid pitch dimensions")
	if tuning.goal_width_m <= 0.0 or tuning.half_duration_sec <= 0.0:
		errors.append("match tuning has invalid goal or half duration")
	if tuning.max_squad_size <= 0 or tuning.max_bench_size < 0:
		errors.append("match tuning has invalid squad sizes")
	if tuning.max_substitutions < 0:
		errors.append("match tuning has invalid substitution limit")
	if tuning.kit_clash_distance < 0.0:
		errors.append("match tuning has invalid kit clash distance")
	if tuning.sim_tick_hz <= 0 or tuning.ai_tick_hz <= 0:
		errors.append("match tuning has invalid tick rates")
	return errors


func _valid_slug(id: String) -> bool:
	if id.is_empty() or id.length() > 64:
		return false
	var regex: RegEx = RegEx.new()
	regex.compile("^[a-z0-9][a-z0-9_-]{0,63}$")
	return regex.search(id) != null


func _valid_hex(value: String) -> bool:
	var regex: RegEx = RegEx.new()
	regex.compile("^#[0-9A-Fa-f]{6}$")
	return regex.search(value) != null

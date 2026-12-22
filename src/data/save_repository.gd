class_name SaveRepository
extends RefCounted

var root_dir: String = "user://"

var _built_in_tactic_ids: Dictionary = {
	"harbor_fc_442": true,
	"iron_vale_442": true,
	"redwood_athletic_433": true,
	"coastal_united_352": true,
}


func init(root_directory: String = "user://") -> void:
	root_dir = root_directory
	ensure_directory("tactics")
	ensure_directory("reports")
	ensure_directory("logs")
	ensure_directory("settings")
	_recover_interrupted_saves(root_dir.path_join("settings"))
	_refresh_built_in_tactic_ids()


func ensure_directory(relative_path: String) -> bool:
	var absolute_path: String = root_dir.path_join(relative_path)
	if DirAccess.dir_exists_absolute(absolute_path):
		return true
	return DirAccess.make_dir_recursive_absolute(absolute_path) == OK


func save_tactic(setup: TacticalSetupData) -> SaveResultData:
	var result: SaveResultData = SaveResultData.new()
	result.errors = _validate_custom_setup(setup)
	if not result.errors.is_empty():
		return result
	var path: String = root_dir.path_join("tactics").path_join(setup.id + ".json")
	var content: String = JSON.stringify(setup.to_dict(), "\t")
	if _atomic_write(path, content):
		result.ok = true
		result.saved_path = path
	else:
		result.errors.append("failed to save tactical setup")
	return result


func _validate_custom_setup(setup: TacticalSetupData) -> Array[String]:
	var errors: Array[String] = []
	if setup == null:
		errors.append("tactical setup is required")
		return errors
	if setup.schema_version != 1:
		errors.append("unsupported tactical setup schema")
	if not _valid_slug(setup.id):
		errors.append("invalid tactical setup id")
	if not setup.is_custom:
		errors.append("only custom tactical setups may be saved")
	if setup.club_id.is_empty():
		errors.append("custom tactical setup club id is required")
	if _built_in_tactic_ids.has(setup.id):
		errors.append("built in tactical setup ids cannot be overwritten")
	var sliders: Array[int] = [
		setup.mentality,
		setup.passing_style,
		setup.attacking_width,
		setup.pressing_intensity,
		setup.defensive_line,
		setup.compactness,
	]
	for slider: int in sliders:
		if slider < 1 or slider > 5:
			errors.append("custom tactical setup has out of range tactical slider")
			break
	if setup.slots.size() != 11:
		errors.append("custom tactical setup must contain 11 slots")
		return errors
	var bench_ids: Dictionary = {}
	var starter_ids: Dictionary = {}
	var slot_indexes: Dictionary = {}
	for slot: TacticalSlotData in setup.slots:
		if slot.slot_index < 0 or slot.slot_index > 10:
			errors.append("custom tactical setup has invalid slot index")
		if slot_indexes.has(slot.slot_index):
			errors.append("custom tactical setup has duplicate slot index")
		slot_indexes[slot.slot_index] = true
		if slot.has_custom_anchor:
			if (
				not is_finite(slot.custom_anchor.x)
				or not is_finite(slot.custom_anchor.y)
				or slot.custom_anchor.x < 0.0
				or slot.custom_anchor.x > 1.0
				or slot.custom_anchor.y < 0.0
				or slot.custom_anchor.y > 1.0
			):
				errors.append("custom tactical setup has invalid custom anchor")
		if starter_ids.has(slot.player_id):
			errors.append("custom tactical setup contains duplicate starter")
		starter_ids[slot.player_id] = true
	if setup.bench_player_ids.size() > 7:
		errors.append("custom tactical setup exceeds maximum bench size")
	for bench_id: String in setup.bench_player_ids:
		if bench_ids.has(bench_id):
			errors.append("custom tactical setup contains duplicate bench player")
		if starter_ids.has(bench_id):
			errors.append("custom tactical setup has starter and bench overlap")
		bench_ids[bench_id] = true
	return errors


func load_tactics(club_id: String = "") -> LoadResultData:
	var result: LoadResultData = LoadResultData.new()
	var directory_path: String = root_dir.path_join("tactics")
	_recover_interrupted_saves(directory_path, result.warnings)
	var directory: DirAccess = DirAccess.open(directory_path)
	if directory == null:
		return result
	directory.list_dir_begin()
	var file_name: String = directory.get_next()
	while not file_name.is_empty():
		if not file_name.begins_with(".") and file_name.ends_with(".json"):
			var setup: Variant = _load_tactic(directory_path.path_join(file_name), result.warnings)
			if setup is TacticalSetupData:
				if club_id.is_empty() or setup.club_id == club_id:
					result.items.append(setup)
					result.tactics.append(setup)
		file_name = directory.get_next()
	directory.list_dir_end()
	return result


func delete_tactic(id: String) -> bool:
	if not _valid_slug(id):
		return false
	if _built_in_tactic_ids.has(id):
		return false
	var base_path: String = root_dir.path_join("tactics").path_join(id)
	var removed: bool = false
	for suffix: String in [".json", ".json.bak", ".json.tmp"]:
		var path: String = base_path + suffix
		if FileAccess.file_exists(path):
			if DirAccess.remove_absolute(path) != OK:
				return false
			removed = true
	return removed


func save_match_report(report: MatchReportData) -> SaveResultData:
	var result: SaveResultData = SaveResultData.new()
	if not _valid_slug(report.match_id):
		result.errors.append("invalid match report id")
		return result
	if report.schema_version != 1:
		result.errors.append("unsupported match report schema")
		return result
	var path: String = root_dir.path_join("reports").path_join(report.match_id + ".json")
	var content: String = JSON.stringify(report.to_dict(), "\t")
	if _atomic_write(path, content):
		result.ok = true
		result.saved_path = path
	else:
		result.errors.append("failed to save match report")
	return result


func save_audio_settings(settings: AudioSettingsData) -> SaveResultData:
	var result: SaveResultData = SaveResultData.new()
	if settings == null:
		result.errors.append("audio settings are required")
		return result
	if settings.schema_version != AudioSettingsData.SCHEMA_VERSION:
		result.errors.append("unsupported audio settings schema")
		return result
	if not is_finite(settings.master_volume):
		result.errors.append("audio master volume must be finite")
		return result
	if settings.master_volume < 0.0 or settings.master_volume > 1.0:
		result.errors.append("audio master volume must be between 0.0 and 1.0")
		return result
	if not ensure_directory("settings"):
		result.errors.append("failed to create settings directory")
		return result
	var path: String = root_dir.path_join("settings").path_join("audio_settings.json")
	var content: String = JSON.stringify(settings.to_dict(), "\t")
	if _atomic_write(path, content):
		result.ok = true
		result.saved_path = path
	else:
		result.errors.append("failed to save audio settings")
	return result


func load_audio_settings() -> AudioSettingsData:
	var result: AudioSettingsData = AudioSettingsData.new()
	var directory_path: String = root_dir.path_join("settings")
	_recover_interrupted_saves(directory_path)
	var path: String = directory_path.path_join("audio_settings.json")
	if not FileAccess.file_exists(path):
		return result
	var content: String = FileAccess.get_file_as_string(path)
	if content.is_empty():
		push_warning("Skipped empty audio settings file: %s" % path)
		return result
	var parser: JSON = JSON.new()
	if parser.parse(content) != OK or not parser.data is Dictionary:
		push_warning("Skipped corrupt audio settings file: %s" % path)
		return result
	var data: Dictionary = parser.data
	if _validate_audio_settings_dict(data, path):
		result = AudioSettingsData.new().from_dict(data)
	return result


func _validate_audio_settings_dict(data: Dictionary, path: String) -> bool:
	var valid_schema: bool = (
		data.has("schema_version")
		and (data["schema_version"] is int or data["schema_version"] is float)
		and int(data["schema_version"]) == AudioSettingsData.SCHEMA_VERSION
		and float(data["schema_version"]) == float(AudioSettingsData.SCHEMA_VERSION)
	)
	if not valid_schema:
		push_warning("Skipped incompatible audio settings file: %s" % path)
		return false
	if data.has("master_volume"):
		var vol_variant: Variant = data["master_volume"]
		if not (vol_variant is int or vol_variant is float) or not is_finite(float(vol_variant)):
			push_warning("Skipped invalid audio settings volume in: %s" % path)
			return false
	if data.has("muted") and not data["muted"] is bool:
		push_warning("Skipped invalid audio settings mute flag in: %s" % path)
		return false
	return true


func has_locale_settings() -> bool:
	var directory_path: String = root_dir.path_join("settings")
	_recover_interrupted_saves(directory_path)
	var path: String = directory_path.path_join("locale_settings.json")
	return FileAccess.file_exists(path)


func save_locale_settings(settings: LocaleSettingsData) -> SaveResultData:
	var result: SaveResultData = SaveResultData.new()
	if settings == null:
		result.errors.append("locale settings are required")
		return result
	if settings.schema_version != LocaleSettingsData.SCHEMA_VERSION:
		result.errors.append("unsupported locale settings schema")
		return result
	if not LocaleSettingsData.SUPPORTED_LOCALES.has(settings.locale):
		result.errors.append("unsupported locale code")
		return result
	if not ensure_directory("settings"):
		result.errors.append("failed to create settings directory")
		return result
	var path: String = root_dir.path_join("settings").path_join("locale_settings.json")
	var content: String = JSON.stringify(settings.to_dict(), "\t")
	if _atomic_write(path, content):
		result.ok = true
		result.saved_path = path
	else:
		result.errors.append("failed to save locale settings")
	return result


func load_locale_settings() -> LocaleSettingsData:
	var directory_path: String = root_dir.path_join("settings")
	_recover_interrupted_saves(directory_path)
	var path: String = directory_path.path_join("locale_settings.json")
	if not FileAccess.file_exists(path):
		return null
	var content: String = FileAccess.get_file_as_string(path)
	if content.is_empty():
		push_warning("Skipped empty locale settings file: %s" % path)
		return LocaleSettingsData.new()
	var parser: JSON = JSON.new()
	if parser.parse(content) != OK or not parser.data is Dictionary:
		push_warning("Skipped corrupt locale settings file: %s" % path)
		return LocaleSettingsData.new()
	var data: Dictionary = parser.data
	if not _validate_locale_settings_dict(data, path):
		return LocaleSettingsData.new()
	return LocaleSettingsData.new().from_dict(data)


func _validate_locale_settings_dict(data: Dictionary, path: String) -> bool:
	var valid_schema: bool = (
		data.has("schema_version")
		and (data["schema_version"] is int or data["schema_version"] is float)
		and int(data["schema_version"]) == LocaleSettingsData.SCHEMA_VERSION
		and float(data["schema_version"]) == float(LocaleSettingsData.SCHEMA_VERSION)
	)
	if not valid_schema:
		push_warning("Skipped incompatible locale settings file: %s" % path)
		return false
	if not data.has("locale") or not data["locale"] is String:
		push_warning("Skipped invalid locale settings code in: %s" % path)
		return false
	var locale_code: String = data["locale"]
	if not LocaleSettingsData.SUPPORTED_LOCALES.has(locale_code):
		push_warning("Skipped unsupported locale settings code in: %s" % path)
		return false
	return true


func save_diagnostic_log(match_id: String, jsonl_text: String) -> SaveResultData:
	var result: SaveResultData = SaveResultData.new()
	if not _valid_slug(match_id):
		result.errors.append("invalid diagnostic log match id")
		return result
	if jsonl_text.is_empty():
		result.errors.append("diagnostic log content is empty")
		return result
	if not ensure_directory("logs"):
		result.errors.append("failed to create logs directory")
		return result
	var path: String = root_dir.path_join("logs").path_join(match_id + ".jsonl")
	if _atomic_write(path, jsonl_text):
		result.ok = true
		result.saved_path = path
	else:
		result.errors.append("failed to save diagnostic log")
	return result


func list_match_reports() -> LoadResultData:
	var result: LoadResultData = LoadResultData.new()
	var directory_path: String = root_dir.path_join("reports")
	_recover_interrupted_saves(directory_path, result.warnings)
	var directory: DirAccess = DirAccess.open(directory_path)
	if directory == null:
		return result
	directory.list_dir_begin()
	var file_name: String = directory.get_next()
	while not file_name.is_empty():
		if not file_name.begins_with(".") and file_name.ends_with(".json"):
			var report: Variant = _load_report(directory_path.path_join(file_name), result.warnings)
			if report is MatchReportData:
				result.items.append(report)
		file_name = directory.get_next()
	directory.list_dir_end()
	return result


func _load_tactic(path: String, warnings: Array[String]) -> Variant:
	var content: String = FileAccess.get_file_as_string(path)
	var setup: Variant = null
	if content.is_empty():
		warnings.append("skipped empty tactic file: " + path)
	else:
		var parser: JSON = JSON.new()
		if parser.parse(content) != OK:
			warnings.append("skipped corrupt tactic file: " + path)
		else:
			var parsed: Variant = parser.data
			if not parsed is Dictionary:
				warnings.append("skipped corrupt tactic file: " + path)
			else:
				var data: Dictionary = parsed
				var valid_schema: bool = (
					data.has("schema_version")
					and (data["schema_version"] is int or data["schema_version"] is float)
					and int(data["schema_version"]) == 1
					and float(data["schema_version"]) == 1.0
				)
				if not valid_schema:
					warnings.append("skipped incompatible tactic file: " + path)
				elif not _validate_tactic_dict(data):
					warnings.append("skipped invalid tactic file: " + path)
				else:
					var loaded_setup: TacticalSetupData = TacticalSetupData.new().from_dict(data)
					var setup_errors: Array[String] = _validate_custom_setup(loaded_setup)
					if setup_errors.is_empty():
						setup = loaded_setup
					else:
						warnings.append("skipped invalid tactic file: " + path)
	return setup


func _load_report(path: String, warnings: Array[String]) -> Variant:
	var content: String = FileAccess.get_file_as_string(path)
	var report: Variant = null
	if content.is_empty():
		warnings.append("skipped empty report file: " + path)
	else:
		var parser: JSON = JSON.new()
		if parser.parse(content) != OK:
			warnings.append("skipped corrupt report file: " + path)
		else:
			var parsed: Variant = parser.data
			if not parsed is Dictionary:
				warnings.append("skipped corrupt report file: " + path)
			else:
				var data: Dictionary = parsed
				var valid_schema: bool = (
					data.has("schema_version")
					and (data["schema_version"] is int or data["schema_version"] is float)
					and int(data["schema_version"]) == 1
					and float(data["schema_version"]) == 1.0
				)
				if not valid_schema:
					warnings.append("skipped incompatible report file: " + path)
				elif not _validate_report_dict(data):
					warnings.append("skipped invalid report file: " + path)
				else:
					report = MatchReportData.new().from_dict(data)
	return report


func _validate_tactic_dict(data: Dictionary) -> bool:
	if not _validate_tactic_scalars(data):
		return false
	var slots_variant: Variant = data.get("slots", [])
	if not slots_variant is Array:
		return false
	for slot_value: Variant in slots_variant:
		if not slot_value is Dictionary:
			return false
		var slot_dict: Dictionary = slot_value
		if not _validate_tactic_slot_dict(slot_dict):
			return false
	var bench_variant: Variant = data.get("bench_player_ids", [])
	return bench_variant is Array


func _validate_tactic_scalars(data: Dictionary) -> bool:
	if data.has("ext") and not data["ext"] is Dictionary:
		return false
	for string_key: String in ["id", "name", "club_id", "formation_id"]:
		if data.has(string_key) and not data[string_key] is String:
			return false
	if data.has("is_custom") and not data["is_custom"] is bool:
		return false
	for slider_key: String in [
		"mentality",
		"passing_style",
		"attacking_width",
		"pressing_intensity",
		"defensive_line",
		"compactness",
	]:
		if data.has(slider_key) and not (data[slider_key] is int or data[slider_key] is float):
			return false
	return true


func _validate_tactic_slot_dict(slot: Dictionary) -> bool:
	for string_key: String in ["position_code", "player_id", "role_id", "duty"]:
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
	if slot.has("slot_index") and not (slot["slot_index"] is int or slot["slot_index"] is float):
		return false
	if slot.has("custom_anchor"):
		var anchor: Variant = slot["custom_anchor"]
		if not anchor is Dictionary:
			return false
		var anchor_dict: Dictionary = anchor
		for axis: String in ["x", "y"]:
			if (
				anchor_dict.has(axis)
				and not (anchor_dict[axis] is int or anchor_dict[axis] is float)
			):
				return false
	return true


func _validate_report_dict(data: Dictionary) -> bool:
	var valid: bool = true
	if data.has("ext") and not data["ext"] is Dictionary:
		valid = false
	for stats_key: String in ["home_stats", "away_stats"]:
		if not data.get(stats_key, {}) is Dictionary:
			valid = false
	for list_key: String in ["player_ratings", "key_events"]:
		if not valid:
			break
		var list_variant: Variant = data.get(list_key, [])
		if not list_variant is Array:
			valid = false
			break
		for item: Variant in list_variant:
			if not item is Dictionary:
				valid = false
				break
			var item_dict: Dictionary = item
			if list_key == "player_ratings" and not _validate_player_rating_dict(item_dict):
				valid = false
				break
			if list_key == "key_events" and not _validate_match_event_dict(item_dict):
				valid = false
				break
	return valid


func _validate_player_rating_dict(summary_dict: Dictionary) -> bool:
	for num_key: String in ["passes_attempted", "shots_on_target", "saves", "minutes_played"]:
		if (
			summary_dict.has(num_key)
			and not (summary_dict[num_key] is int or summary_dict[num_key] is float)
		):
			return false
	return true


func _validate_match_event_dict(event: Dictionary) -> bool:
	var pitch: Variant = event.get("pitch_pos", {})
	if pitch is Dictionary:
		var pitch_dict: Dictionary = pitch
		for axis: String in ["x", "y"]:
			if pitch_dict.has(axis) and not (pitch_dict[axis] is int or pitch_dict[axis] is float):
				return false
	return true


func _recover_interrupted_saves(directory_path: String, warnings: Array[String] = []) -> void:
	var directory: DirAccess = DirAccess.open(directory_path)
	if directory == null:
		return
	var pending: Array[String] = []
	directory.list_dir_begin()
	var file_name: String = directory.get_next()
	while not file_name.is_empty():
		if file_name.ends_with(".json.tmp") or file_name.ends_with(".json.bak"):
			pending.append(file_name)
		file_name = directory.get_next()
	directory.list_dir_end()
	# .tmp holds the newest complete write, so restore it before the older .bak.
	for suffix: String in [".json.tmp", ".json.bak"]:
		for partial_name: String in pending:
			if partial_name.ends_with(suffix):
				_restore_pending_save(directory_path, partial_name, warnings)


func _restore_pending_save(
	directory_path: String, partial_name: String, warnings: Array[String] = []
) -> void:
	var json_name: String = partial_name.substr(0, partial_name.length() - 4)
	var json_path: String = directory_path.path_join(json_name)
	if FileAccess.file_exists(json_path):
		return
	var partial_path: String = directory_path.path_join(partial_name)
	if DirAccess.rename_absolute(partial_path, json_path) == OK:
		warnings.append("recovered interrupted save: " + json_path)


func _atomic_write(path: String, content: String) -> bool:
	var tmp_path: String = path + ".tmp"
	var bak_path: String = path + ".bak"
	var tmp_file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if tmp_file == null:
		return false
	tmp_file.store_string(content)
	tmp_file.flush()
	if tmp_file.get_error() != OK:
		tmp_file.close()
		return false
	tmp_file.close()
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(bak_path):
			if DirAccess.remove_absolute(bak_path) != OK:
				return false
		if DirAccess.rename_absolute(path, bak_path) != OK:
			return false
	if DirAccess.rename_absolute(tmp_path, path) != OK:
		if FileAccess.file_exists(bak_path):
			DirAccess.rename_absolute(bak_path, path)
		return false
	return true


func _valid_slug(id: String) -> bool:
	if id.is_empty() or id.length() > 64:
		return false
	var regex: RegEx = RegEx.new()
	regex.compile("^[a-z0-9][a-z0-9_-]{0,63}$")
	return regex.search(id) != null


func _refresh_built_in_tactic_ids() -> void:
	var directory: DirAccess = DirAccess.open("res://data/tactics")
	if directory == null:
		return
	directory.list_dir_begin()
	var file_name: String = directory.get_next()
	while not file_name.is_empty():
		if not file_name.begins_with(".") and file_name.ends_with(".json"):
			var parser: JSON = JSON.new()
			var path: String = "res://data/tactics/" + file_name
			if parser.parse(FileAccess.get_file_as_string(path)) == OK:
				var data: Variant = parser.data
				if data is Dictionary and data.has("id") and data["id"] is String:
					_built_in_tactic_ids[data["id"]] = true
		file_name = directory.get_next()
	directory.list_dir_end()

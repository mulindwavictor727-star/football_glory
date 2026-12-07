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
	if not _valid_slug(setup.id):
		errors.append("invalid tactical setup id")
	if not setup.is_custom:
		errors.append("only custom tactical setups may be saved")
	if _built_in_tactic_ids.has(setup.id):
		errors.append("built in tactical setup ids cannot be overwritten")
	if setup.slots.size() != 11:
		errors.append("custom tactical setup must contain 11 slots")
		return errors
	var bench_ids: Dictionary = {}
	var starter_ids: Dictionary = {}
	for slot: TacticalSlotData in setup.slots:
		if starter_ids.has(slot.player_id):
			errors.append("custom tactical setup contains duplicate starter")
		starter_ids[slot.player_id] = true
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
	var path: String = root_dir.path_join("tactics").path_join(id + ".json")
	if not FileAccess.file_exists(path):
		return false
	return DirAccess.remove_absolute(path) == OK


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


func list_match_reports() -> LoadResultData:
	var result: LoadResultData = LoadResultData.new()
	var directory_path: String = root_dir.path_join("reports")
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
	if content.is_empty():
		warnings.append("skipped empty tactic file: " + path)
		return null
	var parser: JSON = JSON.new()
	if parser.parse(content) != OK:
		warnings.append("skipped corrupt tactic file: " + path)
		return null
	var parsed: Variant = parser.data
	if not parsed is Dictionary:
		warnings.append("skipped corrupt tactic file: " + path)
		return null
	var data: Dictionary = parsed
	if int(data.get("schema_version", -1)) != 1:
		warnings.append("skipped incompatible tactic file: " + path)
		return null
	return TacticalSetupData.new().from_dict(data)


func _load_report(path: String, warnings: Array[String]) -> Variant:
	var content: String = FileAccess.get_file_as_string(path)
	if content.is_empty():
		warnings.append("skipped empty report file: " + path)
		return null
	var parser: JSON = JSON.new()
	if parser.parse(content) != OK:
		warnings.append("skipped corrupt report file: " + path)
		return null
	var parsed: Variant = parser.data
	if not parsed is Dictionary:
		warnings.append("skipped corrupt report file: " + path)
		return null
	var data: Dictionary = parsed
	if int(data.get("schema_version", -1)) != 1:
		warnings.append("skipped incompatible report file: " + path)
		return null
	return MatchReportData.new().from_dict(data)


func _atomic_write(path: String, content: String) -> bool:
	var tmp_path: String = path + ".tmp"
	var bak_path: String = path + ".bak"
	var tmp_file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if tmp_file == null:
		return false
	tmp_file.store_string(content)
	tmp_file.flush()
	tmp_file.close()
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(bak_path):
			DirAccess.remove_absolute(bak_path)
		DirAccess.rename_absolute(path, bak_path)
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

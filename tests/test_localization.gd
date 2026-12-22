extends GutTest

var _prior_locale: String = "en"
var _temp_root: String = ""


func before_each() -> void:
	_prior_locale = TranslationServer.get_locale()
	LocaleManager.clear_missing_key_warnings()
	_temp_root = "user://test_locale_%d_%d" % [Time.get_ticks_usec(), randi()]
	DirAccess.make_dir_recursive_absolute(_temp_root)


func after_each() -> void:
	TranslationServer.set_locale(_prior_locale)
	LocaleManager.clear_missing_key_warnings()
	_remove_dir_recursive(_temp_root)


func test_os_locale_detection_and_normalization() -> void:
	assert_eq(LocaleManager.normalize_locale("es-MX"), "es")
	assert_eq(LocaleManager.normalize_locale(" ES_es "), "es")
	assert_eq(LocaleManager.normalize_locale("en-US"), "en")
	assert_eq(LocaleManager.normalize_locale("fr_FR"), "")
	assert_eq(LocaleManager.detect_os_locale("es-MX"), "es")
	assert_eq(LocaleManager.detect_os_locale("es_ES"), "es")
	assert_eq(LocaleManager.detect_os_locale("fr_FR"), "en")


func test_bootstrap_uses_os_when_missing_and_respects_saved_en() -> void:
	var repo: SaveRepository = _make_repo()
	assert_false(repo.has_locale_settings())
	assert_eq(LocaleManager.bootstrap_locale(repo, "es-MX"), "es")
	assert_eq(TranslationServer.get_locale(), "es")

	var settings: LocaleSettingsData = LocaleSettingsData.new()
	settings.locale = "en"
	assert_true(repo.save_locale_settings(settings).ok)
	assert_true(repo.has_locale_settings())
	assert_eq(LocaleManager.bootstrap_locale(repo, "es-MX"), "en")
	assert_eq(TranslationServer.get_locale(), "en")


func test_save_repository_locale_round_trip_and_rejects_invalid() -> void:
	var repo: SaveRepository = _make_repo()
	assert_null(repo.load_locale_settings())

	var valid: LocaleSettingsData = LocaleSettingsData.new()
	valid.locale = "es"
	var ok_result: SaveResultData = repo.save_locale_settings(valid)
	assert_true(ok_result.ok)

	var loaded: LocaleSettingsData = repo.load_locale_settings()
	assert_not_null(loaded)
	assert_eq(loaded.schema_version, LocaleSettingsData.SCHEMA_VERSION)
	assert_eq(loaded.locale, "es")

	var bad_locale: LocaleSettingsData = LocaleSettingsData.new()
	bad_locale.locale = "xx"
	assert_false(repo.save_locale_settings(bad_locale).ok)

	var bad_schema: LocaleSettingsData = LocaleSettingsData.new()
	bad_schema.schema_version = 99
	bad_schema.locale = "es"
	assert_false(repo.save_locale_settings(bad_schema).ok)
	assert_false(repo.save_locale_settings(null).ok)


func test_empty_locale_settings_falls_back_to_en() -> void:
	var repo: SaveRepository = _make_repo()
	var path: String = _temp_root.path_join("settings").path_join("locale_settings.json")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("")
	file.close()
	var loaded: LocaleSettingsData = repo.load_locale_settings()
	assert_not_null(loaded)
	assert_eq(loaded.locale, "en")


func test_corrupt_locale_settings_falls_back_to_en() -> void:
	var repo: SaveRepository = _make_repo()
	var path: String = _temp_root.path_join("settings").path_join("locale_settings.json")

	for raw: String in [
		"{not valid json",
		'{"schema_version": 2, "locale": "es"}',
		'{"schema_version": 1, "locale": "xx"}',
	]:
		var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		file.store_string(raw)
		file.close()
		var loaded: LocaleSettingsData = repo.load_locale_settings()
		assert_not_null(loaded)
		assert_eq(loaded.locale, "en")


func test_locale_manager_apply_locale_and_reject_unsupported() -> void:
	var repo: SaveRepository = _make_repo()
	assert_true(LocaleManager.apply_locale("es", repo))
	assert_eq(TranslationServer.get_locale(), "es")
	assert_eq(repo.load_locale_settings().locale, "es")

	assert_false(LocaleManager.apply_locale("xx", repo))
	assert_eq(TranslationServer.get_locale(), "es")


func test_translate_fallback_missing_key_and_single_pass_params() -> void:
	assert_true(LocaleManager.apply_locale("en", null))
	assert_eq(LocaleManager.translate("ui.common.cancel"), "Cancel")
	assert_true(LocaleManager.apply_locale("es", null))
	assert_eq(LocaleManager.translate("ui.common.cancel"), "Cancelar")

	assert_eq(LocaleManager.translate("ui.nonexistent.test_key"), "ui.nonexistent.test_key")
	assert_eq(LocaleManager.translate("ui.nonexistent.test_key"), "ui.nonexistent.test_key")
	assert_eq(LocaleManager._warned_missing_keys.size(), 1)

	var formatted: String = LocaleManager.translate(
		"ui.errors.could_not_save", {"detail": "{other} detail"}
	)
	assert_true(formatted.contains("{other} detail"))


func test_translations_csv_integrity() -> void:
	var csv_path: String = "res://data/locales/translations.csv"
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(csv_path)
	assert_gt(bytes.size(), 0)
	if bytes.size() >= 3:
		var has_bom: bool = bytes[0] == 0xEF and bytes[1] == 0xBB and bytes[2] == 0xBF
		assert_false(has_bom, "translations.csv must not contain a UTF-8 BOM")
	assert_eq(bytes.find(13), -1, "translations.csv must use LF endings only")

	var file: FileAccess = FileAccess.open(csv_path, FileAccess.READ)
	assert_not_null(file)
	var header: PackedStringArray = file.get_csv_line(",")
	assert_eq(Array(header), ["keys", "en", "es"])

	var regex: RegEx = RegEx.new()
	regex.compile("\\{[a-z_][a-z0-9_]*\\}")
	var seen_keys: Dictionary = {}
	var row_count: int = 0
	while not file.eof_reached():
		var line: PackedStringArray = file.get_csv_line(",")
		if line.size() == 1 and line[0].is_empty():
			continue
		assert_eq(line.size(), 3, "CSV row must have 3 columns: %s" % str(line))
		var key: String = line[0]
		var en_val: String = line[1]
		var es_val: String = line[2]
		assert_false(key.is_empty(), "CSV key must not be empty")
		assert_false(seen_keys.has(key), "Duplicate CSV key: %s" % key)
		seen_keys[key] = true
		assert_false(en_val.is_empty(), "Empty en value for key: %s" % key)
		assert_false(es_val.is_empty(), "Empty es value for key: %s" % key)
		var en_tokens: Array[String] = _extract_tokens(regex, en_val)
		var es_tokens: Array[String] = _extract_tokens(regex, es_val)
		assert_eq(en_tokens, es_tokens, "Mismatched placeholders for key: %s" % key)
		row_count += 1
	file.close()
	assert_gt(row_count, 50)


func test_live_switch_updates_squad_tactics_screen_and_match_drawer() -> void:
	LocaleManager.apply_locale("en", null)
	var screen: SquadTacticsScreen = autofree(SquadTacticsScreen.new())
	screen.save_root_dir = _temp_root
	add_child(screen)
	await get_tree().process_frame

	var kickoff: ActionButton = screen.find_child("KickoffButton", true, false) as ActionButton
	var picker: OptionButton = screen.find_child("LanguageOption", true, false) as OptionButton
	assert_not_null(kickoff)
	assert_not_null(picker)
	assert_eq(kickoff.text, "KICKOFF")

	LocaleManager.apply_locale("es", null)
	await get_tree().process_frame
	assert_eq(kickoff.text, "SAQUE INICIAL")
	assert_eq(str(picker.get_item_metadata(picker.selected)), "es")

	var drawer: MatchDrawer = autofree(MatchDrawer.new())
	add_child(drawer)
	await get_tree().process_frame
	var tab_btn: ActionButton = drawer.find_child("DrawerTab_tactics", true, false) as ActionButton
	assert_eq(tab_btn.text, "Tácticas")
	LocaleManager.apply_locale("en", null)
	await get_tree().process_frame
	assert_eq(tab_btn.text, "Tactics")


func test_main_coordinator_restores_persisted_locale_after_picker_switch() -> void:
	LocaleManager.apply_locale("en", null)
	var screen: SquadTacticsScreen = autofree(SquadTacticsScreen.new())
	screen.save_root_dir = _temp_root
	add_child(screen)
	await get_tree().process_frame

	var picker: OptionButton = screen.find_child("LanguageOption", true, false) as OptionButton
	assert_not_null(picker)
	var es_idx: int = -1
	for i: int in range(picker.item_count):
		if str(picker.get_item_metadata(i)) == "es":
			es_idx = i
			break
	assert_gte(es_idx, 0)
	picker.select(es_idx)
	picker.item_selected.emit(es_idx)
	await get_tree().process_frame

	var repo: SaveRepository = _make_repo()
	assert_true(repo.has_locale_settings())
	assert_eq(repo.load_locale_settings().locale, "es")

	TranslationServer.set_locale("en")
	var coordinator: MainCoordinator = autofree(MainCoordinator.new())
	coordinator.save_root_dir = _temp_root
	add_child(coordinator)
	await get_tree().process_frame
	assert_eq(TranslationServer.get_locale(), "es")


func test_live_switch_updates_match_screen_and_design_gallery() -> void:
	LocaleManager.apply_locale("en", null)
	var match_scene: PackedScene = load("res://scenes/match_screen.tscn") as PackedScene
	var match_screen: MatchScreen = autofree(match_scene.instantiate() as MatchScreen)
	match_screen.save_root_dir = _temp_root
	add_child(match_screen)
	await get_tree().process_frame

	var mute_btn: ActionButton = match_screen.find_child("MuteButton", true, false) as ActionButton
	var match_picker: OptionButton = (
		match_screen.find_child("LanguageOption", true, false) as OptionButton
	)
	assert_not_null(mute_btn)
	assert_not_null(match_picker)
	assert_eq(mute_btn.auto_translate_mode, Node.AUTO_TRANSLATE_MODE_DISABLED)
	assert_eq(match_picker.auto_translate_mode, Node.AUTO_TRANSLATE_MODE_DISABLED)
	assert_eq(mute_btn.text, "Mute")

	var gallery_scene: PackedScene = load("res://scenes/design_gallery.tscn") as PackedScene
	var gallery: Control = autofree(gallery_scene.instantiate() as Control)
	add_child(gallery)
	await get_tree().process_frame
	var managed_btn: ActionButton = null
	for child: Node in gallery.find_children("*", "ActionButton", true, false):
		var candidate: ActionButton = child as ActionButton
		if candidate != null and candidate.text == "Managed club":
			managed_btn = candidate
			break
	assert_not_null(managed_btn)

	LocaleManager.apply_locale("es", null)
	await get_tree().process_frame
	assert_eq(mute_btn.text, "Silenciar")
	assert_eq(str(match_picker.get_item_metadata(match_picker.selected)), "es")
	assert_eq(managed_btn.text, "Club dirigido")


func test_spanish_layout_bounds_and_narrow_touch_heights() -> void:
	LocaleManager.apply_locale("es", null)
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(800, 720)]:
		var vp: SubViewport = autofree(SubViewport.new())
		vp.size = size
		add_child(vp)
		var screen: SquadTacticsScreen = SquadTacticsScreen.new()
		screen.save_root_dir = _temp_root
		screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vp.add_child(screen)
		await get_tree().process_frame
		await get_tree().process_frame

		var bar: Control = screen.find_child("MatchBar", true, false) as Control
		assert_not_null(bar)
		var screen_rect: Rect2 = Rect2(Vector2.ZERO, Vector2(size))
		assert_true(
			screen_rect.grow(2.0).encloses(bar.get_global_rect()),
			"MatchBar overflows viewport %s: %s" % [size, bar.get_global_rect()]
		)
		if size.x < UiTokens.NARROW_BREAKPOINT_PX:
			var kickoff: Control = screen.find_child("KickoffButton", true, false) as Control
			var lang_opt: Control = screen.find_child("LanguageOption", true, false) as Control
			assert_gte(kickoff.size.y, 44.0)
			assert_gte(lang_opt.size.y, 44.0)
		vp.free()


func test_sim_and_data_have_no_localization_references() -> void:
	var tr_regex: RegEx = RegEx.new()
	tr_regex.compile("\\btr\\s*\\(")
	for dir_path: String in ["res://src/sim", "res://src/data"]:
		var files: Array[String] = _collect_gd_files(dir_path)
		assert_gt(files.size(), 0)
		for path: String in files:
			var text: String = FileAccess.get_file_as_string(path)
			assert_false(text.contains("TranslationServer"), "Found TranslationServer in %s" % path)
			assert_false(text.contains("LocaleManager"), "Found LocaleManager in %s" % path)
			assert_null(tr_regex.search(text), "Found tr() call in %s" % path)


func _make_repo() -> SaveRepository:
	var repo: SaveRepository = SaveRepository.new()
	repo.init(_temp_root)
	return repo


func _extract_tokens(regex: RegEx, text: String) -> Array[String]:
	var tokens: Array[String] = []
	for m: RegExMatch in regex.search_all(text):
		var token: String = m.get_string()
		if not tokens.has(token):
			tokens.append(token)
	tokens.sort()
	return tokens


func _collect_gd_files(dir_path: String) -> Array[String]:
	var results: Array[String] = []
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return results
	dir.list_dir_begin()
	var name: String = dir.get_next()
	while not name.is_empty():
		if not name.begins_with("."):
			var full: String = dir_path.path_join(name)
			if dir.current_is_dir():
				results.append_array(_collect_gd_files(full))
			elif name.ends_with(".gd"):
				results.append(full)
		name = dir.get_next()
	dir.list_dir_end()
	return results


func _remove_dir_recursive(path: String) -> void:
	var dir: DirAccess = DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name: String = dir.get_next()
	while not name.is_empty():
		if not name.begins_with("."):
			var full: String = path.path_join(name)
			if dir.current_is_dir():
				_remove_dir_recursive(full)
			else:
				DirAccess.remove_absolute(full)
		name = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(path)

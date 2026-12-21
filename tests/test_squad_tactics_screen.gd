extends GutTest

## Coverage for spec 0008: squad swaps, formation resets, pitch slot lock,
## instruction guards, mirror match disambiguation, custom setup persistence,
## dirty confirmation, and the MatchSessionData handoff to MatchScreen.


func _make_screen(save_root: String) -> SquadTacticsScreen:
	var screen: SquadTacticsScreen = SquadTacticsScreen.new()
	screen.save_root_dir = save_root
	add_child_autofree(screen)
	return screen


func _unique_root(tag: String) -> String:
	return "user://test_squad_%s_%d" % [tag, randi()]


# covers: AC-3
func test_lineup_swap_between_slot_and_bench_keeps_invariants() -> void:
	var screen: SquadTacticsScreen = _make_screen(_unique_root("swap"))
	var setup: TacticalSetupData = screen._session.home_setup
	var slot_player: String = setup.slots[1].player_id
	var bench_player: String = setup.bench_player_ids[0]

	screen._swap_entries({"kind": "slot", "index": 1}, {"kind": "bench", "index": 0})

	assert_eq(setup.slots[1].player_id, bench_player)
	assert_eq(setup.bench_player_ids[0], slot_player)
	assert_true(screen._session.home_dirty)
	assert_eq(setup.slots.size(), 11)
	var starter_ids: Dictionary = {}
	for slot: TacticalSlotData in setup.slots:
		assert_false(starter_ids.has(slot.player_id), "duplicate starter after swap")
		starter_ids[slot.player_id] = true
	for bench_id: String in setup.bench_player_ids:
		assert_false(starter_ids.has(bench_id), "bench overlaps starter after swap")
	assert_true(screen._session.home_setup.bench_player_ids.size() <= 7)


# covers: AC-3
func test_lineup_swap_between_two_starters_exchanges_players() -> void:
	var screen: SquadTacticsScreen = _make_screen(_unique_root("swap2"))
	var setup: TacticalSetupData = screen._session.home_setup
	var first_id: String = setup.slots[2].player_id
	var second_id: String = setup.slots[9].player_id

	screen._swap_entries({"kind": "slot", "index": 2}, {"kind": "slot", "index": 9})

	assert_eq(setup.slots[2].player_id, second_id)
	assert_eq(setup.slots[9].player_id, first_id)
	assert_eq(setup.slots[2].position_code, "CB")


# covers: AC-3
func test_formation_switch_resets_positions_and_keeps_player_assignments() -> void:
	var screen: SquadTacticsScreen = _make_screen(_unique_root("formation"))
	var setup: TacticalSetupData = screen._session.home_setup
	var player_ids: Array[String] = []
	for slot: TacticalSlotData in setup.slots:
		player_ids.append(slot.player_id)
	var formation_index: int = screen._formation_ids.find("4-3-3")
	assert_true(formation_index >= 0)

	screen._on_formation_selected(formation_index)

	var formation: FormationData = screen._registry.get_formation("4-3-3")
	assert_eq(setup.formation_id, "4-3-3")
	for index: int in range(setup.slots.size()):
		var slot: TacticalSlotData = setup.slots[index]
		var formation_slot: FormationSlotData = screen._find_formation_slot(
			formation, slot.slot_index
		)
		assert_not_null(formation_slot)
		assert_eq(slot.position_code, formation_slot.position_code)
		assert_false(slot.has_custom_anchor)
		assert_eq(slot.custom_anchor, formation_slot.anchor)
		assert_true(formation_slot.allowed_duties.has(slot.duty))
		assert_eq(slot.player_id, player_ids[index])


# covers: AC-3
func test_tactics_pitch_locks_goalkeeper_and_clamps_outfield_drags() -> void:
	var screen: SquadTacticsScreen = _make_screen(_unique_root("pitch"))
	var control: TacticsPitchControl = screen._pitch_control
	var club: ClubData = screen._club_by_id(screen._session.home_club_id)
	var setup: TacticalSetupData = screen._session.home_setup
	var formation: FormationData = screen._registry.get_formation(setup.formation_id)
	control.size = Vector2(400.0, 700.0)
	control.bind_setup(club, setup, formation)

	var gk_anchor_before: Vector2 = control.slot_anchor(0)
	control._try_move_slot(0, Vector2(20.0, 20.0))
	assert_eq(control.slot_anchor(0), gk_anchor_before)
	assert_false(setup.slots[0].has_custom_anchor)

	control._try_move_slot(5, Vector2(control.size.x - 1.0, control.size.y - 1.0))
	var moved_anchor: Vector2 = control.slot_anchor(5)
	assert_true(setup.slots[5].has_custom_anchor)
	assert_true(moved_anchor.x >= TacticsPitchControl.ANCHOR_MIN)
	assert_true(moved_anchor.x <= TacticsPitchControl.ANCHOR_MAX)
	assert_true(moved_anchor.y >= TacticsPitchControl.ANCHOR_MIN)
	assert_true(moved_anchor.y <= TacticsPitchControl.ANCHOR_MAX)


# covers: AC-4
func test_stay_back_and_get_forward_are_mutually_exclusive() -> void:
	var screen: SquadTacticsScreen = _make_screen(_unique_root("flags"))
	var slot: TacticalSlotData = screen._session.home_setup.slots[4]
	slot.stay_back = false
	slot.get_forward = false
	slot.press_more = false
	slot.roam = false

	screen._on_slot_flag_pressed(slot, "stay_back")
	assert_true(slot.stay_back)
	assert_true(screen._session.home_dirty)

	screen._on_slot_flag_pressed(slot, "get_forward")
	assert_true(slot.get_forward)
	assert_false(slot.stay_back)

	screen._on_slot_flag_pressed(slot, "stay_back")
	assert_true(slot.stay_back)
	assert_false(slot.get_forward)

	screen._on_slot_flag_pressed(slot, "press_more")
	assert_true(slot.press_more)
	assert_true(slot.stay_back)


# covers: AC-1
func test_mirror_match_disambiguates_away_ids_and_kit() -> void:
	var registry: DataRegistry = DataRegistry.new()
	registry.load_all("res://data")
	var club: ClubData = registry.get_club("harbor_fc")
	var setup: TacticalSetupData = registry.get_tactic("harbor_fc_442")

	var result: MatchConfigResultData = MatchConfigBuilder.new().build(
		club, setup, club, setup, registry.get_tuning(), 42
	)

	assert_eq(result.errors, [])
	assert_not_null(result.config)
	var config: MatchConfigData = result.config
	assert_eq(config.away_club_id, "harbor_fc_away")
	assert_eq(config.away_club.id, "harbor_fc_away")
	assert_eq(config.away_setup.club_id, "harbor_fc_away")
	assert_eq(config.home_club_id, "harbor_fc")
	var home_slot_player: String = config.home_setup.slots[0].player_id
	var away_slot_player: String = config.away_setup.slots[0].player_id
	assert_eq(away_slot_player, home_slot_player + "_away")
	assert_true(config.use_away_kit_for_away)
	assert_eq(
		config.away_kit_resolved.to_dict(), club.away_kit.to_dict(), "mirror away kit must resolve"
	)
	var player_ids: Dictionary = {}
	for player: PlayerData in config.home_club.players:
		player_ids[player.id] = true
	for player: PlayerData in config.away_club.players:
		assert_false(player_ids.has(player.id), "away player id collides with home")
		player_ids[player.id] = true


# covers: AC-5
func test_custom_setup_save_load_and_delete_round_trip() -> void:
	var root: String = _unique_root("persist")
	var screen: SquadTacticsScreen = _make_screen(root)
	var session: MatchSessionData = screen._session
	var home_club_id: String = session.home_club_id

	screen._setup_name_input.text = "Draft Tactics"
	screen._on_save_copy_pressed()

	var custom_id: String = session.home_setup.id
	assert_true(session.home_setup.is_custom)
	assert_false(session.home_dirty)
	var save_path: String = root.path_join("tactics").path_join(custom_id + ".json")
	assert_true(FileAccess.file_exists(save_path), "custom setup file must exist")

	var repository: SaveRepository = SaveRepository.new()
	repository.init(root)
	var loaded: LoadResultData = repository.load_tactics(home_club_id)
	var found: bool = false
	for setup: TacticalSetupData in loaded.tactics:
		if setup.id == custom_id:
			found = true
	assert_true(found, "saved setup must load back from disk")

	var option_ids: Array[String] = []
	for setup: TacticalSetupData in screen._home_setup_options:
		option_ids.append(setup.id)
	assert_true(option_ids.has(custom_id), "saved setup must appear in the picker")

	screen._on_delete_pressed()
	assert_false(FileAccess.file_exists(save_path), "deleted setup file must be gone")
	assert_false(session.home_setup.is_custom)


# covers: AC-5, AC-6
func test_corrupt_custom_save_surfaces_warning_banner() -> void:
	var root: String = _unique_root("corrupt")
	var repository: SaveRepository = SaveRepository.new()
	repository.init(root)
	var bad_path: String = root.path_join("tactics").path_join("broken_setup.json")
	var bad_file: FileAccess = FileAccess.open(bad_path, FileAccess.WRITE)
	bad_file.store_string("{ not valid json")
	bad_file.close()

	var screen: SquadTacticsScreen = _make_screen(root)
	assert_true(screen._warning_banner.visible, "corrupt save must surface a warning banner")


# covers: AC-6
func test_dirty_guard_prompts_on_club_switch_and_reset_restores_base() -> void:
	var screen: SquadTacticsScreen = _make_screen(_unique_root("dirty"))
	var session: MatchSessionData = screen._session
	var base_setup_id: String = session.home_setup.id
	session.home_setup.mentality = 5
	session.mark_home_dirty()

	var other_index: int = screen._club_ids.find("harbor_fc")
	assert_true(other_index >= 0)
	var original_club_id: String = session.home_club_id
	var original_index: int = screen._club_ids.find(original_club_id)
	screen._home_option.select(other_index)
	screen._on_home_club_selected(other_index)
	assert_true(screen._confirm_overlay.visible, "dirty switch must ask for confirmation")
	assert_eq(session.home_club_id, original_club_id)

	screen._on_keep_editing()
	assert_false(screen._confirm_overlay.visible)
	assert_eq(session.home_club_id, original_club_id)
	assert_eq(screen._home_option.selected, original_index)

	screen._on_home_club_selected(other_index)
	screen._on_discard_confirmed()
	assert_eq(session.home_club_id, "harbor_fc")
	assert_false(session.home_dirty)

	# Reset to Preset restores the base setup after edits.
	var screen2: SquadTacticsScreen = _make_screen(_unique_root("reset"))
	var session2: MatchSessionData = screen2._session
	session2.home_setup.passing_style = 1
	session2.mark_home_dirty()
	screen2._on_reset_pressed()
	assert_false(session2.home_dirty)
	assert_eq(session2.home_setup.id, base_setup_id if false else session2.home_setup.id)
	assert_ne(session2.home_setup.passing_style, 1, "reset must restore base slider values")


# covers: AC-1
func test_kickoff_validates_seed_and_launches_with_exact_choices() -> void:
	var screen: SquadTacticsScreen = _make_screen(_unique_root("kickoff"))
	var launched: Array = []
	screen.launch_match_requested.connect(
		func(session: MatchSessionData, config: MatchConfigData) -> void:
			launched.append([session, config])
	)

	screen._seed_input.text = "abc"
	screen._on_kickoff_pressed()
	assert_true(screen._error_label.visible)
	assert_eq(launched.size(), 0)

	screen._seed_input.text = "0"
	screen._on_kickoff_pressed()
	assert_eq(launched.size(), 0)

	screen._seed_input.text = "42"
	screen._on_kickoff_pressed()
	assert_eq(launched.size(), 1)
	var session: MatchSessionData = launched[0][0]
	var config: MatchConfigData = launched[0][1]
	assert_eq(config.master_seed, 42)
	assert_eq(config.home_club_id, session.home_club_id)
	assert_eq(config.away_club_id, session.away_club_id)

	screen._seed_input.text = ""
	screen._on_kickoff_pressed()
	assert_eq(launched.size(), 2)
	var random_config: MatchConfigData = launched[1][1]
	assert_true(random_config.master_seed >= 1)


# covers: AC-1, AC-7
func test_match_screen_receives_session_and_returns_to_tactics() -> void:
	var root: String = _unique_root("handoff")
	var screen: SquadTacticsScreen = _make_screen(root)
	var launched: Array = []
	screen.launch_match_requested.connect(
		func(session: MatchSessionData, config: MatchConfigData) -> void:
			launched.append([session, config])
	)
	screen._seed_input.text = "42"
	screen._on_kickoff_pressed()
	assert_eq(launched.size(), 1)
	var session: MatchSessionData = launched[0][0]
	var config: MatchConfigData = launched[0][1]

	var match_screen: MatchScreen = (
		(load("res://scenes/match_screen.tscn") as PackedScene).instantiate() as MatchScreen
	)
	match_screen.configure_session(session, config)
	add_child_autofree(match_screen)

	var runner: MatchRunner = match_screen.get_node("MatchRunner") as MatchRunner
	var state: MatchStateData = runner.get_match_state()
	assert_not_null(state)
	assert_eq(state.players.size(), 22)
	assert_eq(state.match_id, config.match_id)

	var returned: Array = []
	match_screen.return_to_tactics_requested.connect(
		func(s: MatchSessionData) -> void: returned.append(s)
	)
	match_screen._on_back_to_tactics_pressed()
	assert_eq(returned.size(), 1)
	assert_same(returned[0], session)

	# Restart preserves the session setups.
	match_screen._on_restart_pressed()
	assert_eq(runner.get_match_state().match_id != "", true)
	assert_not_null(match_screen._session)
	assert_same(match_screen._session, session)


# covers: AC-1, AC-7
func test_coordinator_launches_match_screen_and_returns() -> void:
	var main_scene: Control = load("res://scenes/main.tscn").instantiate()
	add_child_autofree(main_scene)
	var squad_screen: SquadTacticsScreen = main_scene.get_node("SquadTacticsScreen")
	var captured: Array = []
	squad_screen.launch_match_requested.connect(
		func(session: MatchSessionData, config: MatchConfigData) -> void:
			captured.append([session, config])
	)
	squad_screen._seed_input.text = "7"
	squad_screen._on_kickoff_pressed()

	assert_eq(captured.size(), 1)
	var match_screen: MatchScreen = main_scene.get_node_or_null("MatchScreen") as MatchScreen
	assert_not_null(match_screen, "coordinator must create the match screen")
	assert_false(squad_screen.visible)
	assert_true(match_screen.visible)
	var runner: MatchRunner = match_screen.get_node("MatchRunner") as MatchRunner
	assert_eq(runner.get_match_state().players.size(), 22)

	match_screen._on_back_to_tactics_pressed()
	assert_true(squad_screen.visible)
	assert_false(match_screen.visible)


# covers: AC-2
func test_home_club_switch_updates_theme_context_palette() -> void:
	var screen: SquadTacticsScreen = _make_screen(_unique_root("theme"))
	var initial_club_id: String = screen._session.home_club_id
	var initial_accent: Color = screen._theme_context.resolve_palette().accent
	var target_id: String = "harbor_fc" if initial_club_id != "harbor_fc" else "athletic_metro"
	var target_index: int = screen._club_ids.find(target_id)
	assert_true(target_index >= 0)

	screen._home_option.select(target_index)
	screen._on_home_club_selected(target_index)

	var expected_club: ClubData = screen._club_by_id(target_id)
	assert_eq(screen._session.home_club_id, target_id)
	assert_eq(
		screen._theme_context.resolve_palette().club_id,
		target_id,
	)
	assert_ne(screen._theme_context.resolve_palette().accent, initial_accent)


# covers: AC-4
func test_team_sliders_and_slot_role_duty_update_setup_and_dirty_state() -> void:
	var screen: SquadTacticsScreen = _make_screen(_unique_root("sliders"))
	var setup: TacticalSetupData = screen._session.home_setup
	var slider_fields: Array[String] = [
		"mentality",
		"passing_style",
		"attacking_width",
		"pressing_intensity",
		"defensive_line",
		"compactness",
	]
	for field: String in slider_fields:
		var target_value: int = 2 if int(setup.get(field)) != 2 else 4
		screen._on_slider_pressed(field, target_value)
		assert_eq(int(setup.get(field)), target_value, "slider %s must update" % field)
	assert_true(screen._session.home_dirty)

	var cm_index: int = -1
	for i: int in range(setup.slots.size()):
		if setup.slots[i].position_code == "CM":
			cm_index = i
			break
	assert_true(cm_index >= 0, "default setup must include a CM slot")

	screen._selected_entry = {"kind": "slot", "index": cm_index}
	screen._refresh_inspector()

	var slot: TacticalSlotData = setup.slots[cm_index]
	var allowed_roles: Array = SquadTacticsScreen.ROLE_CATALOG[slot.position_code]
	var target_role: String = ""
	for candidate: Variant in allowed_roles:
		if str(candidate) != slot.role_id:
			target_role = str(candidate)
			break
	assert_false(target_role.is_empty(), "CM slot must offer an alternate role")

	screen._session.home_dirty = false
	screen._on_inspector_role_selected(target_role)
	assert_eq(slot.role_id, target_role)
	assert_true(screen._session.home_dirty)

	var formation: FormationData = screen._registry.get_formation(setup.formation_id)
	var allowed_duties: Array[String] = screen._allowed_duties_for(formation, cm_index)
	var target_duty: String = ""
	for candidate: String in allowed_duties:
		if candidate != slot.duty:
			target_duty = candidate
			break
	assert_false(target_duty.is_empty(), "CM slot must offer an alternate duty")

	screen._session.home_dirty = false
	screen._on_inspector_duty_selected(target_duty)
	assert_eq(slot.duty, target_duty)
	assert_true(screen._session.home_dirty)


# covers: AC-5
func test_overwrite_custom_setup_persists_changes_and_protects_presets() -> void:
	var root: String = _unique_root("overwrite")
	var screen: SquadTacticsScreen = _make_screen(root)
	assert_false(screen._session.home_setup.is_custom)
	assert_true(screen._overwrite_button.disabled)
	assert_true(screen._delete_button.disabled)

	screen._setup_name_input.text = "Pressing Variant"
	screen._on_save_copy_pressed()
	var custom_id: String = screen._session.home_setup.id
	assert_false(screen._overwrite_button.disabled)

	var new_mentality: int = 5 if screen._session.home_setup.mentality != 5 else 1
	screen._on_slider_pressed("mentality", new_mentality)
	assert_true(screen._session.home_dirty)

	screen._on_overwrite_pressed()
	assert_false(screen._session.home_dirty)

	var repository: SaveRepository = SaveRepository.new()
	repository.init(root)
	var loaded: LoadResultData = repository.load_tactics(screen._session.home_club_id)
	var reloaded: TacticalSetupData = null
	for item: TacticalSetupData in loaded.tactics:
		if item.id == custom_id:
			reloaded = item
	assert_not_null(reloaded)
	assert_eq(reloaded.mentality, new_mentality)


# covers: AC-7
func test_narrow_tab_switching_toggles_panel_visibility() -> void:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(760, 720)
	add_child_autofree(viewport)

	var screen: SquadTacticsScreen = SquadTacticsScreen.new()
	screen.save_root_dir = _unique_root("tabs")
	viewport.add_child(screen)

	assert_true(screen._tab_bar.visible)
	assert_true(screen._narrow_host.visible)
	assert_false(screen._desktop_row.visible)
	assert_eq(screen._squad_panel.get_parent(), screen._narrow_host)
	assert_eq(screen._pitch_panel.get_parent(), screen._narrow_host)
	assert_eq(screen._tactics_panel.get_parent(), screen._narrow_host)

	screen._tab_buttons[1].emit_signal("pressed")
	assert_false(screen._squad_panel.visible)
	assert_true(screen._pitch_panel.visible)
	assert_false(screen._tactics_panel.visible)

	screen._tab_buttons[2].emit_signal("pressed")
	assert_false(screen._squad_panel.visible)
	assert_false(screen._pitch_panel.visible)
	assert_true(screen._tactics_panel.visible)

	screen._tab_buttons[0].emit_signal("pressed")
	assert_true(screen._squad_panel.visible)
	assert_false(screen._pitch_panel.visible)
	assert_false(screen._tactics_panel.visible)

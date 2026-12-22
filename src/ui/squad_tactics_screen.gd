# gdlint: disable=max-file-lines
class_name SquadTacticsScreen
extends Control

## Pre match squad selection and tactics workspace. Hosts club and opponent
## pickers, squad swaps, formation presets, an interactive tactics pitch,
## six team sliders, per slot instructions, and SaveRepository persistence,
## then hands a MatchSessionData plus MatchConfigData to the match screen.

signal launch_match_requested(session: MatchSessionData, config: MatchConfigData)

const ROLE_CATALOG: Dictionary = TacticalSetupData.ROLE_CATALOG
const MUTUALLY_EXCLUSIVE_FLAGS: Array[String] = TacticalSetupData.MUTUALLY_EXCLUSIVE_FLAGS
const SEED_MAX: int = 2147483646

var save_root_dir: String = "user://"

var _registry: DataRegistry = null
var _save_repository: SaveRepository = null
var _theme_context: UiThemeContext = null
var _theme: Theme = null
var _pending_session: MatchSessionData = null

var _session: MatchSessionData = null
var _clubs: Array[ClubData] = []
var _club_ids: Array[String] = []
var _formations: Array[FormationData] = []
var _formation_ids: Array[String] = []
var _home_setup_options: Array[TacticalSetupData] = []
var _away_setup_options: Array[TacticalSetupData] = []
var _reserve_ids: Array[String] = []
var _entry_buttons: Dictionary = {}
var _slider_pills: Dictionary = {}
var _selected_entry: Dictionary = {}
var _narrow_mode: bool = false
var _layout_initialized: bool = false
var _narrow_tab_index: int = 0
var _guard_pending: Callable = Callable()
var _syncing_pickers: bool = false

var _shell: ResponsiveShell = null
var _view: SquadTacticsView = null
var _error_label: Label = null
var _warning_banner: PanelContainer = null
var _warning_label: Label = null
var _dirty_label: Label = null

var _home_option: OptionButton = null
var _away_option: OptionButton = null
var _away_setup_option: OptionButton = null
var _seed_input: LineEdit = null
var _kickoff_button: ActionButton = null

var _tab_bar: HBoxContainer = null
var _tab_buttons: Array[ActionButton] = []
var _desktop_row: HBoxContainer = null
var _narrow_host: MarginContainer = null
var _squad_panel: PanelCard = null
var _pitch_panel: PanelCard = null
var _tactics_panel: PanelCard = null
var _squad_box: VBoxContainer = null
var _pitch_control: TacticsPitchControl = null
var _formation_option: OptionButton = null
var _sliders_box: VBoxContainer = null
var _inspector_box: VBoxContainer = null
var _setup_option: OptionButton = null
var _setup_name_input: LineEdit = null
var _save_copy_button: ActionButton = null
var _overwrite_button: ActionButton = null
var _delete_button: ActionButton = null
var _reset_button: ActionButton = null
var _confirm_overlay: Control = null


func _ready() -> void:
	theme = UiTheme.build_theme()
	UiInputConfig.register_default_actions()
	_registry = DataRegistry.new()
	var load_result: LoadResultData = _registry.load_all("res://data")
	if not load_result.errors.is_empty():
		push_error("SquadTacticsScreen failed to load data: %s" % str(load_result.errors))
	_save_repository = SaveRepository.new()
	_save_repository.init(save_root_dir)
	_theme = theme
	_theme_context = UiThemeContext.new()
	_theme_context.set_screen_scope(UiThemeContext.MANAGED_CLUB)
	_theme_context.palette_changed.connect(_on_palette_changed)
	_build_ui()
	_bind_session(_pending_session)
	_pending_session = null
	get_viewport().size_changed.connect(_apply_responsive_mode)
	_apply_responsive_mode()


func configure_session(session: MatchSessionData) -> void:
	if not is_inside_tree():
		_pending_session = session
		return
	_bind_session(session)


func _bind_session(session: MatchSessionData) -> void:
	_clubs = _registry.list_clubs()
	_clubs.sort_custom(func(a: ClubData, b: ClubData) -> bool: return a.id < b.id)
	_club_ids.clear()
	for club: ClubData in _clubs:
		_club_ids.append(club.id)
	_formations = _registry.list_formations()
	_formation_ids.clear()
	for formation: FormationData in _formations:
		_formation_ids.append(formation.id)
	_session = session if session != null else _create_default_session()
	if _session == null:
		push_error("SquadTacticsScreen could not create a match session")
		return
	_view.populate_club_options(_clubs)
	_load_club_setup_options(_session.home_club_id, true)
	_load_club_setup_options(_session.away_club_id, false)
	SquadTacticsView.select_club_option(_home_option, _club_ids, _session.home_club_id)
	SquadTacticsView.select_club_option(_away_option, _club_ids, _session.away_club_id)
	SquadTacticsView.select_setup_option(
		_away_setup_option, _away_setup_options, _session.away_setup.id
	)
	SquadTacticsView.select_setup_option(_setup_option, _home_setup_options, _session.home_setup.id)
	_sync_formation_option()
	_seed_input.text = _session.seed_text
	_selected_entry = (
		SquadEntry.slot_entry(clampi(_session.selected_slot_index, 0, 10))
		if _session.selected_slot_index >= 0
		else {}
	)
	_theme_context.set_managed_club(_club_by_id(_session.home_club_id))
	_refresh_all()


func _create_default_session() -> MatchSessionData:
	if _clubs.is_empty() or _registry.get_tuning() == null:
		return null
	var session: MatchSessionData = MatchSessionData.new()
	session.home_club_id = _clubs[0].id
	session.away_club_id = _clubs[1 % _clubs.size()].id
	session.home_setup = _default_setup_for(session.home_club_id)
	session.away_setup = _default_setup_for(session.away_club_id)
	if session.home_setup == null or session.away_setup == null:
		return null
	session.base_home_setup = session.home_setup.clone()
	session.master_seed = _random_seed()
	session.seed_text = ""
	session.home_dirty = false
	session.selected_slot_index = 0
	return session


func _default_setup_for(club_id: String) -> TacticalSetupData:
	var club: ClubData = _club_by_id(club_id)
	if club == null:
		return null
	var options: Array[TacticalSetupData] = _registry.list_tactics_for_club(club_id)
	for setup: TacticalSetupData in options:
		if setup.id == club.default_setup_id:
			return setup.clone()
	return options[0].clone() if not options.is_empty() else null


func _club_by_id(club_id: String) -> ClubData:
	for club: ClubData in _clubs:
		if club.id == club_id:
			return club
	return _registry.get_club(club_id)


func _random_seed() -> int:
	return (randi() % SEED_MAX) + 1


# ---------------------------------------------------------------------------
# UI construction
# ---------------------------------------------------------------------------


func _build_ui() -> void:
	var background: ColorRect = ColorRect.new()
	background.color = UiTokens.BG_CANVAS
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	_shell = ResponsiveShell.new()
	_shell.name = "ResponsiveShell"
	_shell.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shell.set_nav_items([])
	add_child(_shell)

	var margin: MarginContainer = MarginContainer.new()
	margin.name = "WorkspaceMargin"
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, UiTokens.SPACE_3)
	_shell.get_content_container().add_child(margin)
	_view = SquadTacticsView.new()
	_view.name = "Workspace"
	_view.add_theme_constant_override("separation", UiTokens.SPACE_3)
	margin.add_child(_view)
	_view.build()
	_map_view_nodes()
	_connect_view_signals()
	_build_confirm_overlay()


func _map_view_nodes() -> void:
	_home_option = _view.home_option
	_away_option = _view.away_option
	_away_setup_option = _view.away_setup_option
	_seed_input = _view.seed_input
	_kickoff_button = _view.kickoff_button
	_error_label = _view.error_label
	_dirty_label = _view.dirty_label
	_warning_banner = _view.warning_banner
	_warning_label = _view.warning_label
	_tab_bar = _view.tab_bar
	_tab_buttons = _view.tab_buttons
	_desktop_row = _view.desktop_row
	_narrow_host = _view.narrow_host
	_squad_panel = _view.squad_panel
	_pitch_panel = _view.pitch_panel
	_tactics_panel = _view.tactics_panel
	_squad_box = _view.squad_box
	_pitch_control = _view.pitch_control
	_formation_option = _view.formation_option
	_sliders_box = _view.sliders_box
	_inspector_box = _view.inspector_box
	_setup_option = _view.setup_option
	_setup_name_input = _view.setup_name_input
	_save_copy_button = _view.save_copy_button
	_overwrite_button = _view.overwrite_button
	_delete_button = _view.delete_button
	_reset_button = _view.reset_button
	_slider_pills = _view.slider_pills


func _connect_view_signals() -> void:
	_view.home_club_selected.connect(_on_home_club_selected)
	_view.away_club_selected.connect(_on_away_club_selected)
	_view.away_setup_selected.connect(_on_away_setup_selected)
	_view.home_setup_selected.connect(_on_home_setup_selected)
	_view.formation_selected.connect(_on_formation_selected)
	_view.kickoff_pressed.connect(_on_kickoff_pressed)
	_view.narrow_tab_selected.connect(_on_narrow_tab_pressed)
	_view.slider_selected.connect(_on_slider_pressed)
	_view.save_copy_pressed.connect(_on_save_copy_pressed)
	_view.overwrite_pressed.connect(_on_overwrite_pressed)
	_view.delete_pressed.connect(_on_delete_pressed)
	_view.reset_pressed.connect(_on_reset_pressed)
	_view.discard_confirmed.connect(_on_discard_confirmed)
	_view.language_selected.connect(_on_language_selected)
	_view.pitch_slot_selected.connect(_on_pitch_slot_selected)
	_view.pitch_anchor_changed.connect(_on_slot_anchor_changed)
	_view.inspector_role_selected.connect(_on_inspector_role_selected)
	_view.inspector_duty_selected.connect(_on_inspector_duty_selected)
	_view.inspector_flag_toggled.connect(_on_inspector_flag_toggled)


func _build_confirm_overlay() -> void:
	_confirm_overlay = _view.build_confirm_overlay(_on_discard_confirmed, _on_keep_editing)
	add_child(_confirm_overlay)


func _make_label(text: String, font_size: int, color: Color) -> Label:
	return _view.make_label(text, font_size, color)


func _make_button(text: String) -> ActionButton:
	return _view.make_button(text)


func _on_palette_changed(palette: ClubThemePalette) -> void:
	if _theme != null:
		UiTheme.apply_club_palette(_theme, palette)
	if _shell != null:
		_shell.set_theme_palette(palette)
	if _view != null:
		_view.apply_palette(palette)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		if _view != null:
			_view.retranslate()
		if _session != null:
			_rebuild_squad_lists()
			_refresh_inspector()


func _on_language_selected(locale: String) -> void:
	LocaleManager.apply_locale(locale, _save_repository)


# ---------------------------------------------------------------------------
# Responsive layout
# ---------------------------------------------------------------------------


func _apply_responsive_mode() -> void:
	if _desktop_row == null or _narrow_host == null:
		return
	var narrow: bool = get_viewport_rect().size.x < UiTokens.NARROW_BREAKPOINT_PX
	if _layout_initialized and narrow == _narrow_mode:
		return
	_layout_initialized = true
	_narrow_mode = narrow
	if _view != null:
		_view.set_narrow_touch_heights(narrow)
	if narrow:
		_tab_bar.visible = true
		_narrow_host.visible = true
		_desktop_row.visible = false
		for panel: PanelCard in [_squad_panel, _pitch_panel, _tactics_panel]:
			if panel.get_parent() != _narrow_host:
				panel.reparent(_narrow_host)
		_show_narrow_tab(_narrow_tab_index)
	else:
		_tab_bar.visible = false
		_narrow_host.visible = false
		_desktop_row.visible = true
		for panel: PanelCard in [_squad_panel, _pitch_panel, _tactics_panel]:
			if panel.get_parent() != _desktop_row:
				panel.reparent(_desktop_row)
			panel.visible = true


func _on_narrow_tab_pressed(tab_index: int) -> void:
	_narrow_tab_index = tab_index
	_show_narrow_tab(tab_index)


func _show_narrow_tab(tab_index: int) -> void:
	var panels: Array[PanelCard] = [_squad_panel, _pitch_panel, _tactics_panel]
	for index: int in range(panels.size()):
		panels[index].visible = index == tab_index
	for index: int in range(_tab_buttons.size()):
		_tab_buttons[index].variant = (
			ActionButton.Variant.PRIMARY if index == tab_index else ActionButton.Variant.SECONDARY
		)


# ---------------------------------------------------------------------------
# Refresh
# ---------------------------------------------------------------------------


func _refresh_all() -> void:
	if _session == null:
		return
	_rebuild_squad_lists()
	_refresh_pitch()
	_refresh_sliders()
	_refresh_inspector()
	_refresh_setup_controls()
	_refresh_dirty_state()


func _refresh_dirty_state() -> void:
	_dirty_label.visible = _session.home_dirty


func _refresh_pitch() -> void:
	var club: ClubData = _club_by_id(_session.home_club_id)
	var formation: FormationData = _registry.get_formation(_session.home_setup.formation_id)
	_pitch_control.bind_setup(club, _session.home_setup, formation)
	if _session.selected_slot_index >= 0:
		_pitch_control.select_slot(_session.selected_slot_index)


func _rebuild_squad_lists() -> void:
	for child: Node in _squad_box.get_children():
		child.queue_free()
	_entry_buttons.clear()
	_reserve_ids.clear()
	if _session == null:
		return
	var club: ClubData = _club_by_id(_session.home_club_id)
	if club == null:
		return
	var used_ids: Dictionary = {}
	for slot: TacticalSlotData in _session.home_setup.slots:
		used_ids[slot.player_id] = true
	for bench_id: String in _session.home_setup.bench_player_ids:
		used_ids[bench_id] = true
	for player: PlayerData in club.players:
		if not used_ids.has(player.id):
			_reserve_ids.append(player.id)

	_squad_box.add_child(
		_make_label(
			LocaleManager.translate("ui.squad.starting_xi"), UiTokens.FONT_XS, UiTokens.TEXT_MUTED
		)
	)
	for slot: TacticalSlotData in _session.home_setup.slots:
		_squad_box.add_child(
			_make_entry_button(
				SquadEntry.slot_entry(slot.slot_index), SquadEntry.entry_text(club, slot)
			)
		)
	_squad_box.add_child(
		_make_label(
			LocaleManager.translate("ui.squad.bench"), UiTokens.FONT_XS, UiTokens.TEXT_MUTED
		)
	)
	for index: int in range(_session.home_setup.bench_player_ids.size()):
		_squad_box.add_child(
			_make_entry_button(
				SquadEntry.bench_entry(index),
				SquadEntry.player_text(club, _session.home_setup.bench_player_ids[index])
			)
		)
	if not _reserve_ids.is_empty():
		_squad_box.add_child(
			_make_label(
				LocaleManager.translate("ui.squad.reserves"), UiTokens.FONT_XS, UiTokens.TEXT_MUTED
			)
		)
		for reserve_id: String in _reserve_ids:
			_squad_box.add_child(
				_make_entry_button(
					SquadEntry.reserve_entry(reserve_id), SquadEntry.player_text(club, reserve_id)
				)
			)


func _make_entry_button(entry: Dictionary, text: String) -> ActionButton:
	var button: ActionButton = _make_button(text)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.set_meta("entry", entry)
	button.pressed.connect(_on_entry_pressed.bind(entry))
	_entry_buttons[SquadEntry.entry_key(entry)] = button
	_refresh_entry_button(entry)
	return button


func _refresh_entry_button(entry: Dictionary) -> void:
	var button: ActionButton = _entry_buttons.get(SquadEntry.entry_key(entry))
	if button == null:
		return
	button.variant = (
		ActionButton.Variant.PRIMARY
		if not _selected_entry.is_empty() and SquadEntry.same_entry(_selected_entry, entry)
		else ActionButton.Variant.GHOST
	)


func _refresh_selection() -> void:
	for button: ActionButton in _entry_buttons.values():
		var entry: Dictionary = button.get_meta("entry", {})
		if entry is Dictionary:
			_refresh_entry_button(entry)
	var slot_index: int = -1
	if str(_selected_entry.get("kind", "")) == "slot":
		slot_index = int(_selected_entry.get("index", -1))
	_pitch_control.select_slot(slot_index)
	_refresh_inspector()


func _refresh_sliders() -> void:
	for field: String in SquadTacticsView.SLIDER_FIELDS:
		var pills: Array = _slider_pills.get(field, [])
		for index: int in range(pills.size()):
			var pill: ActionButton = pills[index]
			pill.variant = (
				ActionButton.Variant.PRIMARY
				if _session != null and int(_session.home_setup.get(field)) == index + 1
				else ActionButton.Variant.SECONDARY
			)


func _refresh_inspector() -> void:
	_view.clear_slot_inspector()
	var slot: TacticalSlotData = _inspected_slot()
	if slot == null:
		return
	var slot_index: int = int(_selected_entry.get("index", -1))
	var player: PlayerData = SquadEntry.find_player(
		_club_by_id(_session.home_club_id), slot.player_id
	)
	var title: String = (
		LocaleManager
		. translate(
			"ui.squad.slot_title",
			{
				"index": slot_index + 1,
				"position": slot.position_code,
				"player": player.name if player != null else slot.player_id,
			}
		)
	)
	var roles: Array = ROLE_CATALOG.get(slot.position_code, [slot.role_id])
	var formation: FormationData = _registry.get_formation(_session.home_setup.formation_id)
	var allowed_duties: Array[String] = _allowed_duties_for(formation, slot_index)
	var flag_states: Dictionary = {}
	for flag: String in SquadTacticsView.SLOT_FLAGS:
		flag_states[flag] = bool(slot.get(flag))
	_view.show_slot_inspector(title, roles, slot.role_id, allowed_duties, slot.duty, flag_states)


func _inspected_slot() -> TacticalSlotData:
	if _session == null or _session.home_setup == null:
		return null
	if str(_selected_entry.get("kind", "")) != "slot":
		return null
	var slot_index: int = int(_selected_entry.get("index", -1))
	if slot_index < 0 or slot_index >= _session.home_setup.slots.size():
		return null
	return _session.home_setup.slots[slot_index]


func _on_inspector_role_selected(role_id: String) -> void:
	var slot: TacticalSlotData = _inspected_slot()
	if slot == null:
		return
	slot.role_id = role_id
	_session.mark_home_dirty()
	_refresh_dirty_state()


func _on_inspector_duty_selected(duty: String) -> void:
	var slot: TacticalSlotData = _inspected_slot()
	if slot == null:
		return
	slot.duty = duty
	_session.mark_home_dirty()
	_refresh_dirty_state()
	_refresh_inspector()


func _allowed_duties_for(formation: FormationData, slot_index: int) -> Array[String]:
	if formation == null:
		return []
	for formation_slot: FormationSlotData in formation.slots:
		if formation_slot.slot_index == slot_index:
			return formation_slot.allowed_duties
	return []


func _refresh_setup_controls() -> void:
	var is_custom: bool = (
		_session != null and _session.home_setup != null and _session.home_setup.is_custom
	)
	_overwrite_button.disabled = not is_custom
	_delete_button.disabled = not is_custom


# ---------------------------------------------------------------------------
# Squad selection and swaps
# ---------------------------------------------------------------------------


func _on_entry_pressed(entry: Dictionary) -> void:
	if _session == null:
		return
	if not _selected_entry.is_empty() and not SquadEntry.same_entry(_selected_entry, entry):
		_swap_entries(_selected_entry, entry)
		_selected_entry = entry
		_session.selected_slot_index = (
			int(entry.get("index", -1)) if str(entry.get("kind", "")) == "slot" else -1
		)
	elif SquadEntry.same_entry(_selected_entry, entry):
		_selected_entry = {}
		_session.selected_slot_index = -1
	else:
		_selected_entry = entry
		_session.selected_slot_index = (
			int(entry.get("index", -1)) if str(entry.get("kind", "")) == "slot" else -1
		)
	_refresh_selection()


func _on_pitch_slot_selected(slot_index: int) -> void:
	_selected_entry = SquadEntry.slot_entry(slot_index)
	_session.selected_slot_index = slot_index
	_refresh_selection()


func _on_slot_anchor_changed(_slot_index: int, _anchor: Vector2) -> void:
	if _session != null:
		_session.mark_home_dirty()
		_refresh_dirty_state()


func _entry_player_id(entry: Dictionary) -> String:
	if _session == null:
		return ""
	match str(entry.get("kind", "")):
		"slot":
			var slot_index: int = int(entry.get("index", -1))
			if slot_index >= 0 and slot_index < _session.home_setup.slots.size():
				return _session.home_setup.slots[slot_index].player_id
		"bench":
			var bench_index: int = int(entry.get("index", -1))
			if bench_index >= 0 and bench_index < _session.home_setup.bench_player_ids.size():
				return _session.home_setup.bench_player_ids[bench_index]
		"reserve":
			return str(entry.get("player_id", ""))
	return ""


func _assign_entry_player(entry: Dictionary, player_id: String) -> void:
	match str(entry.get("kind", "")):
		"slot":
			var slot_index: int = int(entry.get("index", -1))
			if slot_index >= 0 and slot_index < _session.home_setup.slots.size():
				_session.home_setup.slots[slot_index].player_id = player_id
		"bench":
			var bench_index: int = int(entry.get("index", -1))
			if bench_index >= 0 and bench_index < _session.home_setup.bench_player_ids.size():
				_session.home_setup.bench_player_ids[bench_index] = player_id
		# Reserves are implicit: the displaced player falls back into them.


func _swap_entries(first: Dictionary, second: Dictionary) -> void:
	var first_id: String = _entry_player_id(first)
	var second_id: String = _entry_player_id(second)
	if first_id.is_empty() or second_id.is_empty() or first_id == second_id:
		return
	_assign_entry_player(first, second_id)
	_assign_entry_player(second, first_id)
	_session.mark_home_dirty()
	_rebuild_squad_lists()
	_refresh_pitch()
	_refresh_selection()
	_refresh_dirty_state()


func _on_inspector_flag_toggled(flag: String) -> void:
	var slot: TacticalSlotData = _inspected_slot()
	if slot == null:
		return
	_on_slot_flag_pressed(slot, flag)


func _on_slot_flag_pressed(slot: TacticalSlotData, flag: String) -> void:
	var turning_on: bool = not bool(slot.get(flag))
	if turning_on and flag in MUTUALLY_EXCLUSIVE_FLAGS:
		for other: String in MUTUALLY_EXCLUSIVE_FLAGS:
			if other != flag:
				slot.set(other, false)
	slot.set(flag, turning_on)
	_session.mark_home_dirty()
	_refresh_dirty_state()
	_refresh_inspector()


# ---------------------------------------------------------------------------
# Formation, sliders, club and setup pickers
# ---------------------------------------------------------------------------


func _on_formation_selected(index: int) -> void:
	if _syncing_pickers or _session == null or index < 0 or index >= _formations.size():
		return
	if _formations[index].id == _session.home_setup.formation_id:
		return
	var formation: FormationData = _formations[index]
	_apply_formation_to_setup(_session.home_setup, formation)
	_session.mark_home_dirty()
	_refresh_all()


func _apply_formation_to_setup(setup: TacticalSetupData, formation: FormationData) -> void:
	setup.formation_id = formation.id
	for slot: TacticalSlotData in setup.slots:
		var formation_slot: FormationSlotData = _find_formation_slot(formation, slot.slot_index)
		if formation_slot == null:
			continue
		slot.position_code = formation_slot.position_code
		slot.has_custom_anchor = false
		slot.custom_anchor = formation_slot.anchor
		if not formation_slot.allowed_duties.has(slot.duty):
			if formation_slot.allowed_duties.has("support"):
				slot.duty = "support"
			elif not formation_slot.allowed_duties.is_empty():
				slot.duty = formation_slot.allowed_duties[0]
		var roles: Array = ROLE_CATALOG.get(slot.position_code, [])
		if not roles.has(slot.role_id):
			slot.role_id = formation_slot.default_role_id


func _find_formation_slot(formation: FormationData, slot_index: int) -> FormationSlotData:
	if formation == null:
		return null
	for slot: FormationSlotData in formation.slots:
		if slot.slot_index == slot_index:
			return slot
	return null


func _on_slider_pressed(field: String, value: int) -> void:
	if _session == null:
		return
	_session.home_setup.set(field, value)
	_session.mark_home_dirty()
	_refresh_sliders()
	_refresh_dirty_state()


func _on_home_club_selected(index: int) -> void:
	if _syncing_pickers or _session == null or index < 0 or index >= _club_ids.size():
		return
	var club_id: String = _club_ids[index]
	if club_id == _session.home_club_id:
		SquadTacticsView.select_club_option(_home_option, _club_ids, club_id)
		return
	_guard_home_dirty(_apply_home_club.bind(club_id))


func _apply_home_club(club_id: String) -> void:
	_session.home_club_id = club_id
	_session.home_setup = _default_setup_for(club_id)
	_session.base_home_setup = (
		_session.home_setup.clone() if _session.home_setup != null else null
	)
	_session.home_dirty = false
	_session.selected_slot_index = 0
	_selected_entry = SquadEntry.slot_entry(0) if _session.home_setup != null else {}
	_load_club_setup_options(club_id, true)
	SquadTacticsView.select_club_option(_home_option, _club_ids, club_id)
	if _session.home_setup != null:
		SquadTacticsView.select_setup_option(
			_setup_option, _home_setup_options, _session.home_setup.id
		)
	_theme_context.set_managed_club(_club_by_id(club_id))
	_refresh_all()


func _on_away_club_selected(index: int) -> void:
	if _session == null or index < 0 or index >= _club_ids.size():
		return
	var club_id: String = _club_ids[index]
	_session.away_club_id = club_id
	var away_setup: TacticalSetupData = _default_setup_for(club_id)
	if away_setup != null:
		_session.away_setup = away_setup
	_load_club_setup_options(club_id, false)
	SquadTacticsView.select_club_option(_away_option, _club_ids, club_id)
	if _session.away_setup != null:
		SquadTacticsView.select_setup_option(
			_away_setup_option, _away_setup_options, _session.away_setup.id
		)


func _on_away_setup_selected(index: int) -> void:
	if _session == null or index < 0 or index >= _away_setup_options.size():
		return
	_session.away_setup = _away_setup_options[index].clone()
	SquadTacticsView.select_setup_option(
		_away_setup_option, _away_setup_options, _session.away_setup.id
	)


func _on_home_setup_selected(index: int) -> void:
	if _syncing_pickers or _session == null or index < 0 or index >= _home_setup_options.size():
		return
	var setup: TacticalSetupData = _home_setup_options[index]
	if setup.id == _session.home_setup.id:
		SquadTacticsView.select_setup_option(_setup_option, _home_setup_options, setup.id)
		return
	_guard_home_dirty(_load_home_setup.bind(setup))


func _load_home_setup(setup: TacticalSetupData) -> void:
	if setup == null:
		return
	_session.home_setup = setup.clone()
	_session.base_home_setup = _session.home_setup.clone()
	_session.home_dirty = false
	_session.selected_slot_index = 0
	_selected_entry = SquadEntry.slot_entry(0)
	_load_club_setup_options(_session.home_club_id, true)
	SquadTacticsView.select_setup_option(_setup_option, _home_setup_options, _session.home_setup.id)
	_sync_formation_option()
	_refresh_all()


func _load_club_setup_options(club_id: String, is_home: bool) -> void:
	var built_in: Array[TacticalSetupData] = _registry.list_tactics_for_club(club_id)
	var custom: Array[TacticalSetupData] = []
	var load_result: LoadResultData = _save_repository.load_tactics(club_id)
	if not load_result.warnings.is_empty():
		_show_warnings(load_result.warnings)
	for setup: TacticalSetupData in load_result.tactics:
		custom.append(setup)
	var merged: Array[TacticalSetupData] = []
	merged.append_array(built_in)
	merged.append_array(custom)
	merged.sort_custom(func(a: TacticalSetupData, b: TacticalSetupData) -> bool: return a.id < b.id)
	if is_home:
		_home_setup_options = merged
		_setup_option.clear()
		for setup: TacticalSetupData in merged:
			_setup_option.add_item(setup.name)
	else:
		_away_setup_options = merged
		_away_setup_option.clear()
		for setup: TacticalSetupData in merged:
			_away_setup_option.add_item(setup.name)


# ---------------------------------------------------------------------------
# Save, load, dirty guard, kickoff
# ---------------------------------------------------------------------------


func _guard_home_dirty(action: Callable) -> void:
	if _session != null and _session.home_dirty:
		_guard_pending = action
		_confirm_overlay.visible = true
	else:
		action.call()


func _on_discard_confirmed() -> void:
	_confirm_overlay.visible = false
	var action: Callable = _guard_pending
	_guard_pending = Callable()
	if action.is_valid():
		action.call()


func _on_save_copy_pressed() -> void:
	if _session == null:
		return
	var base_name: String = _setup_name_input.text.strip_edges()
	if base_name.is_empty():
		base_name = (
			"%s %s" % [_session.home_setup.name, LocaleManager.translate("ui.common.copy_suffix")]
		)
	var copy: TacticalSetupData = _session.home_setup.clone()
	copy.id = _unique_custom_id(SquadTacticsView.slugify(base_name))
	copy.name = base_name
	copy.is_custom = true
	copy.club_id = _session.home_club_id
	var result: SaveResultData = _save_repository.save_tactic(copy)
	if not result.errors.is_empty():
		_show_error(
			LocaleManager.translate(
				"ui.errors.could_not_save", {"detail": ", ".join(result.errors)}
			)
		)
		return
	_session.home_setup = copy
	_session.base_home_setup = copy.clone()
	_session.home_dirty = false
	_load_club_setup_options(_session.home_club_id, true)
	SquadTacticsView.select_setup_option(_setup_option, _home_setup_options, copy.id)
	_sync_formation_option()
	_refresh_all()


func _on_overwrite_pressed() -> void:
	if _session == null or not _session.home_setup.is_custom:
		return
	var result: SaveResultData = _save_repository.save_tactic(_session.home_setup)
	if not result.errors.is_empty():
		_show_error(
			LocaleManager.translate(
				"ui.errors.could_not_overwrite", {"detail": ", ".join(result.errors)}
			)
		)
		return
	_session.base_home_setup = _session.home_setup.clone()
	_session.home_dirty = false
	_refresh_dirty_state()


func _on_delete_pressed() -> void:
	if _session == null or not _session.home_setup.is_custom:
		return
	if not _save_repository.delete_tactic(_session.home_setup.id):
		_show_error(
			LocaleManager.translate("ui.errors.could_not_delete", {"id": _session.home_setup.id})
		)
		return
	var default_setup: TacticalSetupData = _default_setup_for(_session.home_club_id)
	if default_setup == null:
		return
	_load_home_setup(default_setup)


func _on_reset_pressed() -> void:
	if _session == null:
		return
	_session.reset_base_home_setup()
	_session.selected_slot_index = 0
	_selected_entry = SquadEntry.slot_entry(0)
	_load_club_setup_options(_session.home_club_id, true)
	SquadTacticsView.select_setup_option(_setup_option, _home_setup_options, _session.home_setup.id)
	_sync_formation_option()
	_refresh_all()


func _sync_formation_option() -> void:
	if _formation_option == null or _session == null or _session.home_setup == null:
		return
	_syncing_pickers = true
	_formation_option.clear()
	for formation: FormationData in _formations:
		_formation_option.add_item(formation.name)
	var index: int = _formation_ids.find(_session.home_setup.formation_id)
	_formation_option.select(index if index >= 0 else 0)
	_syncing_pickers = false


func _on_keep_editing() -> void:
	_confirm_overlay.visible = false
	_guard_pending = Callable()
	if _session == null:
		return
	_syncing_pickers = true
	SquadTacticsView.select_club_option(_home_option, _club_ids, _session.home_club_id)
	if _session.home_setup != null:
		SquadTacticsView.select_setup_option(
			_setup_option, _home_setup_options, _session.home_setup.id
		)
	_syncing_pickers = false


func _unique_custom_id(slug: String) -> String:
	# Truncate the base up front and reserve room for the numeric suffix so two
	# long names cannot collapse onto the same final ID and overwrite each other.
	const MAX_ID_LEN: int = 64
	const SUFFIX_RESERVE: int = 16
	var base: String = ("%s_%s" % [_session.home_club_id, slug]).substr(
		0, MAX_ID_LEN - SUFFIX_RESERVE
	)
	var candidate: String = base
	var suffix: int = 2
	var existing: Dictionary = {}
	for setup: TacticalSetupData in _home_setup_options:
		existing[setup.id] = true
	for tactic_id: Variant in _registry.tactics:
		existing[str(tactic_id)] = true
	while existing.has(candidate):
		candidate = ("%s_%d" % [base, suffix]).substr(0, MAX_ID_LEN)
		suffix += 1
	return candidate


func _show_warnings(warnings: Array[String]) -> void:
	if warnings.is_empty():
		return
	_warning_label.text = LocaleManager.translate(
		"ui.errors.save_warnings", {"detail": "; ".join(warnings)}
	)
	_warning_banner.visible = true


func _show_error(message: String) -> void:
	_error_label.text = message
	_error_label.visible = true


func _on_kickoff_pressed() -> void:
	if _session == null:
		return
	_error_label.visible = false
	var seed: int = _parse_seed()
	if seed < 0:
		_show_error(LocaleManager.translate("ui.errors.seed_invalid"))
		return
	var home_club: ClubData = _club_by_id(_session.home_club_id)
	var away_club: ClubData = _club_by_id(_session.away_club_id)
	if home_club == null or away_club == null:
		_show_error(LocaleManager.translate("ui.errors.select_clubs"))
		return
	var home_formation: FormationData = _registry.get_formation(_session.home_setup.formation_id)
	var away_formation: FormationData = _registry.get_formation(_session.away_setup.formation_id)
	var result: MatchConfigResultData = MatchConfigBuilder.new().build(
		home_club,
		_session.home_setup,
		away_club,
		_session.away_setup,
		_registry.get_tuning(),
		seed,
		home_formation,
		away_formation
	)
	if not result.errors.is_empty():
		_show_error(
			LocaleManager.translate(
				"ui.errors.cannot_kickoff", {"detail": "; ".join(result.errors)}
			)
		)
		return
	_session.master_seed = seed
	_session.seed_text = _seed_input.text.strip_edges()
	launch_match_requested.emit(_session, result.config)


func _parse_seed() -> int:
	var text: String = _seed_input.text.strip_edges()
	if text.is_empty():
		return _random_seed()
	var regex: RegEx = RegEx.new()
	regex.compile("^[0-9]+$")
	if regex.search(text) == null:
		return -1
	var value: int = text.to_int()
	return value if value >= 1 else -1

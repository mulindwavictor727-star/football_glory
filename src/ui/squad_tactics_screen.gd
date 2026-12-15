class_name SquadTacticsScreen
extends Control

## Pre match squad selection and tactics workspace. Hosts club and opponent
## pickers, squad swaps, formation presets, an interactive tactics pitch,
## six team sliders, per slot instructions, and SaveRepository persistence,
## then hands a MatchSessionData plus MatchConfigData to the match screen.

signal launch_match_requested(session: MatchSessionData, config: MatchConfigData)

const ROLE_CATALOG: Dictionary = {
	"GK": ["gk"],
	"CB": ["cb", "ball_playing_cb"],
	"FB": ["fb", "wing_back"],
	"DM": ["dm"],
	"CM": ["cm", "box_to_box", "am"],
	"AM": ["am", "inside_forward"],
	"W": ["winger", "inside_forward", "wing_back"],
	"ST": ["striker", "target_forward", "inside_forward"],
}
const SLIDER_FIELDS: Array[String] = [
	"mentality",
	"passing_style",
	"attacking_width",
	"pressing_intensity",
	"defensive_line",
	"compactness",
]
const SLIDER_LABELS: Dictionary = {
	"mentality": "MENTALITY",
	"passing_style": "PASSING",
	"attacking_width": "WIDTH",
	"pressing_intensity": "PRESSING",
	"defensive_line": "DEF LINE",
	"compactness": "COMPACT",
}
const SLOT_FLAGS: Array[String] = ["stay_back", "get_forward", "press_more", "roam"]
const SLOT_FLAG_LABELS: Dictionary = {
	"stay_back": "STAY BACK",
	"get_forward": "GET FORWARD",
	"press_more": "PRESS MORE",
	"roam": "ROAM",
}
const MUTUALLY_EXCLUSIVE_FLAGS: Array[String] = ["stay_back", "get_forward"]
const NARROW_TAB_LABELS: Array[String] = ["Squad", "Pitch", "Tactics"]
const SEED_MAX: int = 2147483646

var save_root_dir: String = "user://"

var _registry: DataRegistry = null
var _save_repository: SaveRepository = null
var _theme_context: UiThemeContext = null
var _theme: Theme = null
var _palette: ClubThemePalette = null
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
var _accent_buttons: Array[ActionButton] = []
var _selected_entry: Dictionary = {}
var _narrow_mode: bool = false
var _layout_initialized: bool = false
var _narrow_tab_index: int = 0
var _guard_pending: Callable = Callable()

var _shell: ResponsiveShell = null
var _scroll: ScrollContainer = null
var _workspace: VBoxContainer = null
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
	_session = session if session != null else _create_default_session()
	if _session == null:
		push_error("SquadTacticsScreen could not create a match session")
		return
	_clubs = _registry.list_clubs()
	_clubs.sort_custom(func(a: ClubData, b: ClubData) -> bool: return a.id < b.id)
	_club_ids.clear()
	for club: ClubData in _clubs:
		_club_ids.append(club.id)
	_formations = _registry.list_formations()
	_formation_ids.clear()
	for formation: FormationData in _formations:
		_formation_ids.append(formation.id)
	_populate_club_options()
	_load_club_setup_options(_session.home_club_id, true)
	_load_club_setup_options(_session.away_club_id, false)
	_select_club_option(_home_option, _session.home_club_id)
	_select_club_option(_away_option, _session.away_club_id)
	_select_setup_option(_away_setup_option, _away_setup_options, _session.away_setup.id)
	_select_setup_option(_setup_option, _home_setup_options, _session.home_setup.id)
	_sync_option(_formation_option, _formation_ids, _session.home_setup.formation_id)
	_seed_input.text = _session.seed_text
	_selected_entry = (
		_slot_entry(clampi(_session.selected_slot_index, 0, 10))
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


func _sync_option(option: OptionButton, ids: Array[String], selected_id: String) -> void:
	option.clear()
	for id: String in ids:
		option.add_item(id)
	var index: int = ids.find(selected_id)
	option.select(index if index >= 0 else 0)


func _populate_club_options() -> void:
	_home_option.clear()
	_away_option.clear()
	for club: ClubData in _clubs:
		_home_option.add_item(club.name)
		_away_option.add_item(club.name)


func _select_club_option(option: OptionButton, club_id: String) -> void:
	var index: int = _club_ids.find(club_id)
	option.select(index if index >= 0 else 0)


func _select_setup_option(
	option: OptionButton, setups: Array[TacticalSetupData], selected_id: String
) -> void:
	var index: int = -1
	for setup_index: int in range(setups.size()):
		if setups[setup_index].id == selected_id:
			index = setup_index
			break
	option.select(index if index >= 0 else 0)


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
	_workspace = VBoxContainer.new()
	_workspace.name = "Workspace"
	_workspace.add_theme_constant_override("separation", UiTokens.SPACE_3)
	margin.add_child(_workspace)

	_build_match_bar()
	_build_warning_banner()
	_build_stage()
	_build_confirm_overlay()


func _build_match_bar() -> void:
	var bar: PanelCard = PanelCard.new()
	bar.name = "MatchBar"
	_workspace.add_child(bar)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.SPACE_3)
	bar.add_child(row)

	row.add_child(_make_label("HOME", UiTokens.FONT_XS, UiTokens.TEXT_MUTED))
	_home_option = OptionButton.new()
	_home_option.name = "HomeClubOption"
	_home_option.custom_minimum_size = Vector2(160.0, 36.0)
	_home_option.item_selected.connect(_on_home_club_selected)
	row.add_child(_home_option)

	row.add_child(_make_label("AWAY", UiTokens.FONT_XS, UiTokens.TEXT_MUTED))
	_away_option = OptionButton.new()
	_away_option.name = "AwayClubOption"
	_away_option.custom_minimum_size = Vector2(160.0, 36.0)
	_away_option.item_selected.connect(_on_away_club_selected)
	row.add_child(_away_option)

	row.add_child(_make_label("AWAY SETUP", UiTokens.FONT_XS, UiTokens.TEXT_MUTED))
	_away_setup_option = OptionButton.new()
	_away_setup_option.name = "AwaySetupOption"
	_away_setup_option.custom_minimum_size = Vector2(180.0, 36.0)
	_away_setup_option.item_selected.connect(_on_away_setup_selected)
	row.add_child(_away_setup_option)

	row.add_child(_make_label("SEED", UiTokens.FONT_XS, UiTokens.TEXT_MUTED))
	_seed_input = LineEdit.new()
	_seed_input.name = "SeedInput"
	_seed_input.custom_minimum_size = Vector2(90.0, 36.0)
	_seed_input.placeholder_text = "random"
	row.add_child(_seed_input)

	_kickoff_button = _make_button("KICKOFF")
	_kickoff_button.name = "KickoffButton"
	_kickoff_button.pressed.connect(_on_kickoff_pressed)
	row.add_child(_kickoff_button)

	_error_label = _make_label("", UiTokens.FONT_SM, UiTokens.STATE_DANGER)
	_error_label.name = "ErrorLabel"
	_error_label.visible = false
	row.add_child(_error_label)

	_dirty_label = _make_label("UNSAVED CHANGES", UiTokens.FONT_XS, UiTokens.STATE_WARNING)
	_dirty_label.name = "DirtyLabel"
	_dirty_label.visible = false
	row.add_child(_dirty_label)


func _build_warning_banner() -> void:
	_warning_banner = PanelContainer.new()
	_warning_banner.name = "WarningBanner"
	_warning_banner.visible = false
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(UiTokens.STATE_WARNING, 0.12)
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.border_color = UiTokens.STATE_WARNING
	style.corner_radius_top_left = UiTokens.RADIUS_SM
	style.corner_radius_top_right = UiTokens.RADIUS_SM
	style.corner_radius_bottom_left = UiTokens.RADIUS_SM
	style.corner_radius_bottom_right = UiTokens.RADIUS_SM
	style.content_margin_left = UiTokens.SPACE_3
	style.content_margin_right = UiTokens.SPACE_3
	style.content_margin_top = UiTokens.SPACE_2
	style.content_margin_bottom = UiTokens.SPACE_2
	_warning_banner.add_theme_stylebox_override("panel", style)
	_workspace.add_child(_warning_banner)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.SPACE_3)
	_warning_banner.add_child(row)
	_warning_label = _make_label("", UiTokens.FONT_SM, UiTokens.TEXT_PRIMARY)
	_warning_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_warning_label)
	var dismiss: ActionButton = _make_button("DISMISS")
	dismiss.variant = ActionButton.Variant.GHOST
	dismiss.pressed.connect(func() -> void: _warning_banner.visible = false)
	row.add_child(dismiss)


func _build_stage() -> void:
	_tab_bar = HBoxContainer.new()
	_tab_bar.name = "NarrowTabs"
	_tab_bar.add_theme_constant_override("separation", UiTokens.SPACE_2)
	_tab_bar.visible = false
	_workspace.add_child(_tab_bar)
	for index: int in range(NARROW_TAB_LABELS.size()):
		var tab_index: int = index
		var button: ActionButton = _make_button(NARROW_TAB_LABELS[index])
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(0.0, 44.0)
		button.pressed.connect(_on_narrow_tab_pressed.bind(tab_index))
		_tab_buttons.append(button)
		_tab_bar.add_child(button)

	_desktop_row = HBoxContainer.new()
	_desktop_row.name = "DesktopRow"
	_desktop_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_desktop_row.add_theme_constant_override("separation", UiTokens.SPACE_3)
	_workspace.add_child(_desktop_row)

	_narrow_host = MarginContainer.new()
	_narrow_host.name = "NarrowHost"
	_narrow_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_narrow_host.visible = false
	for side: String in ["left", "right", "top", "bottom"]:
		_narrow_host.add_theme_constant_override("margin_" + side, UiTokens.SPACE_2)
	_workspace.add_child(_narrow_host)

	_squad_panel = _build_squad_panel()
	_pitch_panel = _build_pitch_panel()
	_tactics_panel = _build_tactics_panel()
	for panel: PanelCard in [_squad_panel, _pitch_panel, _tactics_panel]:
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL


func _build_squad_panel() -> PanelCard:
	var panel: PanelCard = _make_panel("SquadPanel", "SQUAD")
	_scroll = ScrollContainer.new()
	_scroll.name = "SquadScroll"
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel_box(panel).add_child(_scroll)
	_squad_box = VBoxContainer.new()
	_squad_box.name = "SquadBox"
	_squad_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_squad_box.add_theme_constant_override("separation", UiTokens.SPACE_1)
	_scroll.add_child(_squad_box)
	return panel


func _build_pitch_panel() -> PanelCard:
	var panel: PanelCard = _make_panel("PitchPanel", "TACTICS PITCH")
	var box: VBoxContainer = _panel_box(panel)
	_pitch_control = TacticsPitchControl.new()
	_pitch_control.name = "TacticsPitch"
	_pitch_control.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pitch_control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pitch_control.slot_selected.connect(_on_pitch_slot_selected)
	_pitch_control.slot_anchor_changed.connect(_on_slot_anchor_changed)
	box.add_child(_pitch_control)
	var hint: Label = _make_label(
		"Click a slot to inspect it. Drag outfield slots to reshape; the keeper stays locked.",
		UiTokens.FONT_XS,
		UiTokens.TEXT_MUTED
	)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(hint)
	return panel


func _build_tactics_panel() -> PanelCard:
	var panel: PanelCard = _make_panel("TacticsPanel", "TACTICS")
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel_box(panel).add_child(scroll)
	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", UiTokens.SPACE_3)
	scroll.add_child(box)

	box.add_child(_make_label("FORMATION", UiTokens.FONT_XS, UiTokens.TEXT_MUTED))
	_formation_option = OptionButton.new()
	_formation_option.name = "FormationOption"
	_formation_option.custom_minimum_size = Vector2(0.0, 36.0)
	_formation_option.item_selected.connect(_on_formation_selected)
	box.add_child(_formation_option)

	box.add_child(_make_label("TEAM TACTICS", UiTokens.FONT_XS, UiTokens.TEXT_MUTED))
	_sliders_box = VBoxContainer.new()
	_sliders_box.name = "SlidersBox"
	_sliders_box.add_theme_constant_override("separation", UiTokens.SPACE_2)
	box.add_child(_sliders_box)
	_build_slider_rows()

	var inspector_panel: PanelCard = PanelCard.new()
	inspector_panel.name = "SlotInspector"
	inspector_panel.elevated = true
	box.add_child(inspector_panel)
	_inspector_box = VBoxContainer.new()
	_inspector_box.name = "InspectorBox"
	_inspector_box.add_theme_constant_override("separation", UiTokens.SPACE_2)
	inspector_panel.add_child(_inspector_box)

	var setup_panel: PanelCard = PanelCard.new()
	setup_panel.name = "SetupPanel"
	setup_panel.elevated = true
	box.add_child(setup_panel)
	var setup_box: VBoxContainer = VBoxContainer.new()
	setup_box.add_theme_constant_override("separation", UiTokens.SPACE_2)
	setup_panel.add_child(setup_box)
	setup_box.add_child(_make_label("TACTICAL SETUP", UiTokens.FONT_XS, UiTokens.TEXT_MUTED))
	_setup_option = OptionButton.new()
	_setup_option.name = "HomeSetupOption"
	_setup_option.custom_minimum_size = Vector2(0.0, 36.0)
	_setup_option.item_selected.connect(_on_home_setup_selected)
	setup_box.add_child(_setup_option)
	_setup_name_input = LineEdit.new()
	_setup_name_input.name = "SetupNameInput"
	_setup_name_input.placeholder_text = "custom setup name"
	_setup_name_input.custom_minimum_size = Vector2(0.0, 36.0)
	setup_box.add_child(_setup_name_input)
	var save_row: HBoxContainer = HBoxContainer.new()
	save_row.add_theme_constant_override("separation", UiTokens.SPACE_2)
	setup_box.add_child(save_row)
	_save_copy_button = _make_button("SAVE COPY")
	_save_copy_button.pressed.connect(_on_save_copy_pressed)
	save_row.add_child(_save_copy_button)
	_overwrite_button = _make_button("OVERWRITE")
	_overwrite_button.pressed.connect(_on_overwrite_pressed)
	save_row.add_child(_overwrite_button)
	_delete_button = _make_button("DELETE")
	_delete_button.variant = ActionButton.Variant.DANGER
	_delete_button.pressed.connect(_on_delete_pressed)
	save_row.add_child(_delete_button)
	_reset_button = _make_button("RESET")
	_reset_button.variant = ActionButton.Variant.SECONDARY
	_reset_button.pressed.connect(_on_reset_pressed)
	setup_box.add_child(_reset_button)
	return panel


func _build_slider_rows() -> void:
	for field: String in SLIDER_FIELDS:
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", UiTokens.SPACE_2)
		_sliders_box.add_child(row)
		var caption: Label = _make_label(
			SLIDER_LABELS[field], UiTokens.FONT_XS, UiTokens.TEXT_MUTED
		)
		caption.custom_minimum_size = Vector2(84.0, 0.0)
		row.add_child(caption)
		var pills: HBoxContainer = HBoxContainer.new()
		pills.add_theme_constant_override("separation", UiTokens.SPACE_1)
		pills.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(pills)
		for value: int in range(1, 6):
			var pill_value: int = value
			var pill: ActionButton = _make_button(str(value))
			pill.custom_minimum_size = Vector2(30.0, 30.0)
			pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pill.pressed.connect(_on_slider_pressed.bind(field, pill_value))
			if not _slider_pills.has(field):
				_slider_pills[field] = []
			_slider_pills[field].append(pill)
			pills.add_child(pill)


func _build_confirm_overlay() -> void:
	_confirm_overlay = Control.new()
	_confirm_overlay.name = "ConfirmOverlay"
	_confirm_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm_overlay.visible = false
	add_child(_confirm_overlay)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(UiTokens.BG_CANVAS, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm_overlay.add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm_overlay.add_child(center)
	var panel: PanelCard = PanelCard.new()
	panel.elevated = true
	panel.custom_minimum_size = Vector2(360.0, 0.0)
	center.add_child(panel)
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, UiTokens.SPACE_5)
	panel.add_child(margin)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", UiTokens.SPACE_4)
	margin.add_child(box)
	var title: Label = _make_label("UNSAVED TACTIC CHANGES", UiTokens.FONT_LG, UiTokens.ACCENT_GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var body: Label = _make_label(
		"You have unsaved changes. Discard them and switch, or keep editing?",
		UiTokens.FONT_SM,
		UiTokens.TEXT_MUTED
	)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(body)
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", UiTokens.SPACE_3)
	box.add_child(row)
	var discard: ActionButton = _make_button("DISCARD AND SWITCH")
	discard.variant = ActionButton.Variant.DANGER
	discard.name = "DiscardButton"
	discard.pressed.connect(_on_discard_confirmed)
	row.add_child(discard)
	var keep: ActionButton = _make_button("KEEP EDITING")
	keep.variant = ActionButton.Variant.SECONDARY
	keep.name = "KeepEditingButton"
	keep.pressed.connect(func() -> void: _confirm_overlay.visible = false)
	row.add_child(keep)


func _make_panel(node_name: String, title_text: String) -> PanelCard:
	var panel: PanelCard = PanelCard.new()
	panel.name = node_name
	var margin: MarginContainer = MarginContainer.new()
	margin.name = "Margin"
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, UiTokens.SPACE_3)
	panel.add_child(margin)
	var box: VBoxContainer = VBoxContainer.new()
	box.name = "Box"
	box.add_theme_constant_override("separation", UiTokens.SPACE_2)
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(box)
	var title: Label = _make_label(title_text, UiTokens.FONT_XS, UiTokens.TEXT_MUTED)
	box.add_child(title)
	return panel


func _panel_box(panel: PanelCard) -> VBoxContainer:
	return panel.get_node("Margin/Box") as VBoxContainer


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _make_button(text: String) -> ActionButton:
	var button: ActionButton = ActionButton.new()
	button.text = text
	button.apply_palette(_palette if _palette != null else ClubThemePalette.new())
	_accent_buttons.append(button)
	return button


func _on_palette_changed(palette: ClubThemePalette) -> void:
	_palette = palette
	if _theme != null:
		UiTheme.apply_club_palette(_theme, palette)
	if _shell != null:
		_shell.set_theme_palette(palette)
	for button: ActionButton in _accent_buttons:
		button.apply_palette(palette)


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

	_squad_box.add_child(_make_label("STARTING XI", UiTokens.FONT_XS, UiTokens.TEXT_MUTED))
	for slot: TacticalSlotData in _session.home_setup.slots:
		_squad_box.add_child(_make_entry_button(_slot_entry(slot.slot_index), _entry_text(slot)))
	_squad_box.add_child(_make_label("BENCH", UiTokens.FONT_XS, UiTokens.TEXT_MUTED))
	for index: int in range(_session.home_setup.bench_player_ids.size()):
		_squad_box.add_child(
			_make_entry_button(
				_bench_entry(index), _player_text(_session.home_setup.bench_player_ids[index])
			)
		)
	if not _reserve_ids.is_empty():
		_squad_box.add_child(_make_label("RESERVES", UiTokens.FONT_XS, UiTokens.TEXT_MUTED))
		for reserve_id: String in _reserve_ids:
			_squad_box.add_child(
				_make_entry_button(_reserve_entry(reserve_id), _player_text(reserve_id))
			)


func _make_entry_button(entry: Dictionary, text: String) -> ActionButton:
	var button: ActionButton = _make_button(text)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.set_meta("entry", entry)
	button.pressed.connect(_on_entry_pressed.bind(entry))
	_entry_buttons[_entry_key(entry)] = button
	_refresh_entry_button(entry)
	return button


func _entry_text(slot: TacticalSlotData) -> String:
	var player: PlayerData = _find_player(_session.home_club_id, slot.player_id)
	var name_text: String = player.name if player != null else slot.player_id
	var number_text: String = "#%d " % player.shirt_number if player != null else ""
	return "%d %s %s%s" % [slot.slot_index + 1, slot.position_code, number_text, name_text]


func _player_text(player_id: String) -> String:
	var player: PlayerData = _find_player(_session.home_club_id, player_id)
	if player == null:
		return player_id
	return "#%d %s" % [player.shirt_number, player.name]


func _find_player(club_id: String, player_id: String) -> PlayerData:
	var club: ClubData = _club_by_id(club_id)
	if club == null:
		return null
	for player: PlayerData in club.players:
		if player.id == player_id:
			return player
	return null


func _slot_entry(slot_index: int) -> Dictionary:
	return {"kind": "slot", "index": slot_index}


func _bench_entry(index: int) -> Dictionary:
	return {"kind": "bench", "index": index}


func _reserve_entry(player_id: String) -> Dictionary:
	return {"kind": "reserve", "player_id": player_id}


func _entry_key(entry: Dictionary) -> String:
	return (
		"%s:%s" % [str(entry.get("kind", "")), str(entry.get("index", entry.get("player_id", "")))]
	)


func _same_entry(first: Dictionary, second: Dictionary) -> bool:
	return _entry_key(first) == _entry_key(second)


func _refresh_entry_button(entry: Dictionary) -> void:
	var button: ActionButton = _entry_buttons.get(_entry_key(entry))
	if button == null:
		return
	button.variant = (
		ActionButton.Variant.PRIMARY
		if not _selected_entry.is_empty() and _same_entry(_selected_entry, entry)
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
	for field: String in SLIDER_FIELDS:
		var pills: Array = _slider_pills.get(field, [])
		for index: int in range(pills.size()):
			var pill: ActionButton = pills[index]
			pill.variant = (
				ActionButton.Variant.PRIMARY
				if _session != null and int(_session.home_setup.get(field)) == index + 1
				else ActionButton.Variant.SECONDARY
			)


func _refresh_inspector() -> void:
	for child: Node in _inspector_box.get_children():
		child.queue_free()
	if _session == null or _selected_entry.is_empty():
		return
	if str(_selected_entry.get("kind", "")) != "slot":
		return
	var slot_index: int = int(_selected_entry.get("index", -1))
	if slot_index < 0 or slot_index >= _session.home_setup.slots.size():
		return
	var slot: TacticalSlotData = _session.home_setup.slots[slot_index]
	var player: PlayerData = _find_player(_session.home_club_id, slot.player_id)
	var title: Label = _make_label(
		(
			"SLOT %d · %s · %s"
			% [
				slot_index + 1,
				slot.position_code,
				player.name if player != null else slot.player_id,
			]
		),
		UiTokens.FONT_SM,
		UiTokens.TEXT_PRIMARY
	)
	_inspector_box.add_child(title)

	_inspector_box.add_child(_make_label("ROLE", UiTokens.FONT_XS, UiTokens.TEXT_MUTED))
	var roles: Array = ROLE_CATALOG.get(slot.position_code, [slot.role_id])
	var role_option: OptionButton = OptionButton.new()
	role_option.name = "RoleOption"
	role_option.custom_minimum_size = Vector2(0.0, 36.0)
	for role: Variant in roles:
		role_option.add_item(str(role))
	var role_index: int = roles.find(slot.role_id)
	role_option.select(role_index if role_index >= 0 else 0)
	var captured_slot: TacticalSlotData = slot
	role_option.item_selected.connect(
		func(index: int) -> void:
			captured_slot.role_id = str(roles[index])
			_session.mark_home_dirty()
			_refresh_dirty_state()
	)
	_inspector_box.add_child(role_option)

	var formation: FormationData = _registry.get_formation(_session.home_setup.formation_id)
	var allowed_duties: Array[String] = _allowed_duties_for(formation, slot_index)
	if not allowed_duties.is_empty():
		_inspector_box.add_child(_make_label("DUTY", UiTokens.FONT_XS, UiTokens.TEXT_MUTED))
		var duty_row: HBoxContainer = HBoxContainer.new()
		duty_row.add_theme_constant_override("separation", UiTokens.SPACE_1)
		_inspector_box.add_child(duty_row)
		for duty: String in allowed_duties:
			var duty_button: ActionButton = _make_button(duty.to_upper())
			duty_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			duty_button.custom_minimum_size = Vector2(0.0, 32.0)
			duty_button.variant = (
				ActionButton.Variant.PRIMARY
				if slot.duty == duty
				else ActionButton.Variant.SECONDARY
			)
			var captured_duty: String = duty
			duty_button.pressed.connect(
				func() -> void:
					captured_slot.duty = captured_duty
					_session.mark_home_dirty()
					_refresh_dirty_state()
					_refresh_inspector()
			)
			duty_row.add_child(duty_button)

	_inspector_box.add_child(_make_label("INSTRUCTIONS", UiTokens.FONT_XS, UiTokens.TEXT_MUTED))
	var flag_row: HBoxContainer = HBoxContainer.new()
	flag_row.add_theme_constant_override("separation", UiTokens.SPACE_1)
	_inspector_box.add_child(flag_row)
	for flag: String in SLOT_FLAGS:
		var flag_button: ActionButton = _make_button(SLOT_FLAG_LABELS[flag])
		flag_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		flag_button.custom_minimum_size = Vector2(0.0, 32.0)
		flag_button.variant = (
			ActionButton.Variant.PRIMARY if bool(slot.get(flag)) else ActionButton.Variant.SECONDARY
		)
		var captured_flag: String = flag
		flag_button.pressed.connect(_on_slot_flag_pressed.bind(captured_slot, captured_flag))
		flag_row.add_child(flag_button)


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
	if not _selected_entry.is_empty() and not _same_entry(_selected_entry, entry):
		_swap_entries(_selected_entry, entry)
		_selected_entry = entry
		_session.selected_slot_index = (
			int(entry.get("index", -1)) if str(entry.get("kind", "")) == "slot" else -1
		)
	elif _same_entry(_selected_entry, entry):
		_selected_entry = {}
		_session.selected_slot_index = -1
	else:
		_selected_entry = entry
		_session.selected_slot_index = (
			int(entry.get("index", -1)) if str(entry.get("kind", "")) == "slot" else -1
		)
	_refresh_selection()


func _on_pitch_slot_selected(slot_index: int) -> void:
	_selected_entry = _slot_entry(slot_index)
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


func _on_slot_flag_pressed(slot: TacticalSlotData, flag: String) -> void:
	var turning_on: bool = not bool(slot.get(flag))
	if turning_on:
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
	if _session == null or index < 0 or index >= _formations.size():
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
	if _session == null or index < 0 or index >= _club_ids.size():
		return
	var club_id: String = _club_ids[index]
	if club_id == _session.home_club_id:
		_select_club_option(_home_option, club_id)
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
	_selected_entry = _slot_entry(0) if _session.home_setup != null else {}
	_load_club_setup_options(club_id, true)
	_select_club_option(_home_option, club_id)
	if _session.home_setup != null:
		_select_setup_option(_setup_option, _home_setup_options, _session.home_setup.id)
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
	_select_club_option(_away_option, club_id)
	if _session.away_setup != null:
		_select_setup_option(_away_setup_option, _away_setup_options, _session.away_setup.id)


func _on_away_setup_selected(index: int) -> void:
	if _session == null or index < 0 or index >= _away_setup_options.size():
		return
	_session.away_setup = _away_setup_options[index].clone()
	_select_setup_option(_away_setup_option, _away_setup_options, _session.away_setup.id)


func _on_home_setup_selected(index: int) -> void:
	if _session == null or index < 0 or index >= _home_setup_options.size():
		return
	var setup: TacticalSetupData = _home_setup_options[index]
	if setup.id == _session.home_setup.id:
		_select_setup_option(_setup_option, _home_setup_options, setup.id)
		return
	_guard_home_dirty(_load_home_setup.bind(setup))


func _load_home_setup(setup: TacticalSetupData) -> void:
	if setup == null:
		return
	_session.home_setup = setup.clone()
	_session.base_home_setup = _session.home_setup.clone()
	_session.home_dirty = false
	_session.selected_slot_index = 0
	_selected_entry = _slot_entry(0)
	_load_club_setup_options(_session.home_club_id, true)
	_select_setup_option(_setup_option, _home_setup_options, _session.home_setup.id)
	_sync_option(_formation_option, _formation_ids, _session.home_setup.formation_id)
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
		base_name = _session.home_setup.name + " Copy"
	var copy: TacticalSetupData = _session.home_setup.clone()
	copy.id = _unique_custom_id(_slugify(base_name))
	copy.name = base_name
	copy.is_custom = true
	copy.club_id = _session.home_club_id
	var result: SaveResultData = _save_repository.save_tactic(copy)
	if not result.errors.is_empty():
		_show_error("Could not save setup: %s" % ", ".join(result.errors))
		return
	_session.home_setup = copy
	_session.base_home_setup = copy.clone()
	_session.home_dirty = false
	_load_club_setup_options(_session.home_club_id, true)
	_select_setup_option(_setup_option, _home_setup_options, copy.id)
	_sync_option(_formation_option, _formation_ids, copy.formation_id)
	_refresh_all()


func _on_overwrite_pressed() -> void:
	if _session == null or not _session.home_setup.is_custom:
		return
	var result: SaveResultData = _save_repository.save_tactic(_session.home_setup)
	if not result.errors.is_empty():
		_show_error("Could not overwrite setup: %s" % ", ".join(result.errors))
		return
	_session.base_home_setup = _session.home_setup.clone()
	_session.home_dirty = false
	_refresh_dirty_state()


func _on_delete_pressed() -> void:
	if _session == null or not _session.home_setup.is_custom:
		return
	if not _save_repository.delete_tactic(_session.home_setup.id):
		_show_error("Could not delete setup %s" % _session.home_setup.id)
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
	_selected_entry = _slot_entry(0)
	_load_club_setup_options(_session.home_club_id, true)
	_select_setup_option(_setup_option, _home_setup_options, _session.home_setup.id)
	_sync_option(_formation_option, _formation_ids, _session.home_setup.formation_id)
	_refresh_all()


func _unique_custom_id(slug: String) -> String:
	var base: String = "%s_%s" % [_session.home_club_id, slug]
	var candidate: String = base
	var suffix: int = 2
	var existing: Dictionary = {}
	for setup: TacticalSetupData in _home_setup_options:
		existing[setup.id] = true
	for tactic_id: Variant in _registry.tactics:
		existing[str(tactic_id)] = true
	while existing.has(candidate):
		candidate = "%s_%d" % [base, suffix]
		suffix += 1
	return candidate.substr(0, 64)


func _slugify(text: String) -> String:
	var slug: String = text.to_lower()
	var cleaned: String = ""
	for index: int in range(slug.length()):
		var char: String = slug[index]
		if (
			(char >= "a" and char <= "z")
			or (char >= "0" and char <= "9")
			or char == "_"
			or char == "-"
		):
			cleaned += char
		elif cleaned.is_empty() or cleaned[cleaned.length() - 1] != "_":
			cleaned += "_"
	return cleaned.trim_suffix("_").trim_prefix("_") if not cleaned.is_empty() else "setup"


func _show_warnings(warnings: Array[String]) -> void:
	if warnings.is_empty():
		return
	_warning_label.text = "Save warnings: %s" % "; ".join(warnings)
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
		_show_error("Seed must be a positive whole number (leave blank for random).")
		return
	var home_club: ClubData = _club_by_id(_session.home_club_id)
	var away_club: ClubData = _club_by_id(_session.away_club_id)
	if home_club == null or away_club == null:
		_show_error("Select a home and away club before kickoff.")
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
		_show_error("Cannot kick off: %s" % "; ".join(result.errors))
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

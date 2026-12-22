class_name SquadTacticsView
extends VBoxContainer

## Static workspace UI for SquadTacticsScreen: match bar, save warning
## banner, narrow mode tabs, and the squad, tactics pitch, and tactics
## panels. Exposes every created node and forwards all user actions as
## signals so the screen keeps ownership of session and save logic.

signal home_club_selected(index: int)
signal away_club_selected(index: int)
signal away_setup_selected(index: int)
signal home_setup_selected(index: int)
signal formation_selected(index: int)
signal kickoff_pressed
signal narrow_tab_selected(index: int)
signal slider_selected(field: String, value: int)
signal save_copy_pressed
signal overwrite_pressed
signal delete_pressed
signal reset_pressed
signal discard_confirmed
signal language_selected(locale: String)
signal pitch_slot_selected(slot_index: int)
signal pitch_anchor_changed(slot_index: int, anchor: Vector2)
signal inspector_role_selected(role_id: String)
signal inspector_duty_selected(duty: String)
signal inspector_flag_toggled(flag: String)

const SLOT_FLAGS: Array[String] = ["stay_back", "get_forward", "press_more", "roam"]
const SLOT_FLAG_LABELS: Dictionary = {
	"stay_back": "STAY BACK",
	"get_forward": "GET FORWARD",
	"press_more": "PRESS MORE",
	"roam": "ROAM",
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
const NARROW_TAB_KEYS: Array[String] = [
	"ui.common.squad",
	"ui.common.pitch",
	"ui.common.tactics",
]

var home_option: OptionButton = null
var away_option: OptionButton = null
var away_setup_option: OptionButton = null
var language_option: OptionButton = null
var seed_input: LineEdit = null
var kickoff_button: ActionButton = null
var error_label: Label = null
var dirty_label: Label = null
var warning_banner: PanelContainer = null
var warning_label: Label = null
var tab_bar: HBoxContainer = null
var tab_buttons: Array[ActionButton] = []
var desktop_row: HBoxContainer = null
var narrow_host: MarginContainer = null
var squad_panel: PanelCard = null
var pitch_panel: PanelCard = null
var tactics_panel: PanelCard = null
var squad_box: VBoxContainer = null
var pitch_control: TacticsPitchControl = null
var formation_option: OptionButton = null
var sliders_box: VBoxContainer = null
var inspector_box: VBoxContainer = null
var setup_option: OptionButton = null
var setup_name_input: LineEdit = null
var save_copy_button: ActionButton = null
var overwrite_button: ActionButton = null
var delete_button: ActionButton = null
var reset_button: ActionButton = null
var slider_pills: Dictionary = {}

var _home_label: Label = null
var _away_label: Label = null
var _away_setup_label: Label = null
var _seed_label: Label = null
var _language_label: Label = null
var _dismiss_button: ActionButton = null
var _squad_panel_title: Label = null
var _pitch_panel_title: Label = null
var _tactics_panel_title: Label = null
var _pitch_hint_label: Label = null
var _team_tactics_label: Label = null
var _tactical_setup_label: Label = null
var _confirm_title_label: Label = null
var _confirm_body_label: Label = null
var _confirm_discard_button: ActionButton = null
var _confirm_keep_button: ActionButton = null
var _syncing_pickers: bool = false
var _palette: ClubThemePalette = null
var _accent_buttons: Array[ActionButton] = []


func build() -> void:
	_build_match_bar()
	_build_warning_banner()
	_build_stage()
	retranslate()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		retranslate()


func retranslate() -> void:
	if _home_label != null:
		_home_label.text = LocaleManager.translate("ui.squad.home")
	if _away_label != null:
		_away_label.text = LocaleManager.translate("ui.squad.away")
	if _away_setup_label != null:
		_away_setup_label.text = LocaleManager.translate("ui.squad.away_setup")
	if _seed_label != null:
		_seed_label.text = LocaleManager.translate("ui.squad.seed")
	if _language_label != null:
		_language_label.text = LocaleManager.translate("ui.common.language")
	if seed_input != null:
		seed_input.placeholder_text = LocaleManager.translate("ui.squad.seed_placeholder")
	if kickoff_button != null:
		kickoff_button.text = LocaleManager.translate("ui.squad.kickoff")
	if dirty_label != null:
		dirty_label.text = LocaleManager.translate("ui.squad.unsaved_changes")
	if _dismiss_button != null:
		_dismiss_button.text = LocaleManager.translate("ui.common.dismiss")
	for index: int in range(mini(tab_buttons.size(), NARROW_TAB_KEYS.size())):
		tab_buttons[index].text = LocaleManager.translate(NARROW_TAB_KEYS[index])
	if _squad_panel_title != null:
		_squad_panel_title.text = LocaleManager.translate("ui.squad.panel_squad")
	if _pitch_panel_title != null:
		_pitch_panel_title.text = LocaleManager.translate("ui.squad.panel_pitch")
	if _tactics_panel_title != null:
		_tactics_panel_title.text = LocaleManager.translate("ui.squad.panel_tactics")
	if _pitch_hint_label != null:
		_pitch_hint_label.text = LocaleManager.translate("ui.squad.pitch_hint")
	if _team_tactics_label != null:
		_team_tactics_label.text = LocaleManager.translate("ui.squad.team_tactics")
	if _tactical_setup_label != null:
		_tactical_setup_label.text = LocaleManager.translate("ui.squad.tactical_setup")
	if setup_name_input != null:
		setup_name_input.placeholder_text = LocaleManager.translate(
			"ui.squad.setup_name_placeholder"
		)
	if save_copy_button != null:
		save_copy_button.text = LocaleManager.translate("ui.squad.save_copy")
	if overwrite_button != null:
		overwrite_button.text = LocaleManager.translate("ui.squad.overwrite")
	if delete_button != null:
		delete_button.text = LocaleManager.translate("ui.common.delete")
	if reset_button != null:
		reset_button.text = LocaleManager.translate("ui.common.reset")
	if _confirm_title_label != null:
		_confirm_title_label.text = LocaleManager.translate("ui.squad.confirm_title")
	if _confirm_body_label != null:
		_confirm_body_label.text = LocaleManager.translate("ui.squad.confirm_body")
	if _confirm_discard_button != null:
		_confirm_discard_button.text = LocaleManager.translate("ui.squad.discard_switch")
	if _confirm_keep_button != null:
		_confirm_keep_button.text = LocaleManager.translate("ui.squad.keep_editing")
	sync_language_picker()


func sync_language_picker() -> void:
	if language_option == null:
		return
	_syncing_pickers = true
	LocaleManager.sync_language_picker(language_option)
	_syncing_pickers = false


func set_narrow_touch_heights(narrow: bool) -> void:
	var min_height: float = 44.0 if narrow else 36.0
	for ctrl: Control in [
		home_option,
		away_option,
		away_setup_option,
		seed_input,
		language_option,
		kickoff_button,
		_dismiss_button,
		save_copy_button,
		overwrite_button,
		delete_button,
		reset_button,
	]:
		if ctrl != null:
			ctrl.custom_minimum_size = Vector2(ctrl.custom_minimum_size.x, min_height)


func _on_language_item_selected(index: int) -> void:
	if _syncing_pickers or language_option == null or index < 0:
		return
	var code: String = str(language_option.get_item_metadata(index))
	if not code.is_empty():
		language_selected.emit(code)


func apply_palette(palette: ClubThemePalette) -> void:
	_palette = palette
	var live_buttons: Array[ActionButton] = []
	for button: ActionButton in _accent_buttons:
		if not is_instance_valid(button):
			continue
		button.apply_palette(palette)
		live_buttons.append(button)
	_accent_buttons = live_buttons


func make_label(text: String, font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func make_button(text: String) -> ActionButton:
	var button: ActionButton = ActionButton.new()
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.text = text
	button.apply_palette(_palette if _palette != null else ClubThemePalette.new())
	_accent_buttons.append(button)
	return button


func make_panel(node_name: String, title_text: String) -> PanelCard:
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
	var title: Label = make_label(title_text, UiTokens.FONT_XS, UiTokens.TEXT_MUTED)
	title.name = "TitleLabel"
	box.add_child(title)
	return panel


func panel_box(panel: PanelCard) -> VBoxContainer:
	return panel.get_node("Margin/Box") as VBoxContainer


static func select_club_option(
	option: OptionButton, club_ids: Array[String], club_id: String
) -> void:
	var index: int = club_ids.find(club_id)
	option.select(index if index >= 0 else 0)


static func slugify(text: String) -> String:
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


static func select_setup_option(
	option: OptionButton, setups: Array[TacticalSetupData], selected_id: String
) -> void:
	var index: int = -1
	for setup_index: int in range(setups.size()):
		if setups[setup_index].id == selected_id:
			index = setup_index
			break
	option.select(index if index >= 0 else 0)


func populate_club_options(clubs: Array[ClubData]) -> void:
	home_option.clear()
	away_option.clear()
	for club: ClubData in clubs:
		home_option.add_item(club.name)
		away_option.add_item(club.name)


func clear_slot_inspector() -> void:
	for child: Node in inspector_box.get_children():
		child.queue_free()


func show_slot_inspector(
	title_text: String,
	roles: Array,
	role_id: String,
	allowed_duties: Array[String],
	duty: String,
	flag_states: Dictionary
) -> void:
	clear_slot_inspector()
	inspector_box.add_child(make_label(title_text, UiTokens.FONT_SM, UiTokens.TEXT_PRIMARY))

	inspector_box.add_child(make_label("ROLE", UiTokens.FONT_XS, UiTokens.TEXT_MUTED))
	var role_option: OptionButton = OptionButton.new()
	role_option.name = "RoleOption"
	role_option.custom_minimum_size = Vector2(0.0, 36.0)
	for role: Variant in roles:
		role_option.add_item(str(role))
	var role_index: int = roles.find(role_id)
	role_option.select(role_index if role_index >= 0 else 0)
	role_option.item_selected.connect(
		func(index: int) -> void: inspector_role_selected.emit(str(roles[index]))
	)
	inspector_box.add_child(role_option)

	if not allowed_duties.is_empty():
		inspector_box.add_child(make_label("DUTY", UiTokens.FONT_XS, UiTokens.TEXT_MUTED))
		var duty_row: HBoxContainer = HBoxContainer.new()
		duty_row.add_theme_constant_override("separation", UiTokens.SPACE_1)
		inspector_box.add_child(duty_row)
		for allowed_duty: String in allowed_duties:
			var duty_button: ActionButton = make_button(allowed_duty.to_upper())
			duty_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			duty_button.custom_minimum_size = Vector2(0.0, 32.0)
			duty_button.variant = (
				ActionButton.Variant.PRIMARY
				if duty == allowed_duty
				else ActionButton.Variant.SECONDARY
			)
			duty_button.pressed.connect(inspector_duty_selected.emit.bind(allowed_duty))
			duty_row.add_child(duty_button)

	inspector_box.add_child(make_label("INSTRUCTIONS", UiTokens.FONT_XS, UiTokens.TEXT_MUTED))
	var flag_row: HBoxContainer = HBoxContainer.new()
	flag_row.add_theme_constant_override("separation", UiTokens.SPACE_1)
	inspector_box.add_child(flag_row)
	for flag: String in SLOT_FLAGS:
		var flag_button: ActionButton = make_button(SLOT_FLAG_LABELS[flag])
		flag_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		flag_button.custom_minimum_size = Vector2(0.0, 32.0)
		flag_button.variant = (
			ActionButton.Variant.PRIMARY
			if bool(flag_states.get(flag, false))
			else ActionButton.Variant.SECONDARY
		)
		flag_button.pressed.connect(inspector_flag_toggled.emit.bind(flag))
		flag_row.add_child(flag_button)


func _build_match_bar() -> void:
	var bar: PanelCard = PanelCard.new()
	bar.name = "MatchBar"
	add_child(bar)
	var row: HFlowContainer = HFlowContainer.new()
	row.name = "MatchBarFlow"
	row.add_theme_constant_override("h_separation", UiTokens.SPACE_3)
	row.add_theme_constant_override("v_separation", UiTokens.SPACE_2)
	bar.add_child(row)

	_home_label = make_label(
		LocaleManager.translate("ui.squad.home"), UiTokens.FONT_XS, UiTokens.TEXT_MUTED
	)
	row.add_child(_home_label)
	home_option = OptionButton.new()
	home_option.name = "HomeClubOption"
	home_option.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	home_option.custom_minimum_size = Vector2(150.0, 36.0)
	home_option.item_selected.connect(home_club_selected.emit)
	row.add_child(home_option)

	_away_label = make_label(
		LocaleManager.translate("ui.squad.away"), UiTokens.FONT_XS, UiTokens.TEXT_MUTED
	)
	row.add_child(_away_label)
	away_option = OptionButton.new()
	away_option.name = "AwayClubOption"
	away_option.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	away_option.custom_minimum_size = Vector2(150.0, 36.0)
	away_option.item_selected.connect(away_club_selected.emit)
	row.add_child(away_option)

	_away_setup_label = make_label(
		LocaleManager.translate("ui.squad.away_setup"), UiTokens.FONT_XS, UiTokens.TEXT_MUTED
	)
	row.add_child(_away_setup_label)
	away_setup_option = OptionButton.new()
	away_setup_option.name = "AwaySetupOption"
	away_setup_option.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	away_setup_option.custom_minimum_size = Vector2(170.0, 36.0)
	away_setup_option.item_selected.connect(away_setup_selected.emit)
	row.add_child(away_setup_option)

	_seed_label = make_label(
		LocaleManager.translate("ui.squad.seed"), UiTokens.FONT_XS, UiTokens.TEXT_MUTED
	)
	row.add_child(_seed_label)
	seed_input = LineEdit.new()
	seed_input.name = "SeedInput"
	seed_input.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	seed_input.custom_minimum_size = Vector2(90.0, 36.0)
	seed_input.placeholder_text = LocaleManager.translate("ui.squad.seed_placeholder")
	row.add_child(seed_input)

	_language_label = make_label(
		LocaleManager.translate("ui.common.language"), UiTokens.FONT_XS, UiTokens.TEXT_MUTED
	)
	row.add_child(_language_label)
	language_option = OptionButton.new()
	language_option.name = "LanguageOption"
	language_option.custom_minimum_size = Vector2(110.0, 36.0)
	LocaleManager.populate_language_picker(language_option)
	language_option.item_selected.connect(_on_language_item_selected)
	row.add_child(language_option)

	kickoff_button = make_button(LocaleManager.translate("ui.squad.kickoff"))
	kickoff_button.name = "KickoffButton"
	kickoff_button.pressed.connect(kickoff_pressed.emit)
	row.add_child(kickoff_button)

	error_label = make_label("", UiTokens.FONT_SM, UiTokens.STATE_DANGER)
	error_label.name = "ErrorLabel"
	error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	error_label.visible = false
	row.add_child(error_label)

	dirty_label = make_label(
		LocaleManager.translate("ui.squad.unsaved_changes"),
		UiTokens.FONT_XS,
		UiTokens.STATE_WARNING
	)
	dirty_label.name = "DirtyLabel"
	dirty_label.visible = false
	row.add_child(dirty_label)


func _build_warning_banner() -> void:
	warning_banner = PanelContainer.new()
	warning_banner.name = "WarningBanner"
	warning_banner.visible = false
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
	warning_banner.add_theme_stylebox_override("panel", style)
	add_child(warning_banner)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.SPACE_3)
	warning_banner.add_child(row)
	warning_label = make_label("", UiTokens.FONT_SM, UiTokens.TEXT_PRIMARY)
	warning_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warning_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(warning_label)
	_dismiss_button = make_button(LocaleManager.translate("ui.common.dismiss"))
	_dismiss_button.variant = ActionButton.Variant.GHOST
	_dismiss_button.pressed.connect(func() -> void: warning_banner.visible = false)
	row.add_child(_dismiss_button)


func _build_stage() -> void:
	tab_bar = HBoxContainer.new()
	tab_bar.name = "NarrowTabs"
	tab_bar.add_theme_constant_override("separation", UiTokens.SPACE_2)
	tab_bar.visible = false
	add_child(tab_bar)
	for index: int in range(NARROW_TAB_KEYS.size()):
		var tab_index: int = index
		var button: ActionButton = make_button(LocaleManager.translate(NARROW_TAB_KEYS[index]))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(0.0, 44.0)
		button.pressed.connect(narrow_tab_selected.emit.bind(tab_index))
		tab_buttons.append(button)
		tab_bar.add_child(button)

	desktop_row = HBoxContainer.new()
	desktop_row.name = "DesktopRow"
	desktop_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desktop_row.add_theme_constant_override("separation", UiTokens.SPACE_3)
	add_child(desktop_row)

	narrow_host = MarginContainer.new()
	narrow_host.name = "NarrowHost"
	narrow_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	narrow_host.visible = false
	for side: String in ["left", "right", "top", "bottom"]:
		narrow_host.add_theme_constant_override("margin_" + side, UiTokens.SPACE_2)
	add_child(narrow_host)

	squad_panel = _build_squad_panel()
	pitch_panel = _build_pitch_panel()
	tactics_panel = _build_tactics_panel()
	for panel: PanelCard in [squad_panel, pitch_panel, tactics_panel]:
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		desktop_row.add_child(panel)


func _build_squad_panel() -> PanelCard:
	var panel: PanelCard = make_panel("SquadPanel", LocaleManager.translate("ui.squad.panel_squad"))
	_squad_panel_title = panel_box(panel).get_node("TitleLabel") as Label
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "SquadScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_box(panel).add_child(scroll)
	squad_box = VBoxContainer.new()
	squad_box.name = "SquadBox"
	squad_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	squad_box.add_theme_constant_override("separation", UiTokens.SPACE_1)
	scroll.add_child(squad_box)
	return panel


func _build_pitch_panel() -> PanelCard:
	var panel: PanelCard = make_panel("PitchPanel", LocaleManager.translate("ui.squad.panel_pitch"))
	_pitch_panel_title = panel_box(panel).get_node("TitleLabel") as Label
	var box: VBoxContainer = panel_box(panel)
	pitch_control = TacticsPitchControl.new()
	pitch_control.name = "TacticsPitch"
	pitch_control.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pitch_control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pitch_control.slot_selected.connect(pitch_slot_selected.emit)
	pitch_control.slot_anchor_changed.connect(pitch_anchor_changed.emit)
	box.add_child(pitch_control)
	_pitch_hint_label = make_label(
		LocaleManager.translate("ui.squad.pitch_hint"), UiTokens.FONT_XS, UiTokens.TEXT_MUTED
	)
	_pitch_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_pitch_hint_label)
	return panel


func _build_tactics_panel() -> PanelCard:
	var panel: PanelCard = make_panel(
		"TacticsPanel", LocaleManager.translate("ui.squad.panel_tactics")
	)
	_tactics_panel_title = panel_box(panel).get_node("TitleLabel") as Label
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_box(panel).add_child(scroll)
	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", UiTokens.SPACE_3)
	scroll.add_child(box)

	box.add_child(make_label("FORMATION", UiTokens.FONT_XS, UiTokens.TEXT_MUTED))
	formation_option = OptionButton.new()
	formation_option.name = "FormationOption"
	formation_option.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	formation_option.custom_minimum_size = Vector2(0.0, 36.0)
	formation_option.item_selected.connect(formation_selected.emit)
	box.add_child(formation_option)

	_team_tactics_label = make_label(
		LocaleManager.translate("ui.squad.team_tactics"), UiTokens.FONT_XS, UiTokens.TEXT_MUTED
	)
	box.add_child(_team_tactics_label)
	sliders_box = VBoxContainer.new()
	sliders_box.name = "SlidersBox"
	sliders_box.add_theme_constant_override("separation", UiTokens.SPACE_2)
	box.add_child(sliders_box)
	_build_slider_rows()

	var inspector_panel: PanelCard = PanelCard.new()
	inspector_panel.name = "SlotInspector"
	inspector_panel.elevated = true
	box.add_child(inspector_panel)
	inspector_box = VBoxContainer.new()
	inspector_box.name = "InspectorBox"
	inspector_box.add_theme_constant_override("separation", UiTokens.SPACE_2)
	inspector_panel.add_child(inspector_box)

	var setup_panel: PanelCard = PanelCard.new()
	setup_panel.name = "SetupPanel"
	setup_panel.elevated = true
	box.add_child(setup_panel)
	var setup_box: VBoxContainer = VBoxContainer.new()
	setup_box.add_theme_constant_override("separation", UiTokens.SPACE_2)
	setup_panel.add_child(setup_box)
	_tactical_setup_label = make_label(
		LocaleManager.translate("ui.squad.tactical_setup"), UiTokens.FONT_XS, UiTokens.TEXT_MUTED
	)
	setup_box.add_child(_tactical_setup_label)
	setup_option = OptionButton.new()
	setup_option.name = "HomeSetupOption"
	setup_option.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	setup_option.custom_minimum_size = Vector2(0.0, 36.0)
	setup_option.item_selected.connect(home_setup_selected.emit)
	setup_box.add_child(setup_option)
	setup_name_input = LineEdit.new()
	setup_name_input.name = "SetupNameInput"
	setup_name_input.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	setup_name_input.placeholder_text = LocaleManager.translate("ui.squad.setup_name_placeholder")
	setup_name_input.custom_minimum_size = Vector2(0.0, 36.0)
	setup_box.add_child(setup_name_input)
	var save_row: HFlowContainer = HFlowContainer.new()
	save_row.add_theme_constant_override("h_separation", UiTokens.SPACE_2)
	save_row.add_theme_constant_override("v_separation", UiTokens.SPACE_2)
	setup_box.add_child(save_row)
	save_copy_button = make_button(LocaleManager.translate("ui.squad.save_copy"))
	save_copy_button.pressed.connect(save_copy_pressed.emit)
	save_row.add_child(save_copy_button)
	overwrite_button = make_button(LocaleManager.translate("ui.squad.overwrite"))
	overwrite_button.pressed.connect(overwrite_pressed.emit)
	save_row.add_child(overwrite_button)
	delete_button = make_button(LocaleManager.translate("ui.common.delete"))
	delete_button.variant = ActionButton.Variant.DANGER
	delete_button.pressed.connect(delete_pressed.emit)
	save_row.add_child(delete_button)
	reset_button = make_button(LocaleManager.translate("ui.common.reset"))
	reset_button.variant = ActionButton.Variant.SECONDARY
	reset_button.pressed.connect(reset_pressed.emit)
	setup_box.add_child(reset_button)
	return panel


func _build_slider_rows() -> void:
	for field: String in SLIDER_FIELDS:
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", UiTokens.SPACE_2)
		sliders_box.add_child(row)
		var caption: Label = make_label(SLIDER_LABELS[field], UiTokens.FONT_XS, UiTokens.TEXT_MUTED)
		caption.custom_minimum_size = Vector2(84.0, 0.0)
		row.add_child(caption)
		var pills: HBoxContainer = HBoxContainer.new()
		pills.add_theme_constant_override("separation", UiTokens.SPACE_1)
		pills.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(pills)
		for value: int in range(1, 6):
			var pill_value: int = value
			var pill: ActionButton = make_button(str(value))
			pill.custom_minimum_size = Vector2(30.0, 30.0)
			pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pill.pressed.connect(slider_selected.emit.bind(field, pill_value))
			if not slider_pills.has(field):
				slider_pills[field] = []
			slider_pills[field].append(pill)
			pills.add_child(pill)


func build_confirm_overlay(on_discard: Callable, on_keep: Callable) -> Control:
	var overlay: Control = Control.new()
	overlay.name = "ConfirmOverlay"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(UiTokens.BG_CANVAS, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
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
	_confirm_title_label = make_label(
		LocaleManager.translate("ui.squad.confirm_title"), UiTokens.FONT_LG, UiTokens.ACCENT_GOLD
	)
	_confirm_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_confirm_title_label)
	_confirm_body_label = make_label(
		LocaleManager.translate("ui.squad.confirm_body"), UiTokens.FONT_SM, UiTokens.TEXT_MUTED
	)
	_confirm_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_confirm_body_label)
	var row: HFlowContainer = HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", UiTokens.SPACE_3)
	row.add_theme_constant_override("v_separation", UiTokens.SPACE_2)
	box.add_child(row)
	_confirm_discard_button = make_button(LocaleManager.translate("ui.squad.discard_switch"))
	_confirm_discard_button.variant = ActionButton.Variant.DANGER
	_confirm_discard_button.name = "DiscardButton"
	_confirm_discard_button.pressed.connect(on_discard)
	row.add_child(_confirm_discard_button)
	_confirm_keep_button = make_button(LocaleManager.translate("ui.squad.keep_editing"))
	_confirm_keep_button.variant = ActionButton.Variant.SECONDARY
	_confirm_keep_button.name = "KeepEditingButton"
	_confirm_keep_button.pressed.connect(on_keep)
	row.add_child(_confirm_keep_button)
	return overlay

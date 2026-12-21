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
const NARROW_TAB_LABELS: Array[String] = ["Squad", "Pitch", "Tactics"]

var home_option: OptionButton = null
var away_option: OptionButton = null
var away_setup_option: OptionButton = null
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

var _palette: ClubThemePalette = null
var _accent_buttons: Array[ActionButton] = []


func build() -> void:
	_build_match_bar()
	_build_warning_banner()
	_build_stage()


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
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func make_button(text: String) -> ActionButton:
	var button: ActionButton = ActionButton.new()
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
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.SPACE_3)
	bar.add_child(row)

	row.add_child(make_label("HOME", UiTokens.FONT_XS, UiTokens.TEXT_MUTED))
	home_option = OptionButton.new()
	home_option.name = "HomeClubOption"
	home_option.custom_minimum_size = Vector2(160.0, 36.0)
	home_option.item_selected.connect(home_club_selected.emit)
	row.add_child(home_option)

	row.add_child(make_label("AWAY", UiTokens.FONT_XS, UiTokens.TEXT_MUTED))
	away_option = OptionButton.new()
	away_option.name = "AwayClubOption"
	away_option.custom_minimum_size = Vector2(160.0, 36.0)
	away_option.item_selected.connect(away_club_selected.emit)
	row.add_child(away_option)

	row.add_child(make_label("AWAY SETUP", UiTokens.FONT_XS, UiTokens.TEXT_MUTED))
	away_setup_option = OptionButton.new()
	away_setup_option.name = "AwaySetupOption"
	away_setup_option.custom_minimum_size = Vector2(180.0, 36.0)
	away_setup_option.item_selected.connect(away_setup_selected.emit)
	row.add_child(away_setup_option)

	row.add_child(make_label("SEED", UiTokens.FONT_XS, UiTokens.TEXT_MUTED))
	seed_input = LineEdit.new()
	seed_input.name = "SeedInput"
	seed_input.custom_minimum_size = Vector2(90.0, 36.0)
	seed_input.placeholder_text = "random"
	row.add_child(seed_input)

	kickoff_button = make_button("KICKOFF")
	kickoff_button.name = "KickoffButton"
	kickoff_button.pressed.connect(kickoff_pressed.emit)
	row.add_child(kickoff_button)

	error_label = make_label("", UiTokens.FONT_SM, UiTokens.STATE_DANGER)
	error_label.name = "ErrorLabel"
	error_label.visible = false
	row.add_child(error_label)

	dirty_label = make_label("UNSAVED CHANGES", UiTokens.FONT_XS, UiTokens.STATE_WARNING)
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
	warning_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(warning_label)
	var dismiss: ActionButton = make_button("DISMISS")
	dismiss.variant = ActionButton.Variant.GHOST
	dismiss.pressed.connect(func() -> void: warning_banner.visible = false)
	row.add_child(dismiss)


func _build_stage() -> void:
	tab_bar = HBoxContainer.new()
	tab_bar.name = "NarrowTabs"
	tab_bar.add_theme_constant_override("separation", UiTokens.SPACE_2)
	tab_bar.visible = false
	add_child(tab_bar)
	for index: int in range(NARROW_TAB_LABELS.size()):
		var tab_index: int = index
		var button: ActionButton = make_button(NARROW_TAB_LABELS[index])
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
	var panel: PanelCard = make_panel("SquadPanel", "SQUAD")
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
	var panel: PanelCard = make_panel("PitchPanel", "TACTICS PITCH")
	var box: VBoxContainer = panel_box(panel)
	pitch_control = TacticsPitchControl.new()
	pitch_control.name = "TacticsPitch"
	pitch_control.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pitch_control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pitch_control.slot_selected.connect(pitch_slot_selected.emit)
	pitch_control.slot_anchor_changed.connect(pitch_anchor_changed.emit)
	box.add_child(pitch_control)
	var hint: Label = make_label(
		"Click a slot to inspect it. Drag outfield slots to reshape; the keeper stays locked.",
		UiTokens.FONT_XS,
		UiTokens.TEXT_MUTED
	)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(hint)
	return panel


func _build_tactics_panel() -> PanelCard:
	var panel: PanelCard = make_panel("TacticsPanel", "TACTICS")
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
	formation_option.custom_minimum_size = Vector2(0.0, 36.0)
	formation_option.item_selected.connect(formation_selected.emit)
	box.add_child(formation_option)

	box.add_child(make_label("TEAM TACTICS", UiTokens.FONT_XS, UiTokens.TEXT_MUTED))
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
	setup_box.add_child(make_label("TACTICAL SETUP", UiTokens.FONT_XS, UiTokens.TEXT_MUTED))
	setup_option = OptionButton.new()
	setup_option.name = "HomeSetupOption"
	setup_option.custom_minimum_size = Vector2(0.0, 36.0)
	setup_option.item_selected.connect(home_setup_selected.emit)
	setup_box.add_child(setup_option)
	setup_name_input = LineEdit.new()
	setup_name_input.name = "SetupNameInput"
	setup_name_input.placeholder_text = "custom setup name"
	setup_name_input.custom_minimum_size = Vector2(0.0, 36.0)
	setup_box.add_child(setup_name_input)
	var save_row: HBoxContainer = HBoxContainer.new()
	save_row.add_theme_constant_override("separation", UiTokens.SPACE_2)
	setup_box.add_child(save_row)
	save_copy_button = make_button("SAVE COPY")
	save_copy_button.pressed.connect(save_copy_pressed.emit)
	save_row.add_child(save_copy_button)
	overwrite_button = make_button("OVERWRITE")
	overwrite_button.pressed.connect(overwrite_pressed.emit)
	save_row.add_child(overwrite_button)
	delete_button = make_button("DELETE")
	delete_button.variant = ActionButton.Variant.DANGER
	delete_button.pressed.connect(delete_pressed.emit)
	save_row.add_child(delete_button)
	reset_button = make_button("RESET")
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
	var title: Label = make_label("UNSAVED TACTIC CHANGES", UiTokens.FONT_LG, UiTokens.ACCENT_GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var body: Label = make_label(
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
	var discard: ActionButton = make_button("DISCARD AND SWITCH")
	discard.variant = ActionButton.Variant.DANGER
	discard.name = "DiscardButton"
	discard.pressed.connect(on_discard)
	row.add_child(discard)
	var keep: ActionButton = make_button("KEEP EDITING")
	keep.variant = ActionButton.Variant.SECONDARY
	keep.name = "KeepEditingButton"
	keep.pressed.connect(on_keep)
	row.add_child(keep)
	return overlay

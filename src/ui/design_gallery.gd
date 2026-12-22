extends Control

var theme_context: UiThemeContext = UiThemeContext.new()
var registry: DataRegistry = DataRegistry.new()
var club_options: Array[ClubData] = []
var active_club_index: int = 0

var _shell: ResponsiveShell
var _gallery_content: VBoxContainer
var _title_label: Label
var _intro_label: Label
var _club_label: Label
var _neutral_button: ActionButton
var _managed_button: ActionButton
var _browse_button: ActionButton
var _primary_button: ActionButton
var _secondary_button: ActionButton
var _ghost_button: ActionButton
var _danger_button: ActionButton
var _theme_preview: PanelCard
var _ui_theme_script: GDScript


func _ready() -> void:
	UiInputConfig.register_default_actions()
	_ui_theme_script = load("res://src/ui/theme/ui_theme.gd")
	_load_clubs()
	_apply_theme()
	_build_gallery()
	retranslate()
	theme_context.palette_changed.connect(_on_palette_changed)
	_on_palette_changed(theme_context.resolve_palette())


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		retranslate()


func retranslate() -> void:
	if _shell != null:
		(
			_shell
			. set_nav_items(
				[
					{"id": "overview", "label": LocaleManager.translate("ui.gallery.nav_overview")},
					{"id": "theme", "label": LocaleManager.translate("ui.gallery.nav_theme")},
					{"id": "tokens", "label": LocaleManager.translate("ui.gallery.nav_tokens")},
					{"id": "player", "label": LocaleManager.translate("ui.gallery.nav_player")},
				]
			)
		)
		_shell.set_active_route("theme")
	if _title_label != null:
		_title_label.text = LocaleManager.translate("ui.gallery.title")
	if _intro_label != null:
		_intro_label.text = LocaleManager.translate("ui.gallery.intro")
	if _neutral_button != null:
		_neutral_button.text = LocaleManager.translate("ui.gallery.neutral")
	if _managed_button != null:
		_managed_button.text = LocaleManager.translate("ui.gallery.managed_club")
	if _browse_button != null:
		_browse_button.text = LocaleManager.translate("ui.gallery.browse_next_club")
	if _primary_button != null:
		_primary_button.text = LocaleManager.translate("ui.gallery.primary")
	if _secondary_button != null:
		_secondary_button.text = LocaleManager.translate("ui.gallery.secondary")
	if _ghost_button != null:
		_ghost_button.text = LocaleManager.translate("ui.gallery.ghost")
	if _danger_button != null:
		_danger_button.text = LocaleManager.translate("ui.gallery.danger")
	_refresh_club_label()


func _apply_theme() -> void:
	var theme: Theme = _ui_theme_script.call("build_theme")
	theme_context.set_screen_scope(UiThemeContext.MANAGED_CLUB)
	if not club_options.is_empty():
		theme_context.set_managed_club(club_options[active_club_index])
	var palette: ClubThemePalette = theme_context.resolve_palette()
	_ui_theme_script.call("apply_club_palette", theme, palette)
	set_theme(theme)


func _load_clubs() -> void:
	var result: LoadResultData = registry.load_all("res://data")
	if result.errors.is_empty():
		club_options = registry.list_clubs()


func _build_gallery() -> void:
	_shell = load("res://src/ui/layout/responsive_shell.gd").new()
	_shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	(
		_shell
		. set_nav_items(
			[
				{"id": "overview", "label": "Overview"},
				{"id": "theme", "label": "Theme"},
				{"id": "tokens", "label": "Tokens"},
				{"id": "player", "label": "Player"},
			]
		)
	)
	_shell.set_active_route("theme")
	add_child(_shell)

	_gallery_content = VBoxContainer.new()
	_gallery_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gallery_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_gallery_content.add_theme_constant_override("separation", UiTokens.SPACE_4)
	_shell.get_content_container().add_child(_gallery_content)

	_title_label = Label.new()
	_title_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_title_label.text = LocaleManager.translate("ui.gallery.title")
	_title_label.add_theme_font_size_override("font_size", UiTokens.FONT_2XL)
	_gallery_content.add_child(_title_label)

	_intro_label = Label.new()
	_intro_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_intro_label.text = LocaleManager.translate("ui.gallery.intro")
	_intro_label.add_theme_color_override("font_color", UiTokens.TEXT_MUTED)
	_gallery_content.add_child(_intro_label)

	_add_theme_preview()
	_add_component_preview()
	_add_player_preview()


func _add_theme_preview() -> void:
	_theme_preview = PanelCard.new()
	_theme_preview.elevated = true
	_gallery_content.add_child(_theme_preview)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.SPACE_4)
	_theme_preview.add_child(row)

	_club_label = Label.new()
	_club_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_club_label.text = LocaleManager.translate("ui.gallery.club_theme")
	_club_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_club_label)

	_neutral_button = ActionButton.new()
	_neutral_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_neutral_button.text = LocaleManager.translate("ui.gallery.neutral")
	_neutral_button.variant = ActionButton.Variant.SECONDARY
	_neutral_button.pressed.connect(_set_neutral)
	row.add_child(_neutral_button)

	_managed_button = ActionButton.new()
	_managed_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_managed_button.text = LocaleManager.translate("ui.gallery.managed_club")
	_managed_button.variant = ActionButton.Variant.PRIMARY
	_managed_button.pressed.connect(_set_managed_club)
	row.add_child(_managed_button)

	_browse_button = ActionButton.new()
	_browse_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_browse_button.text = LocaleManager.translate("ui.gallery.browse_next_club")
	_browse_button.variant = ActionButton.Variant.SECONDARY
	_browse_button.pressed.connect(_browse_next_club)
	row.add_child(_browse_button)
	_refresh_club_label()


func _add_component_preview() -> void:
	var panel: PanelCard = PanelCard.new()
	panel.elevated = true
	_gallery_content.add_child(panel)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.SPACE_3)
	panel.add_child(row)

	_primary_button = ActionButton.new()
	_primary_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_primary_button.text = LocaleManager.translate("ui.gallery.primary")
	row.add_child(_primary_button)

	_secondary_button = ActionButton.new()
	_secondary_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_secondary_button.text = LocaleManager.translate("ui.gallery.secondary")
	_secondary_button.variant = ActionButton.Variant.SECONDARY
	row.add_child(_secondary_button)

	_ghost_button = ActionButton.new()
	_ghost_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_ghost_button.text = LocaleManager.translate("ui.gallery.ghost")
	_ghost_button.variant = ActionButton.Variant.GHOST
	row.add_child(_ghost_button)

	_danger_button = ActionButton.new()
	_danger_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_danger_button.text = LocaleManager.translate("ui.gallery.danger")
	_danger_button.variant = ActionButton.Variant.DANGER
	row.add_child(_danger_button)

	var role_badge: BadgePill = BadgePill.new()
	role_badge.text = "MID"
	role_badge.accent_color = UiTokens.ACCENT_GREEN
	row.add_child(role_badge)

	var stamina: StatBar = StatBar.new()
	stamina.bar_ratio = 0.72
	row.add_child(stamina)


func _add_player_preview() -> void:
	var panel: PanelCard = PanelCard.new()
	panel.custom_minimum_size = Vector2(0.0, 180.0)
	_gallery_content.add_child(panel)

	var row: HBoxContainer = HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", UiTokens.SPACE_8)
	panel.add_child(row)

	for role_index: int in range(4):
		var preview_wrapper: Control = Control.new()
		preview_wrapper.custom_minimum_size = Vector2(64.0, 64.0)
		var token: PlayerTokenView = PlayerTokenView.new()
		var role: String = ["GK", "DEF", "MID", "FWD"][role_index]
		var spec: PlayerTokenSpec = PlayerTokenSpec.new().with_values(
			1 + role_index,
			role,
			Color("#d8b36b"),
			UiTokens.BG_CANVAS,
			UiTokens.BG_CANVAS,
			1.0 - (role_index * 0.2),
			role_index == 2,
			true
		)
		token.apply_spec(spec)
		token.position = Vector2(32.0, 32.0)
		preview_wrapper.add_child(token)
		row.add_child(preview_wrapper)


func _set_neutral() -> void:
	theme_context.set_screen_scope(UiThemeContext.NEUTRAL)
	_refresh_club_label()


func _set_managed_club() -> void:
	theme_context.set_screen_scope(UiThemeContext.MANAGED_CLUB)
	_refresh_club_label()


func _browse_next_club() -> void:
	if club_options.is_empty():
		return
	active_club_index = (active_club_index + 1) % club_options.size()
	theme_context.browse_club(club_options[active_club_index])
	theme_context.set_screen_scope(UiThemeContext.BROWSED_CLUB)
	_refresh_club_label()


func _refresh_club_label() -> void:
	if _club_label == null:
		return
	var text_value: String = LocaleManager.translate("ui.gallery.neutral_gold")
	if theme_context.screen_scope == UiThemeContext.BROWSED_CLUB and not club_options.is_empty():
		text_value = LocaleManager.translate(
			"ui.gallery.browsing_prefix", {"name": club_options[active_club_index].name}
		)
	elif (
		theme_context.screen_scope == UiThemeContext.MANAGED_CLUB
		and theme_context.managed_club != null
	):
		text_value = LocaleManager.translate(
			"ui.gallery.managed_prefix", {"name": theme_context.managed_club.name}
		)
	_club_label.text = text_value


func _on_palette_changed(palette: ClubThemePalette) -> void:
	var active_theme: Theme = get_theme()
	if active_theme != null:
		_ui_theme_script.call("apply_club_palette", active_theme, palette)
	if _shell != null:
		_shell.set_theme_palette(palette)
	for node: Node in find_children("*", "ActionButton", true, false):
		(node as ActionButton).apply_palette(palette)
	_refresh_club_label()

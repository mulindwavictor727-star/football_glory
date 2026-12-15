class_name UiTheme
extends RefCounted

const DEFAULT_FONT_DIR: String = "res://Assets/fonts"


static func build_theme(font_dir: String = DEFAULT_FONT_DIR) -> Theme:
	var theme: Theme = Theme.new()
	var display_font: Font = _load_font(font_dir, "BarlowCondensed.ttf")
	var body_font: Font = _load_font(font_dir, "Inter.ttf")
	var mono_font: Font = _load_font(font_dir, "JetBrainsMono.ttf")
	theme.set_font("font", "HeaderLarge", display_font)

	var panel: StyleBoxFlat = StyleBoxFlat.new()
	panel.bg_color = UiTokens.BG_PANEL
	panel.border_width_left = 1
	panel.border_width_right = 1
	panel.border_width_top = 1
	panel.border_width_bottom = 1
	panel.border_color = UiTokens.BORDER_SUBTLE
	panel.corner_radius_top_left = UiTokens.RADIUS_MD
	panel.corner_radius_top_right = UiTokens.RADIUS_MD
	panel.corner_radius_bottom_left = UiTokens.RADIUS_MD
	panel.corner_radius_bottom_right = UiTokens.RADIUS_MD
	panel.content_margin_left = UiTokens.SPACE_4
	panel.content_margin_right = UiTokens.SPACE_4
	panel.content_margin_top = UiTokens.SPACE_3
	panel.content_margin_bottom = UiTokens.SPACE_3
	theme.set_stylebox("panel", "Panel", panel)
	theme.set_color("font_color", "Label", UiTokens.TEXT_PRIMARY)
	theme.set_font("font", "Label", body_font)
	theme.set_font_size("font_size", "Label", UiTokens.FONT_SM)
	theme.set_font("font", "Button", body_font)
	theme.set_font("font", "ProgressBar", mono_font)
	_apply_button_styles(theme)
	_apply_progress_styles(theme)
	_apply_option_button_styles(theme, body_font)
	_apply_line_edit_styles(theme, body_font)
	_apply_popup_menu_styles(theme, body_font)
	apply_club_palette(theme, ClubThemePalette.new())
	return theme


static func apply_club_palette(theme: Theme, palette: ClubThemePalette) -> void:
	if theme == null or palette == null:
		return
	theme.set_color("font_color", "Label", UiTokens.TEXT_PRIMARY)
	var button_accent: StyleBoxFlat = _button_style(palette.accent, palette.accent)
	theme.set_stylebox("normal", "Button", button_accent)
	theme.set_stylebox(
		"hover", "Button", _button_style(palette.accent.lightened(0.10), palette.accent)
	)
	theme.set_stylebox(
		"pressed", "Button", _button_style(palette.accent.darkened(0.12), palette.accent)
	)
	theme.set_color("font_color", "Button", palette.text_on_accent)
	theme.set_color("font_hover_color", "Button", palette.text_on_accent)
	theme.set_color("font_pressed_color", "Button", palette.text_on_accent)


static func _load_font(font_dir: String, file_name: String) -> Font:
	var path: String = font_dir.rstrip("/") + "/" + file_name
	if FileAccess.file_exists(path):
		var font_file: FontFile = FontFile.new()
		if font_file.load_dynamic_font(path) == OK:
			return font_file
		push_warning("Missing or invalid UI font: %s" % path)
		return ThemeDB.fallback_font
	return ThemeDB.fallback_font


static func _button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.border_color = border
	style.corner_radius_top_left = UiTokens.RADIUS_SM
	style.corner_radius_top_right = UiTokens.RADIUS_SM
	style.corner_radius_bottom_left = UiTokens.RADIUS_SM
	style.corner_radius_bottom_right = UiTokens.RADIUS_SM
	style.content_margin_left = UiTokens.SPACE_3
	style.content_margin_right = UiTokens.SPACE_3
	style.content_margin_top = UiTokens.SPACE_2
	style.content_margin_bottom = UiTokens.SPACE_2
	return style


static func _apply_button_styles(theme: Theme) -> void:
	var normal: StyleBoxFlat = _button_style(UiTokens.ACCENT_GOLD, UiTokens.ACCENT_GOLD)
	var hover: StyleBoxFlat = _button_style(Color(UiTokens.ACCENT_GOLD, 0.82), UiTokens.ACCENT_GOLD)
	var pressed: StyleBoxFlat = _button_style(
		Color(UiTokens.ACCENT_GOLD, 0.66), UiTokens.ACCENT_GOLD
	)
	var disabled: StyleBoxFlat = _button_style(UiTokens.BG_PANEL_ELEVATED, UiTokens.BORDER_SUBTLE)
	theme.set_stylebox("normal", "Button", normal)
	theme.set_stylebox("hover", "Button", hover)
	theme.set_stylebox("pressed", "Button", pressed)
	theme.set_stylebox("disabled", "Button", disabled)
	theme.set_color("font_color", "Button", UiTokens.BG_CANVAS)
	theme.set_color("font_hover_color", "Button", UiTokens.BG_CANVAS)
	theme.set_color("font_pressed_color", "Button", UiTokens.BG_CANVAS)
	theme.set_color("font_disabled_color", "Button", UiTokens.TEXT_FAINT)
	theme.set_color("icon_normal_color", "Button", UiTokens.BG_CANVAS)


static func _apply_option_button_styles(theme: Theme, font: Font) -> void:
	theme.set_font("font", "OptionButton", font)
	theme.set_font_size("font_size", "OptionButton", UiTokens.FONT_SM)
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = (
			UiTokens.BG_PANEL_ELEVATED
			if state != "hover"
			else UiTokens.BG_PANEL_ELEVATED.lightened(0.06)
		)
		style.border_width_left = 1
		style.border_width_right = 1
		style.border_width_top = 1
		style.border_width_bottom = 1
		style.border_color = (UiTokens.ACCENT_GOLD if state == "focus" else UiTokens.BORDER_LIGHT)
		if state == "focus":
			style.border_width_left = 2
			style.border_width_right = 2
			style.border_width_top = 2
			style.border_width_bottom = 2
		style.corner_radius_top_left = UiTokens.RADIUS_SM
		style.corner_radius_top_right = UiTokens.RADIUS_SM
		style.corner_radius_bottom_left = UiTokens.RADIUS_SM
		style.corner_radius_bottom_right = UiTokens.RADIUS_SM
		style.content_margin_left = UiTokens.SPACE_3
		style.content_margin_right = UiTokens.SPACE_3
		style.content_margin_top = UiTokens.SPACE_2
		style.content_margin_bottom = UiTokens.SPACE_2
		theme.set_stylebox(state, "OptionButton", style)
	theme.set_color("font_color", "OptionButton", UiTokens.TEXT_PRIMARY)
	theme.set_color("font_hover_color", "OptionButton", UiTokens.TEXT_PRIMARY)
	theme.set_color("font_pressed_color", "OptionButton", UiTokens.TEXT_PRIMARY)
	theme.set_color("font_disabled_color", "OptionButton", UiTokens.TEXT_FAINT)
	theme.set_color("arrow_color", "OptionButton", UiTokens.TEXT_MUTED)


static func _apply_line_edit_styles(theme: Theme, font: Font) -> void:
	theme.set_font("font", "LineEdit", font)
	theme.set_font_size("font_size", "LineEdit", UiTokens.FONT_SM)
	for state: String in ["normal", "focus", "read_only"]:
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = UiTokens.BG_PANEL_ELEVATED
		style.border_width_left = 1
		style.border_width_right = 1
		style.border_width_top = 1
		style.border_width_bottom = 1
		style.border_color = (UiTokens.ACCENT_GOLD if state == "focus" else UiTokens.BORDER_LIGHT)
		if state == "focus":
			style.border_width_left = 2
			style.border_width_right = 2
			style.border_width_top = 2
			style.border_width_bottom = 2
		style.corner_radius_top_left = UiTokens.RADIUS_SM
		style.corner_radius_top_right = UiTokens.RADIUS_SM
		style.corner_radius_bottom_left = UiTokens.RADIUS_SM
		style.corner_radius_bottom_right = UiTokens.RADIUS_SM
		style.content_margin_left = UiTokens.SPACE_3
		style.content_margin_right = UiTokens.SPACE_3
		style.content_margin_top = UiTokens.SPACE_2
		style.content_margin_bottom = UiTokens.SPACE_2
		theme.set_stylebox(state, "LineEdit", style)
	theme.set_color("font_color", "LineEdit", UiTokens.TEXT_PRIMARY)
	theme.set_color("font_placeholder_color", "LineEdit", UiTokens.TEXT_FAINT)
	theme.set_color("caret_color", "LineEdit", UiTokens.ACCENT_GOLD)
	theme.set_color("selection_color", "LineEdit", Color(UiTokens.ACCENT_GOLD, 0.35))


static func _apply_popup_menu_styles(theme: Theme, font: Font) -> void:
	theme.set_font("font", "PopupMenu", font)
	theme.set_font_size("font_size", "PopupMenu", UiTokens.FONT_SM)
	var panel: StyleBoxFlat = StyleBoxFlat.new()
	panel.bg_color = UiTokens.BG_PANEL_ELEVATED
	panel.border_width_left = 1
	panel.border_width_right = 1
	panel.border_width_top = 1
	panel.border_width_bottom = 1
	panel.border_color = UiTokens.BORDER_LIGHT
	panel.corner_radius_top_left = UiTokens.RADIUS_MD
	panel.corner_radius_top_right = UiTokens.RADIUS_MD
	panel.corner_radius_bottom_left = UiTokens.RADIUS_MD
	panel.corner_radius_bottom_right = UiTokens.RADIUS_MD
	panel.content_margin_left = UiTokens.SPACE_1
	panel.content_margin_right = UiTokens.SPACE_1
	panel.content_margin_top = UiTokens.SPACE_1
	panel.content_margin_bottom = UiTokens.SPACE_1
	theme.set_stylebox("panel", "PopupMenu", panel)
	var hover: StyleBoxFlat = StyleBoxFlat.new()
	hover.bg_color = UiTokens.BG_PANEL
	hover.corner_radius_top_left = UiTokens.RADIUS_SM
	hover.corner_radius_top_right = UiTokens.RADIUS_SM
	hover.corner_radius_bottom_left = UiTokens.RADIUS_SM
	hover.corner_radius_bottom_right = UiTokens.RADIUS_SM
	theme.set_stylebox("hover", "PopupMenu", hover)
	theme.set_color("font_color", "PopupMenu", UiTokens.TEXT_PRIMARY)
	theme.set_color("font_hover_color", "PopupMenu", UiTokens.TEXT_PRIMARY)
	theme.set_color("font_accelerator_color", "PopupMenu", UiTokens.TEXT_MUTED)
	theme.set_color("font_hover_accelerator_color", "PopupMenu", UiTokens.TEXT_MUTED)


static func _apply_progress_styles(theme: Theme) -> void:
	var background: StyleBoxFlat = StyleBoxFlat.new()
	background.bg_color = UiTokens.BG_PANEL_ELEVATED
	background.corner_radius_top_left = 4
	background.corner_radius_top_right = 4
	background.corner_radius_bottom_left = 4
	background.corner_radius_bottom_right = 4
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = UiTokens.ACCENT_GREEN
	fill.corner_radius_top_left = 4
	fill.corner_radius_top_right = 4
	fill.corner_radius_bottom_left = 4
	fill.corner_radius_bottom_right = 4
	theme.set_stylebox("background", "ProgressBar", background)
	theme.set_stylebox("fill", "ProgressBar", fill)

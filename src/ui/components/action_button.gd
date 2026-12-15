class_name ActionButton
extends Button

enum Variant { PRIMARY, SECONDARY, GHOST, DANGER }

@export var variant: Variant = Variant.PRIMARY
@export var accent_color: Color = UiTokens.ACCENT_GOLD


func _ready() -> void:
	_apply_variant()
	custom_minimum_size.y = maxf(custom_minimum_size.y, 36.0)
	focus_mode = Control.FOCUS_ALL


func set_variant(value: Variant) -> void:
	variant = value
	if is_inside_tree():
		_apply_variant()


func apply_palette(palette: ClubThemePalette) -> void:
	accent_color = palette.accent if palette != null else UiTokens.ACCENT_GOLD
	if is_inside_tree():
		_apply_variant()


func _apply_variant() -> void:
	match variant:
		Variant.PRIMARY:
			_apply_colors(
				accent_color, accent_color, ContrastGuard.pick_text_color(accent_color), false
			)
		Variant.SECONDARY:
			_apply_colors(
				UiTokens.BG_PANEL_ELEVATED, UiTokens.BORDER_LIGHT, UiTokens.TEXT_PRIMARY, false
			)
		Variant.GHOST:
			_apply_colors(
				Color(1.0, 1.0, 1.0, 0.0), Color(1.0, 1.0, 1.0, 0.0), UiTokens.TEXT_MUTED, true
			)
		Variant.DANGER:
			_apply_colors(
				UiTokens.STATE_DANGER,
				UiTokens.STATE_DANGER,
				ContrastGuard.pick_text_color(UiTokens.STATE_DANGER),
				false
			)


func _apply_colors(
	background: Color, border: Color, text_color: Color, transparent_hover: bool
) -> void:
	add_theme_stylebox_override("normal", _style(background, border))
	var hover_background: Color = (
		Color(text_color, 0.08) if transparent_hover else background.lightened(0.10)
	)
	add_theme_stylebox_override("hover", _style(hover_background, border.lightened(0.12)))
	add_theme_stylebox_override("pressed", _style(background.darkened(0.12), border))
	add_theme_stylebox_override(
		"disabled", _style(UiTokens.BG_PANEL_ELEVATED, UiTokens.BORDER_SUBTLE)
	)
	var focus_style: StyleBoxFlat = _style(background, UiTokens.ACCENT_GOLD)
	focus_style.border_width_left = 2
	focus_style.border_width_right = 2
	focus_style.border_width_top = 2
	focus_style.border_width_bottom = 2
	add_theme_stylebox_override("focus", focus_style)
	add_theme_color_override("font_color", text_color)
	add_theme_color_override("font_hover_color", text_color)
	add_theme_color_override("font_pressed_color", text_color)
	add_theme_color_override("font_disabled_color", UiTokens.TEXT_FAINT)


func _style(background: Color, border: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = background
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.border_color = border
	style.corner_radius_top_left = UiTokens.RADIUS_SM
	style.corner_radius_top_right = UiTokens.RADIUS_SM
	style.corner_radius_bottom_left = UiTokens.RADIUS_SM
	style.corner_radius_bottom_right = UiTokens.RADIUS_SM
	style.content_margin_left = UiTokens.SPACE_4
	style.content_margin_right = UiTokens.SPACE_4
	style.content_margin_top = UiTokens.SPACE_2
	style.content_margin_bottom = UiTokens.SPACE_2
	return style

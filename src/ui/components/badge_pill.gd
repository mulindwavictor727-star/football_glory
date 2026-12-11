class_name BadgePill
extends Label

@export var accent_color: Color = UiTokens.ACCENT_GOLD


func _ready() -> void:
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	custom_minimum_size = Vector2(48.0, 24.0)
	_apply_accent(accent_color)


func set_accent_color(value: Color) -> void:
	accent_color = value
	if is_inside_tree():
		_apply_accent(value)


func _apply_accent(value: Color) -> void:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = value
	style.corner_radius_top_left = 12
	style.corner_radius_top_right = 12
	style.corner_radius_bottom_left = 12
	style.corner_radius_bottom_right = 12
	style.content_margin_left = UiTokens.SPACE_2
	style.content_margin_right = UiTokens.SPACE_2
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	add_theme_stylebox_override("normal", style)
	add_theme_color_override("font_color", ContrastGuard.pick_text_color(value))

class_name StatBar
extends ProgressBar

@export var bar_color: Color = UiTokens.ACCENT_GREEN
@export var bar_ratio: float = 0.5


func _ready() -> void:
	min_value = 0.0
	max_value = 1.0
	value = clampf(bar_ratio, 0.0, 1.0)
	show_percentage = false
	custom_minimum_size = Vector2(80.0, 8.0)
	_apply_color(bar_color)


func set_bar_ratio(value: float) -> void:
	bar_ratio = clampf(value, 0.0, 1.0)
	if is_inside_tree():
		self.value = bar_ratio


func set_bar_color(value: Color) -> void:
	bar_color = value
	if is_inside_tree():
		_apply_color(value)


func _apply_color(value: Color) -> void:
	var background: StyleBoxFlat = StyleBoxFlat.new()
	background.bg_color = UiTokens.BG_PANEL_ELEVATED
	background.corner_radius_top_left = 4
	background.corner_radius_top_right = 4
	background.corner_radius_bottom_left = 4
	background.corner_radius_bottom_right = 4
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = value
	fill.corner_radius_top_left = 4
	fill.corner_radius_top_right = 4
	fill.corner_radius_bottom_left = 4
	fill.corner_radius_bottom_right = 4
	add_theme_stylebox_override("background", background)
	add_theme_stylebox_override("fill", fill)

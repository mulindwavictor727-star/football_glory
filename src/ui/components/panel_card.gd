class_name PanelCard
extends PanelContainer

var elevated: bool = false


func _ready() -> void:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = (UiTokens.BG_PANEL_ELEVATED if elevated else UiTokens.BG_PANEL)
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.border_color = UiTokens.BORDER_SUBTLE
	style.corner_radius_top_left = UiTokens.RADIUS_MD
	style.corner_radius_top_right = UiTokens.RADIUS_MD
	style.corner_radius_bottom_left = UiTokens.RADIUS_MD
	style.corner_radius_bottom_right = UiTokens.RADIUS_MD
	style.content_margin_left = UiTokens.SPACE_4
	style.content_margin_right = UiTokens.SPACE_4
	style.content_margin_top = UiTokens.SPACE_4
	style.content_margin_bottom = UiTokens.SPACE_4
	add_theme_stylebox_override("panel", style)

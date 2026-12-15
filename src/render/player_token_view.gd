class_name PlayerTokenView
extends Node2D

var spec: PlayerTokenSpec = PlayerTokenSpec.new()


func apply_spec(value: PlayerTokenSpec) -> void:
	if value == null:
		return
	spec = value
	queue_redraw()


func _draw() -> void:
	var center: Vector2 = Vector2.ZERO
	var kit_radius: float = 22.0
	var outline_visible: bool = ContrastGuard.needs_turf_outline(
		spec.primary_color, UiTokens.PITCH_TURF
	)

	if outline_visible:
		draw_circle(center, kit_radius + 4.0, Color("#f7f3df"))
	if spec.is_selected:
		draw_circle(center, kit_radius + 7.0, UiTokens.ACCENT_GOLD)
	draw_circle(center, kit_radius, spec.primary_color)

	var secondary_path: PackedVector2Array = PackedVector2Array(
		[
			center + Vector2(-kit_radius, 0.0),
			center + Vector2(0.0, -kit_radius),
			center + Vector2(kit_radius, 0.0),
		]
	)
	draw_colored_polygon(secondary_path, spec.secondary_color)
	draw_circle(center, kit_radius - 7.0, spec.primary_color)

	var font: Font = ThemeDB.fallback_font
	var number_text: String = str(spec.shirt_number)
	var number_size: Vector2 = font.get_string_size(
		number_text, HORIZONTAL_ALIGNMENT_CENTER, -1, UiTokens.FONT_LG
	)
	draw_string(
		font,
		center - Vector2(number_size.x * 0.5, number_size.y * -0.18),
		number_text,
		HORIZONTAL_ALIGNMENT_CENTER,
		-1,
		UiTokens.FONT_LG,
		spec.number_color
	)
	_draw_role_badge()
	if spec.show_stamina_ring:
		_draw_stamina_ring()


func _draw_role_badge() -> void:
	var badge_position: Vector2 = Vector2(18.0, 18.0)
	var badge_size: Vector2 = Vector2(30.0, 14.0)
	draw_rect(Rect2(badge_position, badge_size), UiTokens.BG_CANVAS)
	draw_rect(Rect2(badge_position, badge_size), UiTokens.BORDER_LIGHT, false, 1.0)
	var font: Font = ThemeDB.fallback_font
	draw_string(
		font,
		badge_position + Vector2(3.0, 11.0),
		spec.role_group,
		HORIZONTAL_ALIGNMENT_CENTER,
		24.0,
		UiTokens.FONT_XS,
		UiTokens.TEXT_PRIMARY
	)


func _draw_stamina_ring() -> void:
	var stamina_color: Color = UiTokens.ACCENT_GREEN
	if spec.stamina_ratio < 0.35:
		stamina_color = UiTokens.STATE_DANGER
	elif spec.stamina_ratio < 0.65:
		stamina_color = UiTokens.STATE_WARNING
	draw_arc(
		Vector2.ZERO,
		27.0,
		-PI * 0.5,
		-PI * 0.5 + (TAU * spec.stamina_ratio),
		32,
		stamina_color,
		3.0,
		true
	)

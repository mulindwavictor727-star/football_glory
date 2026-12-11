class_name ContrastGuard
extends RefCounted

const DARK_TEXT: Color = Color("#07111d")
const LIGHT_TEXT: Color = Color("#e9eef2")
const TURF_OUTLINE_THRESHOLD: float = 2.2


static func relative_luminance(color: Color) -> float:
	var red: float = _linear_channel(color.r)
	var green: float = _linear_channel(color.g)
	var blue: float = _linear_channel(color.b)
	return (0.2126 * red) + (0.7152 * green) + (0.0722 * blue)


static func contrast_ratio(first: Color, second: Color) -> float:
	var first_luminance: float = relative_luminance(first)
	var second_luminance: float = relative_luminance(second)
	var lighter: float = max(first_luminance, second_luminance)
	var darker: float = min(first_luminance, second_luminance)
	return (lighter + 0.05) / (darker + 0.05)


static func pick_text_color(background: Color) -> Color:
	var dark_ratio: float = contrast_ratio(background, DARK_TEXT)
	var light_ratio: float = contrast_ratio(background, LIGHT_TEXT)
	if dark_ratio >= light_ratio:
		return DARK_TEXT
	return LIGHT_TEXT


static func safe_club_accent(raw: Color) -> Color:
	var luminance: float = relative_luminance(raw)
	if luminance > 0.58:
		luminance = 0.58
	if luminance < 0.10:
		luminance = 0.10
	var scale: float = luminance / max(relative_luminance(raw), 0.0001)
	var safe: Color = Color(
		clampf(raw.r * scale, 0.0, 1.0),
		clampf(raw.g * scale, 0.0, 1.0),
		clampf(raw.b * scale, 0.0, 1.0),
		raw.a
	)
	if relative_luminance(raw) < 0.0001:
		safe = Color(0.35, 0.35, 0.35, raw.a)
	if contrast_ratio(safe, pick_text_color(safe)) < 4.5:
		return _find_safe_accent(safe)
	return safe


static func needs_turf_outline(kit_primary: Color, turf_color: Color) -> bool:
	return contrast_ratio(kit_primary, turf_color) < TURF_OUTLINE_THRESHOLD


static func _linear_channel(channel: float) -> float:
	if channel <= 0.04045:
		return channel / 12.92
	return pow((channel + 0.055) / 1.055, 2.4)


static func _find_safe_accent(raw: Color) -> Color:
	var candidate: Color = raw
	for _step: int in range(100):
		candidate = candidate.lerp(DARK_TEXT, 0.08)
		if contrast_ratio(candidate, pick_text_color(candidate)) >= 4.5:
			return candidate
	for _step: int in range(100):
		candidate = candidate.lerp(LIGHT_TEXT, 0.08)
		if contrast_ratio(candidate, pick_text_color(candidate)) >= 4.5:
			return candidate
	return candidate

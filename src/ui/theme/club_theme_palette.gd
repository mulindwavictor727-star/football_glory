class_name ClubThemePalette
extends RefCounted

var club_id: String = ""
var primary: Color = UiTokens.ACCENT_GOLD
var secondary: Color = UiTokens.TEXT_PRIMARY
var accent: Color = UiTokens.ACCENT_GOLD
var accent_soft: Color = UiTokens.ACCENT_GOLD
var text_on_accent: Color = ContrastGuard.DARK_TEXT
var is_neutral: bool = true


func with_values(
	p_club_id: String,
	p_primary: Color,
	p_secondary: Color,
	p_accent: Color,
	p_accent_soft: Color,
	p_is_neutral: bool
) -> ClubThemePalette:
	club_id = p_club_id
	primary = p_primary
	secondary = p_secondary
	accent = p_accent
	accent_soft = p_accent_soft
	text_on_accent = ContrastGuard.pick_text_color(p_accent)
	is_neutral = p_is_neutral
	return self

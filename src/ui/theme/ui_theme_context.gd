class_name UiThemeContext
extends RefCounted

signal palette_changed(palette: ClubThemePalette)

const NEUTRAL: String = "NEUTRAL"
const MANAGED_CLUB: String = "MANAGED_CLUB"
const BROWSED_CLUB: String = "BROWSED_CLUB"

var managed_club: ClubData = null
var browsed_club: ClubData = null
var screen_scope: String = NEUTRAL


func set_managed_club(club: ClubData) -> void:
	managed_club = club
	palette_changed.emit(resolve_palette())


func browse_club(club: ClubData) -> void:
	browsed_club = club
	if screen_scope == BROWSED_CLUB:
		palette_changed.emit(resolve_palette())


func set_screen_scope(scope: String) -> void:
	if scope != NEUTRAL and scope != MANAGED_CLUB and scope != BROWSED_CLUB:
		scope = NEUTRAL
	screen_scope = scope
	if scope == NEUTRAL or scope == MANAGED_CLUB:
		browsed_club = null
	palette_changed.emit(resolve_palette())


func resolve_palette() -> ClubThemePalette:
	var neutral: ClubThemePalette = ClubThemePalette.new().with_values(
		"",
		UiTokens.ACCENT_GOLD,
		UiTokens.TEXT_PRIMARY,
		UiTokens.ACCENT_GOLD,
		Color(UiTokens.ACCENT_GOLD, 0.18),
		true
	)

	if screen_scope == BROWSED_CLUB and browsed_club != null:
		return _club_palette(browsed_club)
	if screen_scope == MANAGED_CLUB and managed_club != null:
		return _club_palette(managed_club)
	return neutral


func _club_palette(club: ClubData) -> ClubThemePalette:
	var kit: KitPaletteData = club.home_kit
	if kit == null:
		return ClubThemePalette.new().with_values(
			club.id,
			UiTokens.ACCENT_GOLD,
			UiTokens.TEXT_PRIMARY,
			UiTokens.ACCENT_GOLD,
			Color(UiTokens.ACCENT_GOLD, 0.18),
			false
		)
	var raw_primary: Color = Color.html(kit.primary_hex)
	var raw_secondary: Color = Color.html(kit.secondary_hex)
	var accent: Color = ContrastGuard.safe_club_accent(raw_primary)
	return ClubThemePalette.new().with_values(
		club.id, accent, raw_secondary, accent, Color(accent, 0.18), false
	)

extends GutTest


# covers: AC-2
func test_ui_tokens_and_theme_fallback_invariants() -> void:
	assert_eq(UiTokens.SPACE_1, 4)
	assert_eq(UiTokens.SPACE_8, 32)
	assert_eq(UiTokens.NARROW_BREAKPOINT_PX, 900.0)

	var ui_theme_script: GDScript = load("res://src/ui/theme/ui_theme.gd")
	var theme: Theme = ui_theme_script.call("build_theme", "res://nonexistent_fonts")
	assert_not_null(theme)
	assert_not_null(theme.get_stylebox("panel", "Panel"))
	assert_not_null(theme.get_stylebox("normal", "Button"))
	assert_not_null(theme.get_stylebox("fill", "ProgressBar"))


# covers: AC-3
func test_contrast_guard_picks_readable_text() -> void:
	var dark_ratio: float = ContrastGuard.contrast_ratio(
		ContrastGuard.pick_text_color(Color("#d8b36b")), Color("#d8b36b")
	)
	assert_true(dark_ratio >= 4.5)

	var light_ratio: float = ContrastGuard.contrast_ratio(
		ContrastGuard.pick_text_color(Color("#07111d")), Color("#07111d")
	)
	assert_true(light_ratio >= 4.5)
	assert_true(ContrastGuard.needs_turf_outline(Color("#277a4b"), UiTokens.PITCH_TURF))


# covers: AC-3
func test_safe_club_accent_returns_aa_text_pair() -> void:
	var colors: Array[Color] = [
		Color("#ffffff"),
		Color("#07111d"),
		Color("#b84148"),
		Color("#e9eef2"),
	]
	for raw: Color in colors:
		var safe: Color = ContrastGuard.safe_club_accent(raw)
		var text: Color = ContrastGuard.pick_text_color(safe)
		assert_true(ContrastGuard.contrast_ratio(safe, text) >= 4.5)


# covers: AC-5
func test_player_token_role_mapping_and_stamina_clamp() -> void:
	assert_eq(PlayerTokenSpec.normalize_role_group("GK"), "GK")
	assert_eq(PlayerTokenSpec.normalize_role_group("CB"), "DEF")
	assert_eq(PlayerTokenSpec.normalize_role_group("AM"), "MID")
	assert_eq(PlayerTokenSpec.normalize_role_group("ST"), "FWD")
	assert_eq(PlayerTokenSpec.normalize_role_group("unknown"), "MID")

	var spec: PlayerTokenSpec = PlayerTokenSpec.new().with_values(
		9, "ST", Color("#b84148"), Color("#eee8dd"), Color("#ffffff"), 2.0, true, true
	)
	assert_eq(spec.role_group, "FWD")
	assert_almost_eq(spec.stamina_ratio, 1.0, 0.0001)

	spec.with_values(
		9, "ST", Color("#b84148"), Color("#eee8dd"), Color("#ffffff"), -1.0, true, true
	)
	assert_almost_eq(spec.stamina_ratio, 0.0, 0.0001)


# covers: AC-6
func test_input_map_registration_is_idempotent() -> void:
	UiInputConfig.register_default_actions()
	UiInputConfig.register_default_actions()

	var action_keys: Dictionary = {
		"match_toggle_pause": KEY_SPACE,
		"match_speed_1": KEY_1,
		"match_speed_2": KEY_2,
		"match_speed_3": KEY_3,
		"match_speed_4": KEY_4,
		"ui_back_menu": KEY_ESCAPE,
		"debug_toggle_overlay": KEY_D,
	}
	for action_name: String in action_keys:
		assert_true(InputMap.has_action(action_name))
		var exact_count: int = 0
		var key_code: Key = action_keys[action_name]
		for event: InputEvent in InputMap.action_get_events(action_name):
			if event is InputEventKey:
				var key_event: InputEventKey = event as InputEventKey
				if key_event.keycode == key_code:
					exact_count += 1
		assert_eq(exact_count, 1)


# covers: AC-4
func test_responsive_shell_reaches_desktop_and_narrow_modes() -> void:
	var shell: Control = add_child_autofree(load("res://src/ui/layout/responsive_shell.gd").new())
	shell.call("set_layout_width", 1280.0)
	assert_eq(shell.call("get_layout_mode"), 0)

	shell.call("set_layout_width", 760.0)
	assert_eq(shell.call("get_layout_mode"), 1)


# covers: AC-8
func test_club_theme_context_switches_and_reverts() -> void:
	var registry: DataRegistry = DataRegistry.new()
	var result: LoadResultData = registry.load_all("res://data")
	assert_eq(result.errors, [])
	var clubs: Array[ClubData] = registry.list_clubs()
	assert_true(clubs.size() >= 2)

	var context: UiThemeContext = UiThemeContext.new()
	context.set_managed_club(clubs[0])
	context.set_screen_scope(UiThemeContext.MANAGED_CLUB)
	var managed: ClubThemePalette = context.resolve_palette()
	assert_eq(managed.club_id, clubs[0].id)

	context.browse_club(clubs[1])
	context.set_screen_scope(UiThemeContext.BROWSED_CLUB)
	var browsed: ClubThemePalette = context.resolve_palette()
	assert_eq(browsed.club_id, clubs[1].id)

	context.set_screen_scope(UiThemeContext.NEUTRAL)
	var neutral: ClubThemePalette = context.resolve_palette()
	assert_true(neutral.is_neutral)
	assert_eq(neutral.accent, UiTokens.ACCENT_GOLD)
	assert_eq(context.browsed_club, null)


# covers: AC-7
func test_design_gallery_scene_instantiates() -> void:
	var gallery: Control = load("res://scenes/design_gallery.tscn").instantiate()
	add_child_autofree(gallery)
	assert_not_null(gallery)
	assert_true(gallery.get_node_or_null("DesignGallery") == null)


# covers: AC-3
func test_contrast_guard_handles_extreme_colors() -> void:
	var extremes: Array[Color] = [
		Color("#000000"),
		Color("#ffffff"),
		Color("#ff0000"),
		Color("#00ff00"),
		Color("#0000ff"),
	]
	for raw: Color in extremes:
		var safe: Color = ContrastGuard.safe_club_accent(raw)
		var text: Color = ContrastGuard.pick_text_color(safe)
		assert_true(ContrastGuard.contrast_ratio(safe, text) >= 4.5)


# covers: AC-5
func test_player_token_maps_all_supported_role_codes() -> void:
	var definitions: Dictionary = {
		"GK": "GK",
		"CB": "DEF",
		"FB": "DEF",
		"LB": "DEF",
		"RB": "DEF",
		"WB": "DEF",
		"DM": "MID",
		"CM": "MID",
		"AM": "MID",
		"W": "FWD",
		"LW": "FWD",
		"RW": "FWD",
		"ST": "FWD",
		"CF": "FWD",
	}
	for role_code: String in definitions:
		assert_eq(PlayerTokenSpec.normalize_role_group(role_code), definitions[role_code])


# covers: AC-6
func test_input_map_registers_exact_focus_bindings() -> void:
	UiInputConfig.register_default_actions()

	var next_event_count: int = 0
	for event: InputEvent in InputMap.action_get_events("ui_focus_next"):
		if event is InputEventKey:
			var key_event: InputEventKey = event as InputEventKey
			if key_event.keycode == KEY_TAB and not key_event.shift_pressed:
				next_event_count += 1
	assert_eq(next_event_count, 1)

	var previous_event_count: int = 0
	for event: InputEvent in InputMap.action_get_events("ui_focus_prev"):
		if event is InputEventKey:
			var key_event: InputEventKey = event as InputEventKey
			if key_event.keycode == KEY_TAB and key_event.shift_pressed:
				previous_event_count += 1
	assert_eq(previous_event_count, 1)


# covers: AC-8
func test_club_theme_context_rejects_unknown_scope_and_null_managed_club() -> void:
	var context: UiThemeContext = UiThemeContext.new()
	context.set_managed_club(null)
	context.set_screen_scope("NOT_A_REAL_SCOPE")
	var palette: ClubThemePalette = context.resolve_palette()

	assert_true(palette.is_neutral)
	assert_eq(palette.club_id, "")
	assert_eq(palette.accent, UiTokens.ACCENT_GOLD)
	assert_eq(context.browsed_club, null)


# covers: AC-2
func test_theme_palette_recolor_updates_button_and_font() -> void:
	var theme: Theme = UiTheme.build_theme("res://nonexistent_fonts")
	var palette: ClubThemePalette = ClubThemePalette.new().with_values(
		"test-club",
		Color("#b84148"),
		Color("#eee8dd"),
		Color("#b84148"),
		Color("#b84148", 0.18),
		false
	)

	UiTheme.apply_club_palette(theme, palette)
	var normal: StyleBoxFlat = theme.get_stylebox("normal", "Button") as StyleBoxFlat
	assert_not_null(normal)
	assert_eq(normal.bg_color, palette.accent)
	assert_eq(theme.get_color("font_color", "Button"), palette.text_on_accent)
	var hover: StyleBoxFlat = theme.get_stylebox("hover", "Button") as StyleBoxFlat
	var pressed: StyleBoxFlat = theme.get_stylebox("pressed", "Button") as StyleBoxFlat
	assert_not_null(hover)
	assert_not_null(pressed)
	assert_ne(hover.bg_color, UiTokens.ACCENT_GOLD)
	assert_ne(pressed.bg_color, UiTokens.ACCENT_GOLD)


# covers: AC-4
func test_shared_components_expose_responsive_state_and_limits() -> void:
	var shell: Control = add_child_autofree(ResponsiveShell.new())
	shell.call("set_layout_width", 900.0)
	assert_eq(shell.call("get_layout_mode"), 0)
	shell.call("set_layout_width", 899.9)
	assert_eq(shell.call("get_layout_mode"), 1)

	var button: ActionButton = add_child_autofree(ActionButton.new())
	assert_true(button.custom_minimum_size.y >= 36.0)
	assert_eq(button.focus_mode, Control.FOCUS_ALL)
	button.set_variant(ActionButton.Variant.DANGER)
	assert_eq(
		button.get_theme_color("font_color"), ContrastGuard.pick_text_color(UiTokens.STATE_DANGER)
	)

	var pill: BadgePill = add_child_autofree(BadgePill.new())
	pill.text = "DEF"
	pill.set_accent_color(Color("#07111d"))
	assert_eq(pill.get_theme_color("font_color"), UiTokens.TEXT_PRIMARY)

	var stat: StatBar = add_child_autofree(StatBar.new())
	stat.set_bar_ratio(2.0)
	assert_almost_eq(stat.value, 1.0, 0.0001)
	stat.set_bar_ratio(-1.0)
	assert_almost_eq(stat.value, 0.0, 0.0001)

	var panel: PanelCard = add_child_autofree(PanelCard.new())
	assert_not_null(panel.get_theme_stylebox("panel"))


# covers: AC-2, AC-4
func test_default_theme_contrast_and_action_button_palette_updates() -> void:
	var default_theme: Theme = UiTheme.build_theme("res://nonexistent_fonts")
	assert_eq(default_theme.get_color("font_color", "Button"), ContrastGuard.DARK_TEXT)
	assert_true(ContrastGuard.contrast_ratio(ContrastGuard.DARK_TEXT, UiTokens.ACCENT_GOLD) >= 4.5)

	var button: ActionButton = add_child_autofree(ActionButton.new())
	var palette: ClubThemePalette = ClubThemePalette.new().with_values(
		"test-club",
		Color("#b84148"),
		Color("#eee8dd"),
		Color("#b84148"),
		Color("#b84148", 0.18),
		false
	)
	button.apply_palette(palette)
	var normal: StyleBoxFlat = button.get_theme_stylebox("normal") as StyleBoxFlat
	assert_not_null(normal)
	assert_eq(normal.bg_color, palette.accent)

	var shell: ResponsiveShell = add_child_autofree(ResponsiveShell.new())
	var nav_items: Array[Dictionary] = [{"id": "theme", "label": "Theme"}]
	shell.set_nav_items(nav_items)
	shell.set_active_route("theme")
	shell.set_theme_palette(palette)
	var nav_list: Node = shell.get("_navigation_list")
	assert_not_null(nav_list)
	var nav_btn: ActionButton = nav_list.get_child(nav_list.get_child_count() - 1) as ActionButton
	var nav_normal: StyleBoxFlat = nav_btn.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(nav_normal.bg_color, palette.accent)


# covers: AC-3
func test_default_club_palette_has_readable_accent_text() -> void:
	var palette: ClubThemePalette = ClubThemePalette.new()
	assert_true(ContrastGuard.contrast_ratio(palette.accent, palette.text_on_accent) >= 4.5)


# covers: AC-4
func test_responsive_shell_preserves_focus_when_route_changes() -> void:
	var shell: ResponsiveShell = add_child_autofree(ResponsiveShell.new())
	(
		shell
		. set_nav_items(
			[
				{"id": "overview", "label": "Overview"},
				{"id": "theme", "label": "Theme"},
			]
		)
	)
	shell.set_active_route("overview")

	var target: ActionButton = null
	for node: Node in shell.find_children("*", "ActionButton", true, false):
		var button: ActionButton = node as ActionButton
		if button.text == "Theme":
			target = button
			break
	assert_not_null(target)
	target.grab_focus()
	assert_eq(get_viewport().gui_get_focus_owner(), target)

	shell.set_active_route("theme")
	assert_eq(get_viewport().gui_get_focus_owner(), target)
	assert_eq(target.get_meta("route_id"), "theme")
	assert_eq(target.variant, ActionButton.Variant.PRIMARY)


# covers: AC-8
func test_action_button_apply_palette_updates_primary_colors() -> void:
	var palette: ClubThemePalette = ClubThemePalette.new().with_values(
		"club_x",
		Color("#b84148"),
		Color("#eee8dd"),
		Color("#b84148"),
		Color("#b84148", 0.18),
		false
	)
	var button: ActionButton = add_child_autofree(ActionButton.new())
	button.apply_palette(palette)

	assert_eq(button.accent_color, palette.accent)
	assert_eq(button.get_theme_color("font_color"), palette.text_on_accent)
	var normal: StyleBoxFlat = button.get_theme_stylebox("normal") as StyleBoxFlat
	assert_not_null(normal)
	assert_eq(normal.bg_color, palette.accent)

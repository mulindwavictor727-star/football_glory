class_name MatchScreen
extends Control

## Full viewport live match screen: procedural PitchView, scoreboard, speed
## controls, club swap, seed control, and half/full time overlays.
## When launched through the coordinator it receives a MatchSessionData and
## MatchConfigData so the manager's squad and tactics choices are preserved.

signal return_to_tactics_requested(session: MatchSessionData)

const SPEED_STEPS: Array[float] = [0.0, 1.0, 2.0, 3.0, 4.0]
const GOAL_BANNER_SECONDS: float = 3.0

var save_root_dir: String = "user://"

var _registry: DataRegistry = null
var _config: MatchConfigData = null
var _session: MatchSessionData = null
var _pending_config: MatchConfigData = null
var _current_speed_index: int = 1
var _pre_drawer_speed_index: int = 1
var _drawer_open: bool = false
var _goal_banner_timer: float = 0.0
var _set_piece_counts: Dictionary = {}
var _used_home_bench_ids: Dictionary = {}
var _saved_report_ids: Dictionary = {}
var _fulltime_ratings_rendered: bool = false

var _match_runner: MatchRunner = null
var _pitch_view: PitchView = null
var _scoreboard: PanelCard = null
var _home_badge: ColorRect = null
var _away_badge: ColorRect = null
var _home_name_label: Label = null
var _away_name_label: Label = null
var _home_score_label: Label = null
var _away_score_label: Label = null
var _clock_label: Label = null
var _phase_label: Label = null
var _stats_chip_button: ActionButton = null
var _goal_banner: Label = null
var _speed_buttons: Array[ActionButton] = []
var _pause_button: ActionButton = null
var _tactics_drawer_button: ActionButton = null
var _swap_button: ActionButton = null
var _back_button: ActionButton = null
var _back_fulltime_button: ActionButton = null
var _seed_input: LineEdit = null
var _randomize_button: ActionButton = null
var _restart_button: ActionButton = null
var _halftime_overlay: Control = null
var _halftime_continue: ActionButton = null
var _halftime_tactics_button: ActionButton = null
var _fulltime_overlay: Control = null
var _fulltime_title: Label = null
var _fulltime_score: Label = null
var _fulltime_stats: Label = null
var _fulltime_ratings_box: VBoxContainer = null
var _save_report_button: ActionButton = null
var _save_report_status: Label = null
var _replay_button: ActionButton = null
var _new_match_button: ActionButton = null
var _drawer: MatchDrawer = null


func _ready() -> void:
	theme = UiTheme.build_theme()
	UiInputConfig.register_default_actions()
	_registry = DataRegistry.new()
	var load_result: LoadResultData = _registry.load_all("res://data")
	if not load_result.errors.is_empty():
		push_error("MatchScreen failed to load data: %s" % str(load_result.errors))
	_build_ui()
	if _pending_config != null:
		var pending: MatchConfigData = _pending_config
		_pending_config = null
		_launch_config(pending)
	else:
		_start_match(_seed_from_input())


func configure_session(session: MatchSessionData, config: MatchConfigData) -> void:
	_session = session
	if config == null:
		return
	if is_inside_tree() and _match_runner != null:
		_launch_config(config)
	else:
		_pending_config = config


func _process(delta: float) -> void:
	if _match_runner != null:
		_match_runner.advance_frame(delta)
	if _goal_banner_timer > 0.0:
		_goal_banner_timer -= delta
		if _goal_banner_timer <= 0.0:
			_goal_banner.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if _drawer_open:
		return
	if event.is_action_pressed("match_toggle_pause"):
		_on_pause_pressed()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("match_speed_1"):
		_set_speed_index(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("match_speed_2"):
		_set_speed_index(2)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("match_speed_3"):
		_set_speed_index(3)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("match_speed_4"):
		_set_speed_index(4)
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	var background: ColorRect = ColorRect.new()
	background.name = "Background"
	background.color = UiTokens.BG_CANVAS
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	_pitch_view = PitchView.new()
	_pitch_view.name = "PitchView"
	add_child(_pitch_view)

	_match_runner = MatchRunner.new()
	_match_runner.name = "MatchRunner"
	add_child(_match_runner)
	_match_runner.state_updated.connect(_on_state_updated)
	_match_runner.event_emitted.connect(_on_event_emitted)

	_build_scoreboard()
	_build_match_bar()
	_build_overlays()
	_build_drawer()


func _build_scoreboard() -> void:
	var bar: CenterContainer = CenterContainer.new()
	bar.name = "ScoreboardBar"
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_bottom = UiTokens.SPACE_7 + UiTokens.SPACE_6
	add_child(bar)

	_scoreboard = PanelCard.new()
	_scoreboard.name = "Scoreboard"
	_scoreboard.elevated = true
	_scoreboard.custom_minimum_size = Vector2(420.0, 0.0)
	bar.add_child(_scoreboard)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.SPACE_4)
	_scoreboard.add_child(row)

	_home_badge = ColorRect.new()
	_home_badge.name = "HomeClubBadge"
	_home_badge.custom_minimum_size = Vector2(14.0, 14.0)
	row.add_child(_home_badge)
	_home_name_label = _make_label(UiTokens.FONT_SM)
	_home_name_label.custom_minimum_size = Vector2(90.0, 0.0)
	_home_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_home_name_label)
	_home_score_label = _make_score_label()
	row.add_child(_home_score_label)

	var center_box: VBoxContainer = VBoxContainer.new()
	center_box.custom_minimum_size = Vector2(90.0, 0.0)
	center_box.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(center_box)
	_clock_label = _make_label(UiTokens.FONT_LG)
	_clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clock_label.add_theme_color_override("font_color", UiTokens.ACCENT_GOLD)
	center_box.add_child(_clock_label)
	_phase_label = _make_label(UiTokens.FONT_XS)
	_phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phase_label.add_theme_color_override("font_color", UiTokens.TEXT_MUTED)
	center_box.add_child(_phase_label)

	_away_score_label = _make_score_label()
	row.add_child(_away_score_label)
	_away_name_label = _make_label(UiTokens.FONT_SM)
	_away_name_label.custom_minimum_size = Vector2(90.0, 0.0)
	row.add_child(_away_name_label)
	_away_badge = ColorRect.new()
	_away_badge.name = "AwayClubBadge"
	_away_badge.custom_minimum_size = Vector2(14.0, 14.0)
	row.add_child(_away_badge)

	_stats_chip_button = _make_button("Stats")
	_stats_chip_button.name = "StatsChipButton"
	_stats_chip_button.variant = ActionButton.Variant.GHOST
	_stats_chip_button.pressed.connect(_open_drawer.bind("stats"))
	row.add_child(_stats_chip_button)

	var banner_bar: CenterContainer = CenterContainer.new()
	banner_bar.name = "GoalBannerBar"
	banner_bar.set_anchors_preset(Control.PRESET_CENTER)
	banner_bar.offset_top = -UiTokens.SPACE_8
	banner_bar.offset_bottom = UiTokens.SPACE_8
	add_child(banner_bar)
	_goal_banner = _make_label(UiTokens.FONT_2XL)
	_goal_banner.name = "GoalBanner"
	_goal_banner.custom_minimum_size = Vector2(320.0, 0.0)
	_goal_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_goal_banner.add_theme_color_override("font_color", UiTokens.ACCENT_GOLD)
	_goal_banner.visible = false
	banner_bar.add_child(_goal_banner)


func _build_match_bar() -> void:
	var bar_wrap: CenterContainer = CenterContainer.new()
	bar_wrap.name = "MatchBarWrap"
	bar_wrap.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar_wrap.offset_top = -UiTokens.SPACE_7 - UiTokens.SPACE_6
	add_child(bar_wrap)

	var bar: PanelCard = PanelCard.new()
	bar.name = "MatchBar"
	bar.custom_minimum_size = Vector2(680.0, 0.0)
	bar_wrap.add_child(bar)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.SPACE_2)
	bar.add_child(row)

	_pause_button = _make_button("Pause")
	_pause_button.pressed.connect(_on_pause_pressed)
	row.add_child(_pause_button)
	for index: int in range(1, SPEED_STEPS.size()):
		var step_index: int = index
		var button: ActionButton = _make_button("%dx" % int(SPEED_STEPS[index]))
		button.pressed.connect(_set_speed_index.bind(step_index))
		_speed_buttons.append(button)
		row.add_child(button)

	row.add_child(VSeparator.new())

	_tactics_drawer_button = _make_button("Tactics")
	_tactics_drawer_button.name = "TacticsDrawerButton"
	_tactics_drawer_button.pressed.connect(_open_drawer.bind("tactics"))
	row.add_child(_tactics_drawer_button)

	_back_button = _make_button("Squad")
	_back_button.name = "BackToTacticsButton"
	_back_button.visible = false
	_back_button.pressed.connect(_on_back_to_tactics_pressed)
	row.add_child(_back_button)

	_swap_button = _make_button("Swap Club")
	_swap_button.pressed.connect(_on_swap_club_pressed)
	row.add_child(_swap_button)

	_seed_input = LineEdit.new()
	_seed_input.name = "SeedInput"
	_seed_input.custom_minimum_size = Vector2(90.0, 36.0)
	_seed_input.text = str(randi())
	_seed_input.text_submitted.connect(_on_seed_submitted)
	row.add_child(_seed_input)

	_randomize_button = _make_button("Random")
	_randomize_button.pressed.connect(_on_randomize_pressed)
	row.add_child(_randomize_button)

	_restart_button = _make_button("Restart")
	_restart_button.variant = ActionButton.Variant.SECONDARY
	_restart_button.pressed.connect(_on_restart_pressed)
	row.add_child(_restart_button)


func _build_overlays() -> void:
	_halftime_overlay = _make_overlay("HALF TIME", "Second Half")
	_halftime_continue = (
		_halftime_overlay.get_node("Center/Panel/Margin/VBox/ContinueButton") as ActionButton
	)
	_halftime_continue.pressed.connect(_on_halftime_continue_pressed)
	_halftime_tactics_button = _make_button("Tactics / Subs")
	_halftime_tactics_button.name = "HalftimeTacticsButton"
	_halftime_tactics_button.variant = ActionButton.Variant.SECONDARY
	_halftime_tactics_button.pressed.connect(_open_drawer.bind("tactics"))
	var halftime_vbox: VBoxContainer = (
		_halftime_overlay.get_node("Center/Panel/Margin/VBox") as VBoxContainer
	)
	halftime_vbox.add_child(_halftime_tactics_button)

	_fulltime_overlay = _make_overlay("FULL TIME", "Full Time")
	var fulltime_panel: PanelCard = _fulltime_overlay.get_node("Center/Panel") as PanelCard
	fulltime_panel.custom_minimum_size = Vector2(680.0, 0.0)
	_fulltime_title = _fulltime_overlay.get_node("Center/Panel/Margin/VBox/TitleLabel") as Label
	_fulltime_score = _fulltime_overlay.get_node("Center/Panel/Margin/VBox/ScoreLabel") as Label
	_fulltime_stats = _fulltime_overlay.get_node("Center/Panel/Margin/VBox/StatsLabel") as Label
	_replay_button = (
		_fulltime_overlay.get_node("Center/Panel/Margin/VBox/ReplayButton") as ActionButton
	)
	_replay_button.pressed.connect(_on_restart_pressed)
	_new_match_button = (
		_fulltime_overlay.get_node("Center/Panel/Margin/VBox/NewMatchButton") as ActionButton
	)
	_new_match_button.pressed.connect(_on_randomize_pressed)

	var fulltime_vbox: VBoxContainer = (
		_fulltime_overlay.get_node("Center/Panel/Margin/VBox") as VBoxContainer
	)
	var ratings_scroll: ScrollContainer = ScrollContainer.new()
	ratings_scroll.name = "FulltimeRatingsScroll"
	ratings_scroll.custom_minimum_size = Vector2(620.0, 220.0)
	ratings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	fulltime_vbox.add_child(ratings_scroll)
	_fulltime_ratings_box = VBoxContainer.new()
	_fulltime_ratings_box.name = "FulltimeRatingsBox"
	_fulltime_ratings_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fulltime_ratings_box.add_theme_constant_override("separation", UiTokens.SPACE_1)
	ratings_scroll.add_child(_fulltime_ratings_box)

	_save_report_button = _make_button("Save Report")
	_save_report_button.name = "SaveReportButton"
	_save_report_button.pressed.connect(_on_save_report_pressed)
	fulltime_vbox.add_child(_save_report_button)

	_save_report_status = _make_label(UiTokens.FONT_XS)
	_save_report_status.name = "SaveReportStatusLabel"
	_save_report_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_save_report_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fulltime_vbox.add_child(_save_report_status)

	_back_fulltime_button = _make_button("Back to Tactics")
	_back_fulltime_button.name = "BackToTacticsFulltimeButton"
	_back_fulltime_button.visible = false
	_back_fulltime_button.pressed.connect(_on_back_to_tactics_pressed)
	fulltime_vbox.add_child(_back_fulltime_button)

	# Halftime overlay shows only its Continue button.
	for node_name: String in ["ScoreLabel", "StatsLabel", "ReplayButton", "NewMatchButton"]:
		_overlay_node(_halftime_overlay, node_name).visible = false
	# Fulltime overlay hides the halftime Continue button and shows its actions.
	_overlay_node(_fulltime_overlay, "ContinueButton").visible = false
	_overlay_node(_fulltime_overlay, "ScoreLabel").visible = true
	_overlay_node(_fulltime_overlay, "StatsLabel").visible = true
	_overlay_node(_fulltime_overlay, "ReplayButton").visible = true
	_overlay_node(_fulltime_overlay, "NewMatchButton").visible = true


func _overlay_node(overlay: Control, node_name: String) -> CanvasItem:
	return overlay.get_node("Center/Panel/Margin/VBox/" + node_name) as CanvasItem


func _make_overlay(heading_text: String, subtitle_text: String) -> Control:
	var overlay: Control = Control.new()
	overlay.name = "%sOverlay" % heading_text.replace(" ", "")
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(UiTokens.BG_CANVAS, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.name = "Center"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)

	var panel: PanelCard = PanelCard.new()
	panel.name = "Panel"
	panel.elevated = true
	panel.custom_minimum_size = Vector2(380.0, 0.0)
	center.add_child(panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.name = "Margin"
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, UiTokens.SPACE_6)
	panel.add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.name = "VBox"
	vbox.add_theme_constant_override("separation", UiTokens.SPACE_4)
	margin.add_child(vbox)

	var title: Label = _make_label(UiTokens.FONT_XL)
	title.name = "TitleLabel"
	title.text = heading_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", UiTokens.ACCENT_GOLD)
	vbox.add_child(title)
	var subtitle: Label = _make_label(UiTokens.FONT_SM)
	subtitle.name = "SubtitleLabel"
	subtitle.text = subtitle_text
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_color_override("font_color", UiTokens.TEXT_MUTED)
	vbox.add_child(subtitle)

	var score_label: Label = _make_label(UiTokens.FONT_XL)
	score_label.name = "ScoreLabel"
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_label.add_theme_color_override("font_color", UiTokens.ACCENT_GOLD)
	score_label.visible = false
	vbox.add_child(score_label)
	var stats_label: Label = _make_label(UiTokens.FONT_SM)
	stats_label.name = "StatsLabel"
	stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats_label.add_theme_color_override("font_color", UiTokens.TEXT_MUTED)
	stats_label.visible = false
	vbox.add_child(stats_label)

	var continue_button: ActionButton = _make_button("Continue")
	continue_button.name = "ContinueButton"
	vbox.add_child(continue_button)
	var replay_button: ActionButton = _make_button("Replay Same Seed")
	replay_button.name = "ReplayButton"
	replay_button.visible = false
	vbox.add_child(replay_button)
	var new_match_button: ActionButton = _make_button("New Match")
	new_match_button.name = "NewMatchButton"
	new_match_button.visible = false
	new_match_button.variant = ActionButton.Variant.SECONDARY
	vbox.add_child(new_match_button)

	overlay.visible = false
	add_child(overlay)
	return overlay


func _make_label(font_size: int) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", UiTokens.TEXT_PRIMARY)
	return label


func _make_score_label() -> Label:
	var label: Label = _make_label(UiTokens.FONT_XL)
	label.custom_minimum_size = Vector2(34.0, 0.0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", UiTokens.ACCENT_GOLD)
	return label


func _make_button(text: String) -> ActionButton:
	var button: ActionButton = ActionButton.new()
	button.text = text
	return button


func _kit_badge_color(kit: KitPaletteData) -> Color:
	if kit == null:
		return UiTokens.TEXT_MUTED
	return (
		Color.html(kit.primary_hex)
		if RegEx.create_from_string("^#[0-9A-Fa-f]{6}$").search(kit.primary_hex) != null
		else UiTokens.TEXT_MUTED
	)


func _seed_from_input() -> int:
	var text: String = _seed_input.text.strip_edges() if _seed_input != null else ""
	if text.is_empty():
		return randi()
	var parsed: int = text.to_int()
	return parsed if parsed != 0 or text == "0" else randi()


func _pick_tactic_for_club(club_id: String) -> TacticalSetupData:
	for tactic_id: Variant in _registry.tactics:
		var tactic: TacticalSetupData = _registry.tactics[tactic_id]
		if tactic.club_id == club_id:
			return tactic
	return null


func _build_config(home_club: ClubData, away_club: ClubData, seed: int) -> MatchConfigData:
	var home_tactic: TacticalSetupData = _pick_tactic_for_club(home_club.id)
	var away_tactic: TacticalSetupData = _pick_tactic_for_club(away_club.id)
	if home_tactic == null or away_tactic == null:
		push_error(
			"MatchScreen could not find tactics for clubs %s and %s" % [home_club.id, away_club.id]
		)
		return null
	var result: MatchConfigResultData = MatchConfigBuilder.new().build(
		home_club,
		home_tactic,
		away_club,
		away_tactic,
		_registry.get_tuning(),
		seed,
		_registry.get_formation(home_tactic.formation_id),
		_registry.get_formation(away_tactic.formation_id)
	)
	if not result.errors.is_empty():
		push_error("MatchScreen config build failed: %s" % str(result.errors))
		return null
	return result.config


func _start_match(seed: int) -> void:
	if _session != null:
		_start_session_match(seed)
		return
	var clubs: Array[ClubData] = _registry.list_clubs()
	if clubs.size() < 2 or _registry.get_tuning() == null:
		push_error("MatchScreen requires at least two clubs and tuning data")
		return
	var home_index: int = _club_index(clubs)
	var away_index: int = (home_index + 1) % clubs.size()
	_config = _build_config(clubs[home_index], clubs[away_index], seed)
	if _config == null:
		return
	_seed_input.text = str(seed)
	_match_runner.start_match(_config)
	_set_session_controls_visible()
	_set_speed_index(1)


func _start_session_match(seed: int) -> void:
	if _session == null or _session.home_setup == null or _session.away_setup == null:
		push_error("MatchScreen session is missing setups")
		return
	var home_club: ClubData = _registry.get_club(_session.home_club_id)
	var away_club: ClubData = _registry.get_club(_session.away_club_id)
	if home_club == null or away_club == null:
		push_error("MatchScreen session references unknown clubs")
		return
	var home_formation: FormationData = _registry.get_formation(_session.home_setup.formation_id)
	var away_formation: FormationData = _registry.get_formation(_session.away_setup.formation_id)
	var result: MatchConfigResultData = MatchConfigBuilder.new().build(
		home_club,
		_session.home_setup,
		away_club,
		_session.away_setup,
		_registry.get_tuning(),
		seed,
		home_formation,
		away_formation
	)
	if not result.errors.is_empty():
		push_error("MatchScreen session config build failed: %s" % str(result.errors))
		return
	_session.master_seed = seed
	_session.seed_text = str(seed)
	_launch_config(result.config)


func _launch_config(config: MatchConfigData) -> void:
	_config = config
	_set_piece_counts.clear()
	_used_home_bench_ids.clear()
	_fulltime_ratings_rendered = false
	_reset_save_report_state()
	if _drawer != null and _drawer_open:
		_close_drawer()
	_seed_input.text = str(config.master_seed)
	if _session != null:
		_session.master_seed = config.master_seed
		_session.seed_text = str(config.master_seed)
	_match_runner.start_match(_config)
	_set_session_controls_visible()
	_set_speed_index(1)


func _set_session_controls_visible() -> void:
	var has_session: bool = _session != null
	if _back_button != null:
		_back_button.visible = has_session
	if _back_fulltime_button != null:
		_back_fulltime_button.visible = has_session
	if _swap_button != null:
		_swap_button.visible = not has_session


func _club_index(clubs: Array[ClubData]) -> int:
	if _config == null:
		return 0
	for index: int in range(clubs.size()):
		if clubs[index].id == _config.home_club_id:
			return index
	return 0


func _set_speed_index(index: int) -> void:
	_current_speed_index = clampi(index, 0, SPEED_STEPS.size() - 1)
	_match_runner.set_speed_multiplier(SPEED_STEPS[_current_speed_index])
	_pause_button.text = "Pause" if _current_speed_index > 0 else "Play"
	for button_index: int in range(_speed_buttons.size()):
		_speed_buttons[button_index].variant = (
			ActionButton.Variant.PRIMARY
			if button_index + 1 == _current_speed_index
			else ActionButton.Variant.SECONDARY
		)
	_pause_button.variant = (
		ActionButton.Variant.SECONDARY if _current_speed_index > 0 else ActionButton.Variant.PRIMARY
	)


func _on_pause_pressed() -> void:
	_set_speed_index(0 if _current_speed_index > 0 else 1)


func _on_swap_club_pressed() -> void:
	if _session != null:
		return
	var clubs: Array[ClubData] = _registry.list_clubs()
	if clubs.size() < 2 or _config == null:
		return
	var home_index: int = _club_index(clubs)
	var new_home: ClubData = clubs[(home_index + 1) % clubs.size()]
	var new_away: ClubData = clubs[home_index]
	_config = _build_config(new_home, new_away, _config.master_seed)
	if _config != null:
		_match_runner.start_match(_config)
		_set_speed_index(_current_speed_index)


func _on_restart_pressed() -> void:
	_start_match(_seed_from_input())


func _on_randomize_pressed() -> void:
	_seed_input.text = str(randi())
	_start_match(_seed_from_input())


func _on_seed_submitted(_new_text: String) -> void:
	_start_match(_seed_from_input())


func _on_back_to_tactics_pressed() -> void:
	return_to_tactics_requested.emit(_session)


func _on_halftime_continue_pressed() -> void:
	_match_runner.resume_from_halftime()


func _on_state_updated(state: MatchStateData) -> void:
	if state == null or _config == null:
		return
	_pitch_view.apply_state(state, _config)
	_home_badge.color = _kit_badge_color(_config.home_kit_resolved)
	_away_badge.color = _kit_badge_color(_config.away_kit_resolved)
	_home_name_label.text = _config.home_club.short_name
	_away_name_label.text = _config.away_club.short_name
	_home_score_label.text = str(state.home_score)
	_away_score_label.text = str(state.away_score)
	_clock_label.text = _format_clock(state.clock_seconds)
	_phase_label.text = _phase_text(state.phase)
	_update_overlays(state)
	if _drawer != null and _drawer_open:
		_refresh_drawer_subs()
		_drawer.refresh_stats(state, _config, _set_piece_counts)


func _on_event_emitted(event: MatchEventData) -> void:
	if event == null:
		return
	if event.event_type in ["corner", "throw_in", "goal_kick"] and _config != null:
		var side: String = "home" if event.team_id == _config.home_club_id else "away"
		var key: String = "%s_%s" % [side, event.event_type]
		_set_piece_counts[key] = int(_set_piece_counts.get(key, 0)) + 1
	elif event.event_type == "substitution" and _config != null:
		if event.team_id == _config.home_club_id and not event.primary_player_id.is_empty():
			_used_home_bench_ids[event.primary_player_id] = true
	if event.event_type != "goal":
		return
	var scorer_name: String = _player_display_name(event.primary_player_id)
	_goal_banner.text = "GOAL! %s" % scorer_name
	_goal_banner.visible = true
	_goal_banner_timer = GOAL_BANNER_SECONDS


func _player_display_name(player_id: String) -> String:
	if _config == null:
		return player_id
	for player: PlayerData in _config.home_club.players:
		if player.id == player_id:
			return player.name
	for player: PlayerData in _config.away_club.players:
		if player.id == player_id:
			return player.name
	return player_id


func _update_overlays(state: MatchStateData) -> void:
	_halftime_overlay.visible = state.phase == "half_time"
	_fulltime_overlay.visible = state.phase == "full_time"
	if state.phase == "full_time":
		_fulltime_score.text = "%d - %d" % [state.home_score, state.away_score]
		_fulltime_stats.text = _format_fulltime_stats(state)
		if not _fulltime_ratings_rendered:
			_refresh_fulltime_ratings(state)
			_fulltime_ratings_rendered = true
	else:
		_fulltime_ratings_rendered = false


func _format_clock(clock_seconds: float) -> String:
	var total_seconds: int = int(clock_seconds)
	return "%02d:%02d" % [total_seconds / 60, total_seconds % 60]


func _phase_text(phase: String) -> String:
	const PHASE_LABELS: Dictionary = {
		"pre_kickoff": "PRE MATCH",
		"kickoff_ready": "KICK OFF",
		"first_half": "1ST HALF",
		"second_half": "2ND HALF",
		"goal_scored": "GOAL",
		"half_time": "HALF TIME",
		"full_time": "FULL TIME",
		"throw_in": "THROW IN",
		"corner": "CORNER",
		"goal_kick": "GOAL KICK",
	}
	return str(PHASE_LABELS.get(phase, phase.to_upper()))


func _format_fulltime_stats(state: MatchStateData) -> String:
	var home_stats: TeamMatchStatsData = state.home_stats
	var away_stats: TeamMatchStatsData = state.away_stats
	if home_stats == null or away_stats == null:
		return ""
	return (
		(
			"Possession  %d%% - %d%%\n"
			+ "Shots       %d (%d on target) - %d (%d on target)\n"
			+ "Passes      %d (%d comp) - %d (%d comp)\n"
			+ "Tackles     %d - %d  |  Saves  %d - %d\n"
			+ "Subs Used   %d - %d  |  Corners  %d - %d\n"
			+ "Throw-ins   %d - %d  |  Goal Kicks  %d - %d"
		)
		% [
			int(home_stats.possession_percent),
			int(away_stats.possession_percent),
			home_stats.shots,
			home_stats.shots_on_target,
			away_stats.shots,
			away_stats.shots_on_target,
			home_stats.passes,
			home_stats.passes_completed,
			away_stats.passes,
			away_stats.passes_completed,
			home_stats.tackles,
			away_stats.tackles,
			home_stats.saves,
			away_stats.saves,
			state.subs_used_home,
			state.subs_used_away,
			int(_set_piece_counts.get("home_corner", 0)),
			int(_set_piece_counts.get("away_corner", 0)),
			int(_set_piece_counts.get("home_throw_in", 0)),
			int(_set_piece_counts.get("away_throw_in", 0)),
			int(_set_piece_counts.get("home_goal_kick", 0)),
			int(_set_piece_counts.get("away_goal_kick", 0)),
		]
	)


func _build_drawer() -> void:
	_drawer = MatchDrawer.new()
	_drawer.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_drawer.offset_left = -460.0
	_drawer.closed_requested.connect(_close_drawer)
	_drawer.tactics_apply_requested.connect(_on_drawer_tactics_apply)
	_drawer.sub_queue_requested.connect(_on_drawer_sub_queue)
	_drawer.sub_cancel_requested.connect(_on_drawer_sub_cancel)
	add_child(_drawer)


func _open_drawer(tab_name: String) -> void:
	if _match_runner == null or _config == null:
		return
	if not _drawer_open:
		_pre_drawer_speed_index = _current_speed_index
		_set_speed_index(0)
		_drawer_open = true
		_set_speed_controls_locked(true)
		var formations: Array[FormationData] = []
		for formation_id: Variant in _registry.formations:
			formations.append(_registry.formations[formation_id])
		_drawer.bind_tactics_draft(
			_config.home_club, _match_runner.get_active_setup("home"), formations
		)
	_refresh_drawer_subs()
	_drawer.refresh_stats(_match_runner.get_match_state(), _config, _set_piece_counts)
	_drawer.open_tab(tab_name)


func _close_drawer() -> void:
	if _drawer != null:
		_drawer.close_drawer()
	_drawer_open = false
	_set_speed_controls_locked(false)
	_set_speed_index(_pre_drawer_speed_index)


func _set_speed_controls_locked(locked: bool) -> void:
	if _pause_button != null:
		_pause_button.disabled = locked
	for button: ActionButton in _speed_buttons:
		button.disabled = locked


func _on_drawer_tactics_apply(setup: TacticalSetupData, formation: FormationData) -> void:
	if _match_runner == null:
		return
	var cmd: TacticalChangeCommand = TacticalChangeCommand.new()
	cmd.team_id = "home"
	cmd.new_setup = setup
	var errors: Array[String] = _match_runner.apply_tactical_change(cmd, formation)
	if errors.is_empty():
		_close_drawer()
	else:
		_drawer.show_tactics_errors(errors)


func _on_drawer_sub_queue(out_player_id: String, in_player_id: String) -> void:
	if _match_runner == null:
		return
	var cmd: SubstitutionCommand = SubstitutionCommand.new()
	cmd.team_id = "home"
	cmd.out_player_id = out_player_id
	cmd.in_player_id = in_player_id
	var errors: Array[String] = _match_runner.queue_substitution(cmd)
	if not errors.is_empty():
		_drawer.show_subs_errors(errors)


func _on_drawer_sub_cancel(out_player_id: String) -> void:
	if _match_runner == null:
		return
	_match_runner.cancel_pending_substitution("home", out_player_id)


func _refresh_drawer_subs() -> void:
	if _drawer == null or _match_runner == null:
		return
	_drawer.refresh_subs(
		_match_runner.get_match_state(),
		_config,
		_match_runner.get_active_setup("home"),
		_used_home_bench_ids
	)


func _refresh_fulltime_ratings(state: MatchStateData) -> void:
	if _fulltime_ratings_box == null or state == null or _config == null:
		return
	for child: Node in _fulltime_ratings_box.get_children():
		_fulltime_ratings_box.remove_child(child)
		child.queue_free()
	var header: Label = _make_label(UiTokens.FONT_XS)
	header.text = "Player | Min | G | A | Pass | Sh | Tkl | Sv | Rtg"
	header.add_theme_color_override("font_color", UiTokens.ACCENT_GOLD)
	_fulltime_ratings_box.add_child(header)
	for club_id: String in [_config.home_club_id, _config.away_club_id]:
		var team_label: Label = _make_label(UiTokens.FONT_XS)
		team_label.text = (
			_config.home_club.name if club_id == _config.home_club_id else _config.away_club.name
		)
		team_label.add_theme_color_override("font_color", UiTokens.TEXT_PRIMARY)
		_fulltime_ratings_box.add_child(team_label)
		for summary: PlayerMatchSummaryData in state.player_summaries:
			if summary.team_id != club_id or summary.minutes_played <= 0.0:
				continue
			var row_label: Label = _make_label(UiTokens.FONT_XS)
			row_label.text = (
				"%s | %d | %d | %d | %d/%d | %d | %d | %d | %.1f"
				% [
					_player_display_name(summary.player_id),
					int(roundf(summary.minutes_played)),
					summary.goals,
					summary.assists,
					summary.passes_completed,
					summary.passes_attempted,
					summary.shots,
					summary.tackles,
					summary.saves,
					summary.rating,
				]
			)
			row_label.add_theme_color_override("font_color", UiTokens.TEXT_MUTED)
			_fulltime_ratings_box.add_child(row_label)


func _reset_save_report_state() -> void:
	if _save_report_button != null:
		var match_id: String = _config.match_id if _config != null else ""
		var already_saved: bool = not match_id.is_empty() and _saved_report_ids.has(match_id)
		_save_report_button.disabled = already_saved
		_save_report_button.text = "Saved" if already_saved else "Save Report"
	if _save_report_status != null:
		_save_report_status.text = ""


func _on_save_report_pressed() -> void:
	if _match_runner == null:
		return
	var report: MatchReportData = _match_runner.build_match_report()
	if report == null or report.match_id.is_empty() or _saved_report_ids.has(report.match_id):
		return
	report.played_at_utc = Time.get_datetime_string_from_system(true, true)
	var repo: SaveRepository = SaveRepository.new()
	repo.init(save_root_dir)
	var result: SaveResultData = repo.save_match_report(report)
	if result.ok:
		_saved_report_ids[report.match_id] = true
		_save_report_button.disabled = true
		_save_report_button.text = "Saved"
		_save_report_status.add_theme_color_override("font_color", UiTokens.TEXT_MUTED)
		_save_report_status.text = "Saved report: %s" % result.saved_path
	else:
		_save_report_status.add_theme_color_override("font_color", UiTokens.STATE_DANGER)
		_save_report_status.text = "; ".join(result.errors)

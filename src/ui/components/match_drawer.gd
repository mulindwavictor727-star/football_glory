class_name MatchDrawer
extends PanelContainer

## Slide over [Tactics | Subs | Stats] drawer for MatchScreen.
## Holds a cloned working tactical draft while open, emits Apply/Cancel,
## queues/cancels substitutions, and displays live match stats.

signal closed_requested
signal tactics_apply_requested(setup: TacticalSetupData, formation: FormationData)
signal sub_queue_requested(out_player_id: String, in_player_id: String)
signal sub_cancel_requested(out_player_id: String)

const TAB_NAMES: Array[String] = ["tactics", "subs", "stats"]
const TAB_KEYS: Dictionary = {
	"tactics": "ui.common.tactics",
	"subs": "ui.common.subs",
	"stats": "ui.common.stats",
}

var _active_tab: String = "tactics"
var _tab_buttons: Dictionary = {}
var _tab_containers: Dictionary = {}
var _close_button: ActionButton = null

var _club: ClubData = null
var _formations: Array[FormationData] = []
var _draft_setup: TacticalSetupData = null
var _selected_slot_index: int = -1
var _syncing_controls: bool = false

var _formation_option: OptionButton = null
var _pitch_control: TacticsPitchControl = null
var _slider_pills: Dictionary = {}
var _inspector_title: Label = null
var _role_option: OptionButton = null
var _duty_box: HBoxContainer = null
var _flags_box: HBoxContainer = null
var _role_ids: Array[String] = []
var _tactics_error_label: Label = null
var _apply_button: ActionButton = null
var _cancel_button: ActionButton = null

var _on_pitch_label: Label = null
var _bench_label: Label = null
var _subs_summary_label: Label = null
var _subs_error_label: Label = null
var _pending_subs_box: VBoxContainer = null
var _queue_sub_button: ActionButton = null
var _on_pitch_box: VBoxContainer = null
var _bench_box: VBoxContainer = null
var _selected_out_id: String = ""
var _selected_in_id: String = ""
var _subs_locked: bool = false
var _last_subs_used: int = 0
var _last_subs_max: int = 5
var _last_subs_pending: int = 0

var _stats_rows_box: VBoxContainer = null


func _init() -> void:
	name = "MatchDrawer"
	visible = false
	_build_ui()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		retranslate()


func retranslate() -> void:
	for tab_name: String in TAB_NAMES:
		var btn: ActionButton = _tab_buttons.get(tab_name)
		if btn != null:
			btn.text = LocaleManager.translate(str(TAB_KEYS[tab_name]))
	if _close_button != null:
		_close_button.text = LocaleManager.translate("ui.common.close")
	if _apply_button != null:
		_apply_button.text = LocaleManager.translate("ui.common.apply")
	if _cancel_button != null:
		_cancel_button.text = LocaleManager.translate("ui.common.cancel")
	if _queue_sub_button != null:
		_queue_sub_button.text = LocaleManager.translate("ui.drawer.queue_sub")
	if _on_pitch_label != null:
		_on_pitch_label.text = LocaleManager.translate("ui.drawer.on_pitch_select_out")
	if _bench_label != null:
		_bench_label.text = LocaleManager.translate("ui.drawer.bench_select_in")
	if _subs_summary_label != null:
		_subs_summary_label.text = LocaleManager.translate(
			"ui.drawer.subs_summary",
			{"used": _last_subs_used, "max": _last_subs_max, "pending": _last_subs_pending}
		)
	_refresh_inspector()


func open_tab(tab_name: String) -> void:
	_active_tab = tab_name if tab_name in TAB_NAMES else "tactics"
	visible = true
	_refresh_tab_visibility()


func close_drawer() -> void:
	visible = false
	_tactics_error_label.text = ""
	_subs_error_label.text = ""


func get_active_tab() -> String:
	return _active_tab


func bind_tactics_draft(
	club: ClubData,
	active_setup: TacticalSetupData,
	formations: Array[FormationData],
) -> void:
	_club = club
	_formations = formations
	_draft_setup = active_setup.clone() if active_setup != null else null
	_selected_slot_index = -1
	_tactics_error_label.text = ""
	_populate_formations()
	_refresh_tactics_controls()


func show_tactics_errors(errors: Array[String]) -> void:
	_tactics_error_label.text = "\n".join(errors)


func show_subs_errors(errors: Array[String]) -> void:
	_subs_error_label.text = "\n".join(errors)


func refresh_subs(
	state: MatchStateData,
	config: MatchConfigData,
	active_setup: TacticalSetupData,
	used_bench_ids: Dictionary
) -> void:
	if state == null or config == null or active_setup == null:
		return
	var pending_home: Array[SubstitutionCommand] = []
	var pending_out_map: Dictionary = {}
	var pending_in_map: Dictionary = {}
	for sub: SubstitutionCommand in state.pending_subs:
		if sub != null and sub.team_id == "home":
			pending_home.append(sub)
			pending_out_map[sub.out_player_id] = true
			pending_in_map[sub.in_player_id] = true
	var max_subs: int = config.tuning.max_substitutions if config.tuning != null else 5
	_last_subs_used = state.subs_used_home
	_last_subs_max = max_subs
	_last_subs_pending = pending_home.size()
	_subs_summary_label.text = LocaleManager.translate(
		"ui.drawer.subs_summary",
		{"used": _last_subs_used, "max": _last_subs_max, "pending": _last_subs_pending}
	)
	_rebuild_pending_subs(pending_home, config)

	var on_pitch_ids: Dictionary = {}
	var home_players: Array[PlayerMatchData] = []
	for player: PlayerMatchData in state.players:
		if player.team_id == config.home_club_id:
			home_players.append(player)
			on_pitch_ids[player.player_id] = true

	if not on_pitch_ids.has(_selected_out_id) or pending_out_map.has(_selected_out_id):
		_selected_out_id = ""
	if (
		not active_setup.bench_player_ids.has(_selected_in_id)
		or used_bench_ids.has(_selected_in_id)
		or pending_in_map.has(_selected_in_id)
		or on_pitch_ids.has(_selected_in_id)
	):
		_selected_in_id = ""

	var cap_reached: bool = state.subs_used_home + pending_home.size() >= max_subs
	_subs_locked = cap_reached or state.phase == "full_time"
	_rebuild_on_pitch_list(home_players, config, active_setup, pending_out_map, _subs_locked)
	_rebuild_bench_list(
		active_setup.bench_player_ids,
		config,
		on_pitch_ids,
		used_bench_ids,
		pending_in_map,
		_subs_locked
	)
	_queue_sub_button.disabled = (
		_subs_locked or _selected_out_id.is_empty() or _selected_in_id.is_empty()
	)


func refresh_stats(
	state: MatchStateData, config: MatchConfigData, set_piece_counts: Dictionary
) -> void:
	if state == null or config == null or state.home_stats == null or state.away_stats == null:
		return
	_clear_children(_stats_rows_box)
	var h: TeamMatchStatsData = state.home_stats
	var a: TeamMatchStatsData = state.away_stats
	var rows: Array[Array] = [
		["Possession", "%d%%" % int(h.possession_percent), "%d%%" % int(a.possession_percent)],
		[
			"Shots (On Target)",
			"%d (%d)" % [h.shots, h.shots_on_target],
			"%d (%d)" % [a.shots, a.shots_on_target],
		],
		[
			"Passes (Comp)",
			"%d (%d)" % [h.passes, h.passes_completed],
			"%d (%d)" % [a.passes, a.passes_completed],
		],
		[
			"Short / Long",
			"%d / %d" % [h.passes_short, h.passes_long],
			"%d / %d" % [a.passes_short, a.passes_long],
		],
		["Tackles", str(h.tackles), str(a.tackles)],
		["Saves", str(h.saves), str(a.saves)],
		["Subs Used", str(state.subs_used_home), str(state.subs_used_away)],
		[
			"Corners",
			str(int(set_piece_counts.get("home_corner", 0))),
			str(int(set_piece_counts.get("away_corner", 0))),
		],
		[
			"Throw-ins",
			str(int(set_piece_counts.get("home_throw_in", 0))),
			str(int(set_piece_counts.get("away_throw_in", 0))),
		],
		[
			"Goal Kicks",
			str(int(set_piece_counts.get("home_goal_kick", 0))),
			str(int(set_piece_counts.get("away_goal_kick", 0))),
		],
	]
	_add_stat_row(
		_config_short(config.home_club, "HOME"),
		"STAT",
		_config_short(config.away_club, "AWAY"),
		UiTokens.ACCENT_GOLD
	)
	for entry: Array in rows:
		_add_stat_row(str(entry[1]), str(entry[0]), str(entry[2]), UiTokens.TEXT_PRIMARY)


func _config_short(club: ClubData, fallback: String) -> String:
	return club.short_name if club != null and not club.short_name.is_empty() else fallback


func _build_ui() -> void:
	var panel_style: StyleBoxFlat = StyleBoxFlat.new()
	panel_style.bg_color = UiTokens.BG_PANEL
	panel_style.border_color = UiTokens.BORDER_SUBTLE
	panel_style.border_width_left = 2
	panel_style.content_margin_left = UiTokens.SPACE_4
	panel_style.content_margin_right = UiTokens.SPACE_4
	panel_style.content_margin_top = UiTokens.SPACE_4
	panel_style.content_margin_bottom = UiTokens.SPACE_4
	add_theme_stylebox_override("panel", panel_style)

	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", UiTokens.SPACE_3)
	add_child(root)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", UiTokens.SPACE_2)
	root.add_child(header)
	for tab_name: String in TAB_NAMES:
		var btn: ActionButton = _make_button(LocaleManager.translate(str(TAB_KEYS[tab_name])))
		btn.name = "DrawerTab_%s" % tab_name
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(open_tab.bind(tab_name))
		_tab_buttons[tab_name] = btn
		header.add_child(btn)
	_close_button = _make_button(LocaleManager.translate("ui.common.close"))
	_close_button.name = "DrawerCloseButton"
	_close_button.variant = ActionButton.Variant.GHOST
	_close_button.pressed.connect(func() -> void: closed_requested.emit())
	header.add_child(_close_button)

	_build_tactics_tab(root)
	_build_subs_tab(root)
	_build_stats_tab(root)
	_refresh_tab_visibility()
	retranslate()


func _build_tactics_tab(root: VBoxContainer) -> void:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "TacticsTabScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_tab_containers["tactics"] = scroll

	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", UiTokens.SPACE_3)
	scroll.add_child(box)

	var form_row: HBoxContainer = HBoxContainer.new()
	form_row.add_theme_constant_override("separation", UiTokens.SPACE_2)
	box.add_child(form_row)
	var form_lbl: Label = _make_label("FORMATION", UiTokens.FONT_XS, UiTokens.TEXT_MUTED)
	form_lbl.custom_minimum_size = Vector2(84.0, 0.0)
	form_row.add_child(form_lbl)
	_formation_option = OptionButton.new()
	_formation_option.name = "DrawerFormationOption"
	_formation_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_formation_option.item_selected.connect(_on_formation_selected)
	form_row.add_child(_formation_option)

	_pitch_control = TacticsPitchControl.new()
	_pitch_control.name = "DrawerTacticsPitch"
	_pitch_control.custom_minimum_size = Vector2(360.0, 360.0)
	_pitch_control.slot_selected.connect(_on_pitch_slot_selected)
	_pitch_control.slot_anchor_changed.connect(_on_pitch_anchor_changed)
	box.add_child(_pitch_control)

	for field: String in SquadTacticsView.SLIDER_FIELDS:
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", UiTokens.SPACE_2)
		box.add_child(row)
		var caption: Label = _make_label(
			SquadTacticsView.SLIDER_LABELS[field], UiTokens.FONT_XS, UiTokens.TEXT_MUTED
		)
		caption.custom_minimum_size = Vector2(84.0, 0.0)
		row.add_child(caption)
		var pills: HBoxContainer = HBoxContainer.new()
		pills.add_theme_constant_override("separation", UiTokens.SPACE_1)
		pills.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(pills)
		_slider_pills[field] = []
		for val: int in range(1, 6):
			var pill_val: int = val
			var pill: ActionButton = _make_button(str(val))
			pill.custom_minimum_size = Vector2(28.0, 28.0)
			pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pill.pressed.connect(_on_slider_pressed.bind(field, pill_val))
			_slider_pills[field].append(pill)
			pills.add_child(pill)

	_inspector_title = _make_label(
		LocaleManager.translate("ui.drawer.select_slot_hint"), UiTokens.FONT_SM, UiTokens.TEXT_MUTED
	)
	box.add_child(_inspector_title)

	var role_row: HBoxContainer = HBoxContainer.new()
	role_row.add_theme_constant_override("separation", UiTokens.SPACE_2)
	box.add_child(role_row)
	var role_lbl: Label = _make_label("ROLE", UiTokens.FONT_XS, UiTokens.TEXT_MUTED)
	role_lbl.custom_minimum_size = Vector2(84.0, 0.0)
	role_row.add_child(role_lbl)
	_role_option = OptionButton.new()
	_role_option.name = "DrawerRoleOption"
	_role_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_role_option.item_selected.connect(_on_role_selected)
	role_row.add_child(_role_option)

	_duty_box = HBoxContainer.new()
	_duty_box.add_theme_constant_override("separation", UiTokens.SPACE_2)
	box.add_child(_duty_box)

	_flags_box = HBoxContainer.new()
	_flags_box.add_theme_constant_override("separation", UiTokens.SPACE_1)
	box.add_child(_flags_box)

	_tactics_error_label = _make_label("", UiTokens.FONT_XS, UiTokens.STATE_DANGER)
	_tactics_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_tactics_error_label)

	var actions: HBoxContainer = HBoxContainer.new()
	actions.add_theme_constant_override("separation", UiTokens.SPACE_3)
	box.add_child(actions)
	_apply_button = _make_button(LocaleManager.translate("ui.common.apply"))
	_apply_button.name = "ApplyTacticsButton"
	_apply_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_button.pressed.connect(_on_apply_pressed)
	actions.add_child(_apply_button)
	_cancel_button = _make_button(LocaleManager.translate("ui.common.cancel"))
	_cancel_button.name = "CancelTacticsButton"
	_cancel_button.variant = ActionButton.Variant.SECONDARY
	_cancel_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cancel_button.pressed.connect(func() -> void: closed_requested.emit())
	actions.add_child(_cancel_button)


func _build_subs_tab(root: VBoxContainer) -> void:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "SubsTabScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_tab_containers["subs"] = scroll

	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", UiTokens.SPACE_3)
	scroll.add_child(box)

	_subs_summary_label = _make_label(
		LocaleManager.translate(
			"ui.drawer.subs_summary_short", {"used": _last_subs_used, "max": _last_subs_max}
		),
		UiTokens.FONT_SM,
		UiTokens.ACCENT_GOLD
	)
	box.add_child(_subs_summary_label)

	_subs_error_label = _make_label("", UiTokens.FONT_XS, UiTokens.STATE_DANGER)
	_subs_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_subs_error_label)

	_pending_subs_box = VBoxContainer.new()
	_pending_subs_box.add_theme_constant_override("separation", UiTokens.SPACE_1)
	box.add_child(_pending_subs_box)

	_queue_sub_button = _make_button(LocaleManager.translate("ui.drawer.queue_sub"))
	_queue_sub_button.name = "QueueSubButton"
	_queue_sub_button.disabled = true
	_queue_sub_button.pressed.connect(_on_queue_sub_pressed)
	box.add_child(_queue_sub_button)

	_on_pitch_label = _make_label(
		LocaleManager.translate("ui.drawer.on_pitch_select_out"),
		UiTokens.FONT_XS,
		UiTokens.TEXT_MUTED
	)
	box.add_child(_on_pitch_label)
	_on_pitch_box = VBoxContainer.new()
	_on_pitch_box.add_theme_constant_override("separation", UiTokens.SPACE_1)
	box.add_child(_on_pitch_box)

	_bench_label = _make_label(
		LocaleManager.translate("ui.drawer.bench_select_in"), UiTokens.FONT_XS, UiTokens.TEXT_MUTED
	)
	box.add_child(_bench_label)
	_bench_box = VBoxContainer.new()
	_bench_box.add_theme_constant_override("separation", UiTokens.SPACE_1)
	box.add_child(_bench_box)


func _build_stats_tab(root: VBoxContainer) -> void:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "StatsTabScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_tab_containers["stats"] = scroll

	_stats_rows_box = VBoxContainer.new()
	_stats_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stats_rows_box.add_theme_constant_override("separation", UiTokens.SPACE_2)
	scroll.add_child(_stats_rows_box)


func _refresh_tab_visibility() -> void:
	for tab_name: String in TAB_NAMES:
		var btn: ActionButton = _tab_buttons.get(tab_name)
		if btn != null:
			btn.set_variant(
				(
					ActionButton.Variant.PRIMARY
					if tab_name == _active_tab
					else ActionButton.Variant.SECONDARY
				)
			)
		var container: Control = _tab_containers.get(tab_name)
		if container != null:
			container.visible = tab_name == _active_tab


func _populate_formations() -> void:
	_syncing_controls = true
	_formation_option.clear()
	for i: int in range(_formations.size()):
		var form: FormationData = _formations[i]
		_formation_option.add_item(form.name, i)
		if _draft_setup != null and form.id == _draft_setup.formation_id:
			_formation_option.select(i)
	_syncing_controls = false


func _refresh_tactics_controls() -> void:
	if _draft_setup == null:
		return
	var formation: FormationData = _formation_by_id(_draft_setup.formation_id)
	_pitch_control.bind_setup(_club, _draft_setup, formation)
	if _selected_slot_index >= 0:
		_pitch_control.select_slot(_selected_slot_index)
	for field: String in SquadTacticsView.SLIDER_FIELDS:
		var current_val: int = int(_draft_setup.get(field))
		var pills: Array = _slider_pills.get(field, [])
		for i: int in range(pills.size()):
			var pill: ActionButton = pills[i]
			pill.set_variant(
				(
					ActionButton.Variant.PRIMARY
					if (i + 1) == current_val
					else ActionButton.Variant.SECONDARY
				)
			)
	_refresh_inspector()


func _refresh_inspector() -> void:
	_clear_children(_duty_box)
	_clear_children(_flags_box)
	_role_option.clear()
	_role_ids.clear()
	if (
		_draft_setup == null
		or _selected_slot_index < 0
		or _selected_slot_index >= _draft_setup.slots.size()
	):
		_inspector_title.text = LocaleManager.translate("ui.drawer.select_slot_edit_hint")
		_role_option.disabled = true
		return
	var slot: TacticalSlotData = _draft_setup.slots[_selected_slot_index]
	var player: PlayerData = SquadEntry.find_player(_club, slot.player_id)
	_inspector_title.text = (
		LocaleManager
		. translate(
			"ui.squad.slot_title",
			{
				"index": _selected_slot_index + 1,
				"position": slot.position_code,
				"player": player.name if player != null else slot.player_id,
			}
		)
	)
	_syncing_controls = true
	_role_option.disabled = false
	var roles: Array = TacticalSetupData.ROLE_CATALOG.get(slot.position_code, [slot.role_id])
	for i: int in range(roles.size()):
		var rid: String = str(roles[i])
		_role_ids.append(rid)
		_role_option.add_item(rid.replace("_", " ").capitalize(), i)
		if rid == slot.role_id:
			_role_option.select(i)
	_syncing_controls = false

	var formation: FormationData = _formation_by_id(_draft_setup.formation_id)
	var allowed_duties: Array[String] = _allowed_duties_for(formation, _selected_slot_index)
	for duty: String in ["defend", "support", "attack"]:
		var btn: ActionButton = _make_button(duty.capitalize())
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.disabled = not allowed_duties.is_empty() and not allowed_duties.has(duty)
		btn.variant = (
			ActionButton.Variant.PRIMARY if slot.duty == duty else ActionButton.Variant.SECONDARY
		)
		btn.pressed.connect(_on_duty_pressed.bind(duty))
		_duty_box.add_child(btn)

	for flag: String in SquadTacticsView.SLOT_FLAGS:
		var btn: ActionButton = _make_button(SquadTacticsView.SLOT_FLAG_LABELS[flag])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var active: bool = bool(slot.get(flag))
		btn.variant = ActionButton.Variant.PRIMARY if active else ActionButton.Variant.GHOST
		btn.pressed.connect(_on_flag_pressed.bind(flag))
		_flags_box.add_child(btn)


func _on_formation_selected(index: int) -> void:
	if _syncing_controls or _draft_setup == null or index < 0 or index >= _formations.size():
		return
	var formation: FormationData = _formations[index]
	if formation.id == _draft_setup.formation_id:
		return
	_draft_setup.formation_id = formation.id
	for slot: TacticalSlotData in _draft_setup.slots:
		var form_slot: FormationSlotData = _find_formation_slot(formation, slot.slot_index)
		if form_slot == null:
			continue
		slot.position_code = form_slot.position_code
		slot.has_custom_anchor = false
		slot.custom_anchor = form_slot.anchor
		if not form_slot.allowed_duties.has(slot.duty):
			slot.duty = (
				"support"
				if form_slot.allowed_duties.has("support")
				else form_slot.allowed_duties[0]
			)
		var roles: Array = TacticalSetupData.ROLE_CATALOG.get(slot.position_code, [])
		if not roles.has(slot.role_id):
			slot.role_id = form_slot.default_role_id
	_refresh_tactics_controls()


func _on_pitch_slot_selected(slot_index: int) -> void:
	_selected_slot_index = slot_index
	_pitch_control.select_slot(slot_index)
	_refresh_inspector()


func _on_pitch_anchor_changed(slot_index: int, anchor: Vector2) -> void:
	if _draft_setup == null or slot_index <= 0 or slot_index >= _draft_setup.slots.size():
		return
	var slot: TacticalSlotData = _draft_setup.slots[slot_index]
	slot.has_custom_anchor = true
	slot.custom_anchor = anchor


func _on_slider_pressed(field: String, value: int) -> void:
	if _draft_setup == null:
		return
	_draft_setup.set(field, value)
	_refresh_tactics_controls()


func _on_role_selected(index: int) -> void:
	if _syncing_controls or _draft_setup == null or _selected_slot_index < 0:
		return
	if index >= 0 and index < _role_ids.size():
		_draft_setup.slots[_selected_slot_index].role_id = _role_ids[index]


func _on_duty_pressed(duty: String) -> void:
	if _draft_setup == null or _selected_slot_index < 0:
		return
	_draft_setup.slots[_selected_slot_index].duty = duty
	_refresh_inspector()


func _on_flag_pressed(flag: String) -> void:
	if _draft_setup == null or _selected_slot_index < 0:
		return
	var slot: TacticalSlotData = _draft_setup.slots[_selected_slot_index]
	var turning_on: bool = not bool(slot.get(flag))
	if turning_on and flag in TacticalSetupData.MUTUALLY_EXCLUSIVE_FLAGS:
		for other: String in TacticalSetupData.MUTUALLY_EXCLUSIVE_FLAGS:
			if other != flag:
				slot.set(other, false)
	slot.set(flag, turning_on)
	_refresh_inspector()


func _on_apply_pressed() -> void:
	if _draft_setup == null:
		return
	var formation: FormationData = _formation_by_id(_draft_setup.formation_id)
	tactics_apply_requested.emit(_draft_setup.clone(), formation)


func _on_queue_sub_pressed() -> void:
	if _selected_out_id.is_empty() or _selected_in_id.is_empty():
		return
	sub_queue_requested.emit(_selected_out_id, _selected_in_id)
	_selected_out_id = ""
	_selected_in_id = ""


func _rebuild_pending_subs(
	pending_home: Array[SubstitutionCommand], config: MatchConfigData
) -> void:
	_clear_children(_pending_subs_box)
	for sub: SubstitutionCommand in pending_home:
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", UiTokens.SPACE_2)
		var out_name: String = _player_name(config.home_club, sub.out_player_id)
		var in_name: String = _player_name(config.home_club, sub.in_player_id)
		var lbl: Label = _make_label(
			"%s -> %s" % [out_name, in_name], UiTokens.FONT_XS, UiTokens.TEXT_PRIMARY
		)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		var cancel_btn: ActionButton = _make_button(LocaleManager.translate("ui.common.cancel"))
		cancel_btn.variant = ActionButton.Variant.DANGER
		cancel_btn.pressed.connect(func() -> void: sub_cancel_requested.emit(sub.out_player_id))
		row.add_child(cancel_btn)
		_pending_subs_box.add_child(row)


func _rebuild_on_pitch_list(
	home_players: Array[PlayerMatchData],
	config: MatchConfigData,
	active_setup: TacticalSetupData,
	pending_out_map: Dictionary,
	cap_reached: bool
) -> void:
	_clear_children(_on_pitch_box)
	var pos_by_id: Dictionary = {}
	for slot: TacticalSlotData in active_setup.slots:
		pos_by_id[slot.player_id] = slot.position_code
	for player: PlayerMatchData in home_players:
		var is_pending: bool = pending_out_map.has(player.player_id)
		var pos_code: String = str(pos_by_id.get(player.player_id, player.role_group))
		var name_text: String = _player_name(config.home_club, player.player_id)
		var suffix: String = (
			" " + LocaleManager.translate("ui.common.pending_tag") if is_pending else ""
		)
		var btn: ActionButton = _make_button(
			(
				"#%d %s · %s · %d%%%s"
				% [player.shirt_number, name_text, pos_code, int(player.stamina), suffix]
			)
		)
		btn.disabled = is_pending or cap_reached
		btn.variant = (
			ActionButton.Variant.PRIMARY
			if _selected_out_id == player.player_id
			else ActionButton.Variant.GHOST
		)
		btn.set_meta("player_id", player.player_id)
		btn.pressed.connect(_select_out_player.bind(player.player_id))
		_on_pitch_box.add_child(btn)


func _rebuild_bench_list(
	bench_ids: Array[String],
	config: MatchConfigData,
	on_pitch_ids: Dictionary,
	used_bench_ids: Dictionary,
	pending_in_map: Dictionary,
	cap_reached: bool
) -> void:
	_clear_children(_bench_box)
	for bench_id: String in bench_ids:
		if on_pitch_ids.has(bench_id) or used_bench_ids.has(bench_id):
			continue
		var player: PlayerData = SquadEntry.find_player(config.home_club, bench_id)
		if player == null:
			continue
		var is_pending: bool = pending_in_map.has(bench_id)
		var suffix: String = (
			" " + LocaleManager.translate("ui.common.pending_tag") if is_pending else ""
		)
		var btn: ActionButton = _make_button(
			"#%d %s · %s%s" % [player.shirt_number, player.name, player.natural_position, suffix]
		)
		btn.disabled = is_pending or cap_reached
		btn.variant = (
			ActionButton.Variant.PRIMARY
			if _selected_in_id == bench_id
			else ActionButton.Variant.GHOST
		)
		btn.set_meta("player_id", bench_id)
		btn.pressed.connect(_select_in_player.bind(bench_id))
		_bench_box.add_child(btn)


func _select_out_player(player_id: String) -> void:
	_selected_out_id = player_id
	_subs_error_label.text = ""
	_queue_sub_button.disabled = (
		_subs_locked or _selected_out_id.is_empty() or _selected_in_id.is_empty()
	)
	_highlight_selected_button(_on_pitch_box, player_id)


func _select_in_player(player_id: String) -> void:
	_selected_in_id = player_id
	_subs_error_label.text = ""
	_queue_sub_button.disabled = (
		_subs_locked or _selected_out_id.is_empty() or _selected_in_id.is_empty()
	)
	_highlight_selected_button(_bench_box, player_id)


func _highlight_selected_button(container: VBoxContainer, selected_id: String) -> void:
	for child: Node in container.get_children():
		if child is ActionButton:
			var btn: ActionButton = child
			btn.set_variant(
				(
					ActionButton.Variant.PRIMARY
					if str(btn.get_meta("player_id", "")) == selected_id
					else ActionButton.Variant.GHOST
				)
			)


func _add_stat_row(left: String, label: String, right: String, color: Color) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	var l_lbl: Label = _make_label(left, UiTokens.FONT_SM, color)
	l_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var c_lbl: Label = _make_label(label, UiTokens.FONT_XS, UiTokens.TEXT_MUTED)
	c_lbl.custom_minimum_size = Vector2(130.0, 0.0)
	c_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var r_lbl: Label = _make_label(right, UiTokens.FONT_SM, color)
	r_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(l_lbl)
	row.add_child(c_lbl)
	row.add_child(r_lbl)
	_stats_rows_box.add_child(row)


func _formation_by_id(formation_id: String) -> FormationData:
	for form: FormationData in _formations:
		if form.id == formation_id:
			return form
	return null


func _find_formation_slot(formation: FormationData, slot_index: int) -> FormationSlotData:
	if formation == null:
		return null
	for slot: FormationSlotData in formation.slots:
		if slot.slot_index == slot_index:
			return slot
	return null


func _allowed_duties_for(formation: FormationData, slot_index: int) -> Array[String]:
	var slot: FormationSlotData = _find_formation_slot(formation, slot_index)
	return slot.allowed_duties if slot != null else []


func _player_name(club: ClubData, player_id: String) -> String:
	var player: PlayerData = SquadEntry.find_player(club, player_id)
	return player.name if player != null else player_id


func _make_label(text_val: String, font_size: int, color: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	lbl.text = text_val
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	return lbl


func _clear_children(container: Node) -> void:
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _make_button(text_val: String) -> ActionButton:
	var btn: ActionButton = ActionButton.new()
	btn.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	btn.text = text_val
	return btn

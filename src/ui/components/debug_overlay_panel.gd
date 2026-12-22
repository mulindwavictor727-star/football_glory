class_name DebugOverlayPanel
extends Control

## Floating debug layer bar and top left player inspector panel for MatchScreen.
## Stays visually clear of the right side MatchDrawer.

signal layer_toggled(layer_key: String)
signal log_ai_toggled
signal export_log_requested
signal inspector_dismissed

var _debug_bar: PanelCard = null
var _layer_buttons: Dictionary = {}
var _log_ai_button: ActionButton = null
var _export_button: ActionButton = null
var _export_status: Label = null
var _inspector: PanelCard = null
var _inspector_title: Label = null
var _inspector_body: Label = null
var _inspector_close: ActionButton = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_bar()
	_build_inspector()


func set_bar_visible(is_visible: bool) -> void:
	if _debug_bar != null:
		_debug_bar.visible = is_visible
	if not is_visible and _inspector != null:
		_inspector.visible = false


func is_bar_visible() -> bool:
	return _debug_bar != null and _debug_bar.visible


func set_layer_enabled(layer_key: String, enabled: bool) -> void:
	var chip: ActionButton = _layer_buttons.get(layer_key) as ActionButton
	if chip != null:
		chip.variant = (ActionButton.Variant.PRIMARY if enabled else ActionButton.Variant.SECONDARY)


func set_log_ai_pinned(pinned: bool) -> void:
	if _log_ai_button != null:
		_log_ai_button.variant = (
			ActionButton.Variant.PRIMARY if pinned else ActionButton.Variant.SECONDARY
		)


func set_export_status(message: String, is_error: bool = false) -> void:
	if _export_status == null:
		return
	_export_status.add_theme_color_override(
		"font_color", UiTokens.STATE_DANGER if is_error else UiTokens.TEXT_MUTED
	)
	_export_status.text = message


func show_inspector(title_text: String, body_text: String) -> void:
	if _inspector == null:
		return
	_inspector.visible = true
	_inspector_title.text = title_text
	_inspector_body.text = body_text


func hide_inspector() -> void:
	if _inspector != null:
		_inspector.visible = false


func is_inspector_visible() -> bool:
	return _inspector != null and _inspector.visible


func get_inspector_body_text() -> String:
	return _inspector_body.text if _inspector_body != null else ""


func render_inspector(
	player_name: String, found: PlayerAiDebugData, subbed_off_notice: String
) -> void:
	if found == null:
		if subbed_off_notice.is_empty():
			hide_inspector()
			return
		show_inspector(
			"Player Inspector" if player_name.is_empty() else player_name, subbed_off_notice
		)
		return
	var lines: Array[String] = [
		"FSM: %s | Intent: %s (prev: %s)" % [found.fsm_state, found.intent, found.previous_intent],
		(
			"Score: %.1f | Hyst: %.1f | Lock: %s"
			% [found.winning_score, found.hysteresis_bonus, "yes" if found.commit_locked else "no"]
		),
		"Pass target: %s" % (found.pass_target_id if not found.pass_target_id.is_empty() else "-"),
		(
			"Stamina: %.0f | Pressure: %.2f | Near opp: %.1fm"
			% [found.stamina, found.pressure_score, found.nearest_opponent_dist_m]
		),
		(
			"Ball visible: %s | Mem age: %.2fs | Stagger: %d"
			% [
				"yes" if found.ball_visible else "no",
				found.ball_memory_age_sec,
				found.stagger_ticks,
			]
		),
	]
	if not found.utility_scores.is_empty():
		var score_parts: Array[String] = []
		for key: Variant in found.utility_scores:
			score_parts.append("%s=%.1f" % [str(key), float(found.utility_scores[key])])
		lines.append("Scores: %s" % ", ".join(score_parts))
	show_inspector("%s (%s)" % [player_name, found.player_id], "\n".join(lines))


func _build_bar() -> void:
	_debug_bar = PanelCard.new()
	_debug_bar.name = "DebugBar"
	_debug_bar.elevated = true
	_debug_bar.visible = false
	_debug_bar.position = Vector2(
		float(UiTokens.SPACE_4), float(UiTokens.SPACE_7 + UiTokens.SPACE_8)
	)
	add_child(_debug_bar)

	var bar_vbox: VBoxContainer = VBoxContainer.new()
	bar_vbox.add_theme_constant_override("separation", UiTokens.SPACE_1)
	_debug_bar.add_child(bar_vbox)

	var bar_row: HBoxContainer = HBoxContainer.new()
	bar_row.add_theme_constant_override("separation", UiTokens.SPACE_1)
	bar_vbox.add_child(bar_row)

	var layer_defs: Array[Array] = [
		["states", "States"],
		["cones", "Cones"],
		["lanes", "Lanes"],
		["tactics", "Tactics"],
	]
	for entry: Array in layer_defs:
		var layer_key: String = str(entry[0])
		var chip: ActionButton = _make_button(str(entry[1]))
		chip.name = "DebugLayer_%s" % layer_key
		chip.variant = ActionButton.Variant.PRIMARY
		chip.pressed.connect(func() -> void: layer_toggled.emit(layer_key))
		_layer_buttons[layer_key] = chip
		bar_row.add_child(chip)

	_log_ai_button = _make_button("Log AI")
	_log_ai_button.name = "DebugLogAiButton"
	_log_ai_button.variant = ActionButton.Variant.SECONDARY
	_log_ai_button.pressed.connect(func() -> void: log_ai_toggled.emit())
	bar_row.add_child(_log_ai_button)

	_export_button = _make_button("Export Log")
	_export_button.name = "DebugExportLogButton"
	_export_button.variant = ActionButton.Variant.SECONDARY
	_export_button.pressed.connect(func() -> void: export_log_requested.emit())
	bar_row.add_child(_export_button)

	_export_status = _make_label(UiTokens.FONT_XS)
	_export_status.name = "DebugExportLogStatusLabel"
	_export_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bar_vbox.add_child(_export_status)


func _build_inspector() -> void:
	_inspector = PanelCard.new()
	_inspector.name = "DebugInspector"
	_inspector.elevated = true
	_inspector.visible = false
	_inspector.custom_minimum_size = Vector2(280.0, 0.0)
	_inspector.position = Vector2(
		float(UiTokens.SPACE_4), float(UiTokens.SPACE_7 + UiTokens.SPACE_8 + 78)
	)
	add_child(_inspector)

	var insp_vbox: VBoxContainer = VBoxContainer.new()
	insp_vbox.add_theme_constant_override("separation", UiTokens.SPACE_1)
	_inspector.add_child(insp_vbox)

	var header_row: HBoxContainer = HBoxContainer.new()
	header_row.add_theme_constant_override("separation", UiTokens.SPACE_2)
	insp_vbox.add_child(header_row)

	_inspector_title = _make_label(UiTokens.FONT_SM)
	_inspector_title.name = "DebugInspectorTitle"
	_inspector_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inspector_title.add_theme_color_override("font_color", UiTokens.ACCENT_GOLD)
	header_row.add_child(_inspector_title)

	_inspector_close = _make_button("X")
	_inspector_close.name = "DebugInspectorCloseButton"
	_inspector_close.variant = ActionButton.Variant.GHOST
	_inspector_close.pressed.connect(func() -> void: inspector_dismissed.emit())
	header_row.add_child(_inspector_close)

	_inspector_body = _make_label(UiTokens.FONT_XS)
	_inspector_body.name = "DebugInspectorBody"
	_inspector_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inspector_body.add_theme_color_override("font_color", UiTokens.TEXT_PRIMARY)
	insp_vbox.add_child(_inspector_body)


func _make_label(font_size: int) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", UiTokens.TEXT_PRIMARY)
	return label


func _make_button(text: String) -> ActionButton:
	var button: ActionButton = ActionButton.new()
	button.text = text
	return button

class_name TacticsPitchControl
extends Control

## Vertical full pitch editor for tactical slot anchors. Renders the 11
## starting slots as kit tokens and lets the manager drag outfield slots
## (1..10); slot 0 (GK) stays locked to its formation anchor.
## Anchor mapping matches the sim: u = anchor.y across the width,
## v = 1.0 - anchor.x along the length.

signal slot_selected(slot_index: int)
signal slot_anchor_changed(slot_index: int, anchor: Vector2)

const ANCHOR_MIN: float = 0.05
const ANCHOR_MAX: float = 0.95
const PITCH_MARGIN: float = 24.0
const MOW_BAND_COUNT: int = 10
const LINE_WIDTH: float = 2.0
const TOKEN_SCALE: float = 0.5
const TOKEN_HIT_RADIUS: float = 26.0

var _club: ClubData = null
var _setup: TacticalSetupData = null
var _formation: FormationData = null
var _selected_slot_index: int = -1
var _drag_slot_index: int = -1
var _tokens: Dictionary = {}


func _ready() -> void:
	resized.connect(_on_resized)


func bind_setup(club: ClubData, setup: TacticalSetupData, formation: FormationData) -> void:
	_club = club
	_setup = setup
	_formation = formation
	_selected_slot_index = -1
	_drag_slot_index = -1
	_rebuild_tokens()
	queue_redraw()


func select_slot(slot_index: int) -> void:
	_selected_slot_index = slot_index
	for index: Variant in _tokens:
		var token: PlayerTokenView = _tokens[index]
		token.spec.is_selected = int(index) == slot_index
		token.queue_redraw()
	queue_redraw()


func get_selected_slot() -> int:
	return _selected_slot_index


func slot_anchor(slot_index: int) -> Vector2:
	if _setup == null or slot_index < 0 or slot_index >= _setup.slots.size():
		return Vector2(0.5, 0.5)
	return _slot_anchor(_setup.slots[slot_index])


func _gui_input(event: InputEvent) -> void:
	if _setup == null:
		return
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		if mouse_event.button_index != MOUSE_BUTTON_LEFT:
			return
		if mouse_event.pressed:
			var hit_index: int = _hit_slot(mouse_event.position)
			if hit_index >= 0:
				select_slot(hit_index)
				slot_selected.emit(hit_index)
				_drag_slot_index = hit_index if hit_index > 0 else -1
			accept_event()
		else:
			_drag_slot_index = -1
	elif event is InputEventMouseMotion and _drag_slot_index > 0:
		var motion_event: InputEventMouseMotion = event as InputEventMouseMotion
		if motion_event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_try_move_slot(_drag_slot_index, motion_event.position)
			accept_event()


func _try_move_slot(slot_index: int, local_position: Vector2) -> void:
	if slot_index <= 0 or _setup == null:
		return
	var rect: Rect2 = _pitch_rect()
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var u: float = clampf(
		(local_position.x - rect.position.x) / rect.size.x, ANCHOR_MIN, ANCHOR_MAX
	)
	var v: float = clampf(
		(local_position.y - rect.position.y) / rect.size.y, ANCHOR_MIN, ANCHOR_MAX
	)
	var anchor: Vector2 = Vector2(1.0 - v, u)
	var slot: TacticalSlotData = _setup.slots[slot_index]
	slot.has_custom_anchor = true
	slot.custom_anchor = anchor
	slot_anchor_changed.emit(slot_index, anchor)
	_position_tokens()


func _hit_slot(local_position: Vector2) -> int:
	var best_index: int = -1
	var best_distance: float = TOKEN_HIT_RADIUS
	for index: Variant in _tokens:
		var token: PlayerTokenView = _tokens[index]
		var distance: float = token.position.distance_to(local_position)
		if distance < best_distance:
			best_distance = distance
			best_index = int(index)
	return best_index


func _slot_anchor(slot: TacticalSlotData) -> Vector2:
	if slot.has_custom_anchor:
		return slot.custom_anchor
	if _formation != null:
		for formation_slot: FormationSlotData in _formation.slots:
			if formation_slot.slot_index == slot.slot_index:
				return formation_slot.anchor
	return Vector2(0.5, 0.5)


func _anchor_to_local(anchor: Vector2) -> Vector2:
	var rect: Rect2 = _pitch_rect()
	return Vector2(
		rect.position.x + anchor.y * rect.size.x, rect.position.y + (1.0 - anchor.x) * rect.size.y
	)


func _pitch_rect() -> Rect2:
	var size: Vector2 = self.size
	if size.x <= 0.0 or size.y <= 0.0:
		return Rect2()
	var available: Vector2 = size - Vector2(PITCH_MARGIN, PITCH_MARGIN) * 2.0
	var pitch_aspect: float = 68.0 / 105.0
	var height: float = available.y
	var width: float = height * pitch_aspect
	if width > available.x:
		width = available.x
		height = width / pitch_aspect
	var origin: Vector2 = (size - Vector2(width, height)) * 0.5
	return Rect2(origin, Vector2(width, height))


func _on_resized() -> void:
	_position_tokens()
	queue_redraw()


func _rebuild_tokens() -> void:
	for child: Node in get_children():
		if child is PlayerTokenView:
			child.queue_free()
	_tokens.clear()
	if _club == null or _setup == null:
		return
	for slot: TacticalSlotData in _setup.slots:
		var token: PlayerTokenView = PlayerTokenView.new()
		token.name = "SlotToken%d" % slot.slot_index
		add_child(token)
		token.apply_spec(_token_spec_for(slot))
		token.scale = Vector2.ONE * TOKEN_SCALE
		_tokens[slot.slot_index] = token
	_position_tokens()


func _position_tokens() -> void:
	if _setup == null:
		return
	for slot: TacticalSlotData in _setup.slots:
		var token: PlayerTokenView = _tokens.get(slot.slot_index)
		if token == null:
			continue
		token.position = _anchor_to_local(_slot_anchor(slot))
		token.spec.is_selected = slot.slot_index == _selected_slot_index


func _token_spec_for(slot: TacticalSlotData) -> PlayerTokenSpec:
	var player: PlayerData = _find_player(slot.player_id)
	var kit: KitPaletteData = _club.home_kit if _club != null else null
	var primary: Color = Color.html(kit.primary_hex) if kit != null else UiTokens.BG_PANEL_ELEVATED
	var secondary: Color = Color.html(kit.secondary_hex) if kit != null else UiTokens.TEXT_MUTED
	var number_color: Color = Color.html(kit.number_hex) if kit != null else UiTokens.TEXT_PRIMARY
	return PlayerTokenSpec.new().with_values(
		player.shirt_number if player != null else 0,
		PlayerTokenSpec.normalize_role_group(slot.position_code),
		primary,
		secondary,
		number_color,
		1.0,
		slot.slot_index == _selected_slot_index,
		false
	)


func _find_player(player_id: String) -> PlayerData:
	if _club == null:
		return null
	for player: PlayerData in _club.players:
		if player.id == player_id:
			return player
	return null


func _draw() -> void:
	var rect: Rect2 = _pitch_rect()
	if rect.size.x <= 0.0:
		return
	_draw_turf(rect)
	_draw_markings(rect)


func _draw_turf(rect: Rect2) -> void:
	var turf_light: Color = UiTokens.PITCH_TURF.lightened(0.06)
	var turf_dark: Color = UiTokens.PITCH_TURF.darkened(0.05)
	var band_height: float = rect.size.y / float(MOW_BAND_COUNT)
	for index: int in range(MOW_BAND_COUNT):
		draw_rect(
			Rect2(rect.position.x, rect.position.y + band_height * index, rect.size.x, band_height),
			turf_light if index % 2 == 0 else turf_dark
		)


func _draw_markings(rect: Rect2) -> void:
	var line_color: Color = Color("#e9eef2", 0.85)
	var center: Vector2 = rect.position + rect.size * 0.5
	draw_rect(rect, line_color, false, LINE_WIDTH)
	draw_line(
		rect.position + Vector2(0.0, rect.size.y * 0.5),
		rect.position + Vector2(rect.size.x, rect.size.y * 0.5),
		line_color,
		LINE_WIDTH
	)
	var circle_radius: float = rect.size.y / 105.0 * 9.15
	draw_arc(center, circle_radius, 0.0, TAU, 48, line_color, LINE_WIDTH, true)
	draw_circle(center, LINE_WIDTH * 1.5, line_color)
	var penalty_width: float = rect.size.x * (40.32 / 68.0)
	var penalty_depth: float = rect.size.y * (16.5 / 105.0)
	var goal_box_width: float = rect.size.x * (18.32 / 68.0)
	var goal_box_depth: float = rect.size.y * (5.5 / 105.0)
	for end_sign: float in [-1.0, 1.0]:
		var top_end: bool = end_sign < 0.0
		var edge_y: float = rect.position.y if top_end else rect.end.y
		draw_rect(
			Rect2(
				center.x - penalty_width * 0.5,
				edge_y if top_end else edge_y - penalty_depth,
				penalty_width,
				penalty_depth
			),
			line_color,
			false,
			LINE_WIDTH
		)
		draw_rect(
			Rect2(
				center.x - goal_box_width * 0.5,
				edge_y if top_end else edge_y - goal_box_depth,
				goal_box_width,
				goal_box_depth
			),
			line_color,
			false,
			LINE_WIDTH
		)

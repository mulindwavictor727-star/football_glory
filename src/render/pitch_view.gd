class_name PitchView
extends Node2D

## Procedural vertical 2D pitch. Draws turf and markings, owns one BallView
## and a pool of 22 PlayerTokenView instances driven purely by MatchStateData.

const PITCH_MARGIN_PX: float = 96.0
const PLAYER_TOKEN_DIAMETER_M: float = 1.6
const TOKEN_BASE_DIAMETER_PX: float = 44.0
const GOAL_DEPTH_M: float = 2.2
const PENALTY_BOX_WIDTH_M: float = 40.32
const PENALTY_BOX_DEPTH_M: float = 16.5
const GOAL_BOX_WIDTH_M: float = 18.32
const GOAL_BOX_DEPTH_M: float = 5.5
const LINE_WIDTH_PX: float = 2.0
const MOW_BAND_COUNT: int = 10

var _state: MatchStateData = null
var _config: MatchConfigData = null
var _pitch_rect: Rect2 = Rect2()
var _tokens: Dictionary = {}
var _ball_view: BallView = null


func _ready() -> void:
	_ball_view = BallView.new()
	_ball_view.name = "BallView"
	add_child(_ball_view)
	if get_viewport() != null:
		get_viewport().size_changed.connect(queue_redraw)


func apply_state(state: MatchStateData, config: MatchConfigData) -> void:
	_state = state
	_config = config
	if _state == null or _state.ball == null or _config == null:
		return
	_ensure_tokens()
	var active_ids: Dictionary = {}
	var token_scale: float = _token_scale()
	for player: PlayerMatchData in _state.players:
		active_ids[player.player_id] = true
		var token: PlayerTokenView = _tokens.get(player.player_id)
		if token == null:
			continue
		token.visible = true
		token.position = meter_to_local(player.position)
		token.scale = Vector2.ONE * token_scale
		token.apply_spec(_token_spec_for(player))
	for player_id: Variant in _tokens:
		var stale_token: PlayerTokenView = _tokens[player_id]
		if not active_ids.has(player_id):
			stale_token.visible = false
	_ball_view.position = meter_to_local(_state.ball.position, false)
	_ball_view.scale = Vector2.ONE * _token_scale() * 0.5
	queue_redraw()


func pitch_rect() -> Rect2:
	return _pitch_rect


func pick_player_id_at(local_pos: Vector2) -> String:
	var best_id: String = ""
	var best_dist_sq: float = INF
	var hit_radius: float = maxf(TOKEN_BASE_DIAMETER_PX * _token_scale() * 0.5 + 4.0, 14.0)
	var hit_radius_sq: float = hit_radius * hit_radius
	for player_id: Variant in _tokens:
		var token: PlayerTokenView = _tokens[player_id]
		if token == null or not token.visible:
			continue
		var dist_sq: float = token.position.distance_squared_to(local_pos)
		if dist_sq <= hit_radius_sq and dist_sq < best_dist_sq:
			best_dist_sq = dist_sq
			best_id = str(player_id)
	return best_id


func meter_to_local(meters: Vector2, clamp_to_pitch: bool = true) -> Vector2:
	if _pitch_rect.size.x <= 0.0 or _pitch_rect.size.y <= 0.0:
		_pitch_rect = _compute_pitch_rect()
	var width_m: float = _config.tuning.pitch_width_m if _config != null else 68.0
	var length_m: float = _config.tuning.pitch_length_m if _config != null else 105.0
	var u: float = meters.x / width_m
	var v: float = meters.y / length_m
	if clamp_to_pitch:
		u = clampf(u, 0.0, 1.0)
		v = clampf(v, 0.0, 1.0)
	return Vector2(
		_pitch_rect.position.x + u * _pitch_rect.size.x,
		_pitch_rect.position.y + v * _pitch_rect.size.y
	)


func _draw() -> void:
	_pitch_rect = _compute_pitch_rect()
	if _pitch_rect.size.x <= 0.0:
		return
	_draw_turf()
	_draw_markings()


func _compute_pitch_rect() -> Rect2:
	var viewport_size: Vector2 = get_viewport_rect().size
	var available: Vector2 = viewport_size - Vector2(PITCH_MARGIN_PX, PITCH_MARGIN_PX) * 2.0
	if available.x <= 0.0 or available.y <= 0.0:
		return Rect2()
	var length_m: float = _config.tuning.pitch_length_m if _config != null else 105.0
	var width_m: float = _config.tuning.pitch_width_m if _config != null else 68.0
	var pitch_aspect: float = width_m / length_m
	var height: float = available.y
	var width: float = height * pitch_aspect
	if width > available.x:
		width = available.x
		height = width / pitch_aspect
	var origin: Vector2 = (viewport_size - Vector2(width, height)) * 0.5
	return Rect2(origin, Vector2(width, height))


func _draw_turf() -> void:
	var turf_light: Color = UiTokens.PITCH_TURF.lightened(0.06)
	var turf_dark: Color = UiTokens.PITCH_TURF.darkened(0.05)
	var band_height: float = _pitch_rect.size.y / float(MOW_BAND_COUNT)
	for index: int in range(MOW_BAND_COUNT):
		var band_rect: Rect2 = Rect2(
			_pitch_rect.position.x,
			_pitch_rect.position.y + band_height * float(index),
			_pitch_rect.size.x,
			band_height
		)
		draw_rect(band_rect, turf_light if index % 2 == 0 else turf_dark)


func _draw_markings() -> void:
	var line_color: Color = Color("#e9eef2", 0.85)
	var goal_color: Color = Color("#d8b36b")
	var half: Vector2 = _pitch_rect.size * 0.5
	var center: Vector2 = _pitch_rect.position + half

	# Boundary and halfway line.
	draw_rect(_pitch_rect, line_color, false, LINE_WIDTH_PX)
	draw_line(
		_pitch_rect.position + Vector2(0.0, half.y),
		_pitch_rect.position + Vector2(_pitch_rect.size.x, half.y),
		line_color,
		LINE_WIDTH_PX
	)

	# Center circle and spot.
	draw_arc(center, _px_per_meter() * 9.15, 0.0, TAU, 48, line_color, LINE_WIDTH_PX, true)
	draw_circle(center, LINE_WIDTH_PX * 1.5, line_color)

	# Penalty and goal boxes at both ends.
	for end_sign: float in [-1.0, 1.0]:
		var rects: Dictionary = end_markings_rects(end_sign)
		draw_rect(rects["penalty_box"], line_color, false, LINE_WIDTH_PX)
		draw_rect(rects["goal_box"], line_color, false, LINE_WIDTH_PX)
		draw_rect(rects["goal_mouth"], goal_color, false, LINE_WIDTH_PX * 1.5)


func end_markings_rects(end_sign: float) -> Dictionary:
	if _pitch_rect.size.x <= 0.0 or _pitch_rect.size.y <= 0.0:
		_pitch_rect = _compute_pitch_rect()
	var center_x: float = _pitch_rect.position.x + _pitch_rect.size.x * 0.5
	var px_per_m: float = _px_per_meter()
	var penalty_width_px: float = PENALTY_BOX_WIDTH_M * px_per_m
	var penalty_depth_px: float = PENALTY_BOX_DEPTH_M * px_per_m
	var goal_box_width_px: float = GOAL_BOX_WIDTH_M * px_per_m
	var goal_box_depth_px: float = GOAL_BOX_DEPTH_M * px_per_m
	var goal_half_width_px: float = (
		(_config.tuning.goal_width_m if _config != null else 7.32) * px_per_m * 0.5
	)
	var goal_depth_px: float = GOAL_DEPTH_M * px_per_m
	var top_end: bool = end_sign < 0.0
	var edge_y: float = _pitch_rect.position.y if top_end else _pitch_rect.end.y
	return {
		"penalty_box":
		Rect2(
			center_x - penalty_width_px * 0.5,
			edge_y if top_end else edge_y - penalty_depth_px,
			penalty_width_px,
			penalty_depth_px
		),
		"goal_box":
		Rect2(
			center_x - goal_box_width_px * 0.5,
			edge_y if top_end else edge_y - goal_box_depth_px,
			goal_box_width_px,
			goal_box_depth_px
		),
		"goal_mouth":
		Rect2(
			center_x - goal_half_width_px,
			edge_y - goal_depth_px if top_end else edge_y,
			goal_half_width_px * 2.0,
			goal_depth_px
		),
	}


func _ensure_tokens() -> void:
	if _state == null:
		return
	for player: PlayerMatchData in _state.players:
		if _tokens.has(player.player_id):
			continue
		var token: PlayerTokenView = PlayerTokenView.new()
		token.name = "Token_%s" % player.player_id
		add_child(token)
		_tokens[player.player_id] = token


func _token_spec_for(player: PlayerMatchData) -> PlayerTokenSpec:
	var kit: KitPaletteData = _config.home_kit_resolved
	if player.team_id == _config.away_club_id:
		kit = _config.away_kit_resolved
	return PlayerTokenSpec.new().with_values(
		player.shirt_number,
		PlayerTokenSpec.normalize_role_group(player.role_group),
		Color.html(kit.primary_hex) if kit != null else Color("#07111d"),
		Color.html(kit.secondary_hex) if kit != null else Color("#e9eef2"),
		Color.html(kit.number_hex) if kit != null else Color("#e9eef2"),
		clampf(player.stamina / 100.0, 0.0, 1.0),
		false,
		true
	)


func _px_per_meter() -> float:
	if _pitch_rect.size.y <= 0.0:
		return 1.0
	var length_m: float = _config.tuning.pitch_length_m if _config != null else 105.0
	return _pitch_rect.size.y / length_m


func _token_scale() -> float:
	return clampf(_px_per_meter() * PLAYER_TOKEN_DIAMETER_M / TOKEN_BASE_DIAMETER_PX, 0.12, 0.8)

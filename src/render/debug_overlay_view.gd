class_name DebugOverlayView
extends Node2D

## Read only Node2D debug overlay drawn above PitchView.
## Renders States, Cones, Lanes, and Tactics layers and handles player token hit testing.

signal player_selected(player_id: String)

const BADGE_FONT_SIZE: int = 10
const CONE_SEGMENTS: int = 24
const ARROW_HEAD_LENGTH: float = 8.0
const ARROW_HEAD_HALF_WIDTH: float = 4.5

var _snapshot: AiDebugSnapshotData = null
var _pitch_view: PitchView = null
var _layers: Dictionary = {
	"states": true,
	"cones": true,
	"lanes": true,
	"tactics": true,
}
var _selected_player_id: String = ""
var _home_club_id: String = ""
var _home_color: Color = UiTokens.ACCENT_GOLD
var _away_color: Color = UiTokens.TEXT_PRIMARY
var _last_ai_tick_index: int = -1
var _last_layers_key: String = ""
var _last_selected_id: String = ""
var _font: Font = null


func _ready() -> void:
	_font = ThemeDB.fallback_font
	if get_viewport() != null:
		get_viewport().size_changed.connect(queue_redraw)


func apply_debug_state(
	snapshot: AiDebugSnapshotData,
	pitch_view: PitchView,
	layers: Dictionary,
	selected_player_id: String,
	home_club_id: String = "",
	home_color: Color = UiTokens.ACCENT_GOLD,
	away_color: Color = UiTokens.TEXT_PRIMARY
) -> void:
	_snapshot = snapshot
	_pitch_view = pitch_view
	_layers = layers.duplicate()
	_selected_player_id = selected_player_id
	if not home_club_id.is_empty():
		_home_club_id = home_club_id
	_home_color = home_color
	_away_color = away_color

	if _snapshot == null or _pitch_view == null:
		visible = false
		_last_ai_tick_index = -1
		return

	visible = true
	var layers_key: String = (
		"%s:%s:%s:%s"
		% [
			str(bool(_layers.get("states", true))),
			str(bool(_layers.get("cones", true))),
			str(bool(_layers.get("lanes", true))),
			str(bool(_layers.get("tactics", true))),
		]
	)
	if (
		_snapshot.ai_tick_index != _last_ai_tick_index
		or layers_key != _last_layers_key
		or _selected_player_id != _last_selected_id
	):
		_last_ai_tick_index = _snapshot.ai_tick_index
		_last_layers_key = layers_key
		_last_selected_id = _selected_player_id
		queue_redraw()


func clear_overlay() -> void:
	_snapshot = null
	_last_ai_tick_index = -1
	visible = false
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _pitch_view == null or _snapshot == null:
		return
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.pressed:
			var local_pos: Vector2 = _pitch_view.to_local(mouse_event.position)
			var hit_id: String = _pitch_view.pick_player_id_at(local_pos)
			if not hit_id.is_empty():
				player_selected.emit(hit_id)
				get_viewport().set_input_as_handled()
			else:
				player_selected.emit("")


func _draw() -> void:
	if _snapshot == null or _pitch_view == null:
		return
	var rect: Rect2 = _pitch_view.pitch_rect()
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return

	var player_positions: Dictionary = {}
	var selected_player: PlayerAiDebugData = null
	for p: PlayerAiDebugData in _snapshot.players:
		if p == null:
			continue
		player_positions[p.player_id] = p.position
		if p.player_id == _selected_player_id:
			selected_player = p

	if bool(_layers.get("tactics", true)):
		_draw_tactics(player_positions)
	if bool(_layers.get("cones", true)) and selected_player != null:
		_draw_cone(selected_player)
	if bool(_layers.get("lanes", true)):
		_draw_lanes(selected_player, player_positions)
	if bool(_layers.get("states", true)):
		_draw_states(player_positions)


func _draw_states(player_positions: Dictionary) -> void:
	for p: PlayerAiDebugData in _snapshot.players:
		if p == null:
			continue
		var origin: Vector2 = _pitch_view.meter_to_local(p.position)
		var is_selected: bool = p.player_id == _selected_player_id
		var team_color: Color = _team_color(p.team_id)

		if p.target_position != Vector2.ZERO:
			var target: Vector2 = _pitch_view.meter_to_local(p.target_position)
			if origin.distance_to(target) > 4.0:
				var line_color: Color = Color(team_color, 0.72 if is_selected else 0.35)
				draw_line(origin, target, line_color, 2.0 if is_selected else 1.2)
				draw_circle(target, 3.0 if is_selected else 2.0, line_color)

		if is_selected:
			draw_arc(origin, 16.0, 0.0, TAU, 24, UiTokens.ACCENT_GOLD, 2.2, true)

		var badge_text: String = p.intent if not p.intent.is_empty() else p.fsm_state
		if badge_text.is_empty():
			continue
		if p.stagger_ticks > 0:
			badge_text = "%s!" % badge_text
		var label_pos: Vector2 = origin + Vector2(-20.0, -14.0)
		var bg_rect: Rect2 = Rect2(
			label_pos + Vector2(-2.0, -BADGE_FONT_SIZE),
			Vector2(float(badge_text.length()) * 6.0 + 4.0, float(BADGE_FONT_SIZE) + 4.0)
		)
		draw_rect(bg_rect, Color(UiTokens.BG_CANVAS, 0.78))
		if _font != null:
			draw_string(
				_font,
				label_pos,
				badge_text,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				BADGE_FONT_SIZE,
				UiTokens.ACCENT_GOLD if is_selected else UiTokens.TEXT_PRIMARY
			)
		if not p.pass_target_id.is_empty() and player_positions.has(p.pass_target_id):
			var pass_pos: Vector2 = _pitch_view.meter_to_local(player_positions[p.pass_target_id])
			draw_line(origin, pass_pos, Color(UiTokens.ACCENT_GOLD, 0.45), 1.0)


func _draw_cone(player: PlayerAiDebugData) -> void:
	var origin: Vector2 = _pitch_view.meter_to_local(player.position)
	var px_per_m: float = _px_per_meter()
	var awareness_px: float = player.awareness_radius_m * px_per_m
	var range_px: float = player.vision_range_m * px_per_m
	var facing: Vector2 = (
		player.facing_dir.normalized() if player.facing_dir.length_squared() > 0.001 else Vector2.UP
	)
	var base_angle: float = facing.angle()
	var half_rad: float = deg_to_rad(player.vision_cone_half_deg)
	var team_color: Color = _team_color(player.team_id)

	# 360 degree awareness bubble.
	draw_circle(origin, awareness_px, Color(team_color, 0.10))
	draw_arc(origin, awareness_px, 0.0, TAU, 32, Color(team_color, 0.35), 1.2, true)

	# Forward vision cone polygon.
	var points: PackedVector2Array = PackedVector2Array()
	points.append(origin)
	for i: int in range(CONE_SEGMENTS + 1):
		var t: float = float(i) / float(CONE_SEGMENTS)
		var angle: float = base_angle - half_rad + (half_rad * 2.0 * t)
		points.append(origin + Vector2.from_angle(angle) * range_px)
	draw_colored_polygon(points, Color(team_color, 0.14))
	draw_polyline(points, Color(team_color, 0.45), 1.2)
	if points.size() > 2:
		draw_line(points[points.size() - 1], origin, Color(team_color, 0.45), 1.2)


func _draw_lanes(selected_player: PlayerAiDebugData, player_positions: Dictionary) -> void:
	var targets: Array[PlayerAiDebugData] = []
	if selected_player != null:
		targets.append(selected_player)
	else:
		for p: PlayerAiDebugData in _snapshot.players:
			if p != null and not p.candidate_passes.is_empty():
				targets.append(p)

	for p: PlayerAiDebugData in targets:
		var origin: Vector2 = _pitch_view.meter_to_local(p.position)
		for candidate: Dictionary in p.candidate_passes:
			var target_id: String = str(candidate.get("target_player_id", ""))
			var pos_value: Variant = candidate.get("target_pos", Vector2.ZERO)
			var target_m: Vector2 = (
				pos_value
				if pos_value is Vector2
				else (player_positions.get(target_id, p.position) as Vector2)
			)
			var target: Vector2 = _pitch_view.meter_to_local(target_m)
			var danger: int = int(candidate.get("lane_danger", 0))
			var chosen: bool = target_id == p.pass_target_id and not target_id.is_empty()
			var lane_color: Color = _lane_color(danger)
			var alpha: float = 0.92 if chosen else 0.50
			var width: float = 2.6 if chosen else 1.4
			draw_line(origin, target, Color(lane_color, alpha), width)
			if chosen:
				_draw_arrow_head(origin, target, Color(lane_color, 0.95))


func _draw_tactics(player_positions: Dictionary) -> void:
	var rect: Rect2 = _pitch_view.pitch_rect()
	for team: TeamTacticsDebugData in _snapshot.teams:
		if team == null or team.team_id.is_empty():
			continue
		var color: Color = _team_color(team.team_id)

		# Defensive line across the pitch.
		if team.defensive_line_y > 0.0:
			var line_y: float = _pitch_view.meter_to_local(Vector2(0.0, team.defensive_line_y)).y
			draw_line(
				Vector2(rect.position.x, line_y),
				Vector2(rect.end.x, line_y),
				Color(color, 0.55),
				1.8
			)

		# Dynamic anchors.
		for anchor_key: Variant in team.dynamic_anchors:
			var anchor_val: Variant = team.dynamic_anchors[anchor_key]
			if anchor_val is Vector2:
				var anchor_px: Vector2 = _pitch_view.meter_to_local(anchor_val as Vector2)
				draw_circle(anchor_px, 3.5, Color(color, 0.45))

		# Primary presser ring.
		if not team.primary_presser_id.is_empty() and player_positions.has(team.primary_presser_id):
			var presser_px: Vector2 = _pitch_view.meter_to_local(
				player_positions[team.primary_presser_id] as Vector2
			)
			var ring_color: Color = UiTokens.STATE_DANGER if team.pressing_trigger_active else color
			draw_arc(presser_px, 19.0, 0.0, TAU, 24, Color(ring_color, 0.85), 2.2, true)

		# Cover lines.
		for cover_id_var: Variant in team.cover_targets:
			var cover_id: String = str(cover_id_var)
			var target_var: Variant = team.cover_targets[cover_id_var]
			if player_positions.has(cover_id) and target_var is Vector2:
				var from_px: Vector2 = _pitch_view.meter_to_local(
					player_positions[cover_id] as Vector2
				)
				var to_px: Vector2 = _pitch_view.meter_to_local(target_var as Vector2)
				draw_line(from_px, to_px, Color(color, 0.45), 1.3)

		# Overlap run arrow.
		if not team.overlap_runner_id.is_empty() and player_positions.has(team.overlap_runner_id):
			var from_px: Vector2 = _pitch_view.meter_to_local(
				player_positions[team.overlap_runner_id] as Vector2
			)
			var to_px: Vector2 = _pitch_view.meter_to_local(team.overlap_target)
			draw_line(from_px, to_px, Color(color, 0.85), 2.0)
			_draw_arrow_head(from_px, to_px, Color(color, 0.9))

		# Third man run arrow.
		if (
			not team.third_man_runner_id.is_empty()
			and player_positions.has(team.third_man_runner_id)
		):
			var from_px: Vector2 = _pitch_view.meter_to_local(
				player_positions[team.third_man_runner_id] as Vector2
			)
			var to_px: Vector2 = _pitch_view.meter_to_local(team.third_man_target)
			draw_line(from_px, to_px, Color(UiTokens.ACCENT_GOLD, 0.85), 2.0)
			_draw_arrow_head(from_px, to_px, Color(UiTokens.ACCENT_GOLD, 0.9))


func _draw_arrow_head(from_px: Vector2, to_px: Vector2, color: Color) -> void:
	var dir: Vector2 = to_px - from_px
	if dir.length_squared() <= 1.0:
		return
	var norm: Vector2 = dir.normalized()
	var perp: Vector2 = Vector2(-norm.y, norm.x)
	var tip: Vector2 = to_px
	var base: Vector2 = tip - norm * ARROW_HEAD_LENGTH
	var poly: PackedVector2Array = PackedVector2Array(
		[tip, base + perp * ARROW_HEAD_HALF_WIDTH, base - perp * ARROW_HEAD_HALF_WIDTH]
	)
	draw_colored_polygon(poly, color)


func _lane_color(lane_danger: int) -> Color:
	if lane_danger <= 0:
		return UiTokens.ACCENT_GREEN
	if lane_danger == 1:
		return UiTokens.STATE_WARNING
	return UiTokens.STATE_DANGER


func _team_color(team_id: String) -> Color:
	return _home_color if team_id == _home_club_id else _away_color


func _px_per_meter() -> float:
	if _pitch_view == null:
		return 1.0
	var rect: Rect2 = _pitch_view.pitch_rect()
	if rect.size.y <= 0.0:
		return 1.0
	return rect.size.y / 105.0

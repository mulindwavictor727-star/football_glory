class_name HighlightRecorder
extends RefCounted

## In memory ring buffer recorder for goal highlight clips.
## Captures 8s pre roll (240 frames) and 2s post roll (60 frames) at 30 Hz.

signal clip_ready(clip: HighlightClipData)

const PRE_ROLL_FRAMES: int = 240
const POST_ROLL_FRAMES: int = 60
const MAX_CLIPS: int = 20

var _ring_buffer: Array[HighlightFrameData] = []
var _ring_write_index: int = 0
var _ring_count: int = 0
var _last_tick_index: int = -1

var _pending_clip: HighlightClipData = null
var _pending_score_latched: bool = false
var _post_roll_count: int = 0
var _next_clip_id: int = 1
var _clips: Array[HighlightClipData] = []


func _init() -> void:
	_ring_buffer.resize(PRE_ROLL_FRAMES)


func reset() -> void:
	for index: int in range(PRE_ROLL_FRAMES):
		_ring_buffer[index] = null
	_ring_write_index = 0
	_ring_count = 0
	_last_tick_index = -1
	_pending_clip = null
	_pending_score_latched = false
	_post_roll_count = 0
	_next_clip_id = 1
	_clips.clear()


func record_state(state: MatchStateData) -> void:
	if state == null:
		return
	if state.tick_index == _last_tick_index:
		return
	_last_tick_index = state.tick_index

	var frame: HighlightFrameData = HighlightFrameData.from_match_state(state)
	_push_ring_frame(frame)

	if _pending_clip != null:
		if not _pending_score_latched and frame.tick_index >= _pending_clip.trigger_tick_index:
			_pending_clip.home_score = frame.home_score
			_pending_clip.away_score = frame.away_score
			_pending_score_latched = true
		_pending_clip.frames.append(frame)
		_post_roll_count += 1
		if _post_roll_count >= POST_ROLL_FRAMES:
			_seal_pending_clip()


func on_match_event(
	event: MatchEventData, config: MatchConfigData = null, state: MatchStateData = null
) -> void:
	if event == null:
		return
	if event.event_type == "goal":
		if _pending_clip != null:
			_seal_pending_clip()
		_start_goal_clip(event, config, state)
	elif event.event_type in ["half_time", "full_time"]:
		if _pending_clip != null:
			_seal_pending_clip()


func get_clips() -> Array[HighlightClipData]:
	var copy: Array[HighlightClipData] = []
	for clip: HighlightClipData in _clips:
		copy.append(clip)
	return copy


func get_clip_count() -> int:
	return _clips.size()


func is_capturing_post_roll() -> bool:
	return _pending_clip != null


func _start_goal_clip(
	event: MatchEventData, config: MatchConfigData, state: MatchStateData
) -> void:
	var clip: HighlightClipData = HighlightClipData.new()
	clip.clip_id = _next_clip_id
	_next_clip_id += 1
	clip.event_type = "goal"
	clip.team_id = event.team_id
	clip.scorer_player_id = event.primary_player_id
	clip.scorer_name = _resolve_scorer_name(event.primary_player_id, config)
	clip.half_number = event.half
	clip.match_minute = event.match_minute
	clip.trigger_tick_index = event.tick_index
	if state != null:
		clip.home_score = state.home_score
		clip.away_score = state.away_score
		_pending_score_latched = true
	else:
		_pending_score_latched = false
	clip.frames = _snapshot_ring_chronological()
	_pending_clip = clip
	_post_roll_count = 0


func _seal_pending_clip() -> void:
	if _pending_clip == null:
		return
	var sealed: HighlightClipData = _pending_clip
	_pending_clip = null
	_pending_score_latched = false
	_post_roll_count = 0
	if not sealed.frames.is_empty() and sealed.home_score == 0 and sealed.away_score == 0:
		var last_frame: HighlightFrameData = sealed.frames[sealed.frames.size() - 1]
		sealed.home_score = last_frame.home_score
		sealed.away_score = last_frame.away_score
	_clips.append(sealed)
	if _clips.size() > MAX_CLIPS:
		_clips.remove_at(0)
	clip_ready.emit(sealed)


func _push_ring_frame(frame: HighlightFrameData) -> void:
	_ring_buffer[_ring_write_index] = frame
	_ring_write_index = (_ring_write_index + 1) % PRE_ROLL_FRAMES
	if _ring_count < PRE_ROLL_FRAMES:
		_ring_count += 1


func _snapshot_ring_chronological() -> Array[HighlightFrameData]:
	var snapshot: Array[HighlightFrameData] = []
	if _ring_count == 0:
		return snapshot
	var start_index: int = (_ring_write_index - _ring_count + PRE_ROLL_FRAMES) % PRE_ROLL_FRAMES
	for offset: int in range(_ring_count):
		var buffer_index: int = (start_index + offset) % PRE_ROLL_FRAMES
		var frame: HighlightFrameData = _ring_buffer[buffer_index]
		if frame != null:
			snapshot.append(frame)
	return snapshot


func _resolve_scorer_name(player_id: String, config: MatchConfigData) -> String:
	if config != null and not player_id.is_empty():
		for player: PlayerData in config.home_club.players:
			if player.id == player_id:
				return player.name
		for player: PlayerData in config.away_club.players:
			if player.id == player_id:
				return player.name
	if not player_id.is_empty():
		return player_id
	return "Goal"

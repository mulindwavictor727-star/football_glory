class_name MatchAudioController
extends Node

## Presentation side audio controller driven purely by MatchRunner signals
## and MatchStateData snapshots. Keeps src/sim/ and src/data/ strictly headless.

const WHISTLE_PATH: String = "res://Assets/sounds/freesound_community-metal-whistle-6121.mp3"
const KICK_PATH: String = "res://Assets/sounds/freesound_community-soccer-ball-kick-37625.mp3"
const CROWD_PATH: String = "res://Assets/sounds/freesound_community-football-crowd-3-69245.mp3"
const CHEER_PATH: String = "res://Assets/sounds/u_xg7ssi08yr-crowd-cheering-379666.mp3"

const WHISTLE_DB: float = -4.0
const KICK_DB: float = -6.0
const CROWD_DB: float = -14.0
const CHEER_DB: float = -3.0
const REPLAY_CROWD_OFFSET_DB: float = -6.0
const SILENT_DB: float = -80.0
const KICK_COOLDOWN_TICKS: int = 2
const HIGH_SPEED_KICK_MUTE_THRESHOLD: float = 2.0

var _settings: AudioSettingsData = AudioSettingsData.new()
var _whistle_player: AudioStreamPlayer = null
var _kick_player: AudioStreamPlayer = null
var _crowd_player: AudioStreamPlayer = null
var _cheer_player: AudioStreamPlayer = null
var _streams_loaded: Dictionary = {
	"whistle": false,
	"kick": false,
	"crowd": false,
	"cheer": false,
}
var _cue_counts: Dictionary = {
	"whistle": 0,
	"kick": 0,
	"cheer": 0,
}

var _prev_kick_cooldown_ticks: int = 0
var _last_kick_trigger_tick: int = -100
var _prev_player_kicking: Dictionary = {}
var _replay_cheer_played: bool = false
var _crowd_active: bool = false
var _crowd_target_db: float = SILENT_DB
var _players_ready: bool = false


func _ready() -> void:
	_ensure_players()


func configure(settings: AudioSettingsData) -> void:
	_settings = AudioSettingsData.new() if settings == null else settings
	_apply_all_mixes()


func get_settings() -> AudioSettingsData:
	return _settings


func reset_match() -> void:
	_prev_kick_cooldown_ticks = 0
	_last_kick_trigger_tick = -100
	_prev_player_kicking.clear()
	_replay_cheer_played = false
	_crowd_active = false
	_crowd_target_db = SILENT_DB
	if _players_ready:
		_stop_player(_crowd_player)
		_stop_player(_cheer_player)
		_stop_player(_kick_player)


func begin_replay_clip() -> void:
	_prev_kick_cooldown_ticks = 0
	_last_kick_trigger_tick = -100
	_prev_player_kicking.clear()
	_replay_cheer_played = false


func trigger_replay_cheer() -> void:
	if _replay_cheer_played:
		return
	_replay_cheer_played = true
	_play_cue("cheer", _cheer_player, CHEER_DB)


func on_match_event(event: MatchEventData, is_replay: bool = false) -> void:
	if event == null:
		return
	var event_type: String = event.event_type
	if event_type in ["kickoff", "half_time", "full_time", "throw_in", "corner", "goal_kick"]:
		if not is_replay:
			_play_cue("whistle", _whistle_player, WHISTLE_DB)
		if event_type in ["half_time", "full_time"] and not is_replay:
			_crowd_active = false
			_apply_crowd_mix()
	elif event_type == "goal":
		if not is_replay:
			_play_cue("cheer", _cheer_player, CHEER_DB)


func on_state_updated(
	state: MatchStateData, speed_multiplier: float, is_paused: bool, is_replay: bool = false
) -> void:
	if state == null:
		return
	var phase_idle: bool = state.phase in ["half_time", "full_time", "pre_kickoff"]
	var should_crowd_play: bool = (
		not is_paused and speed_multiplier > 0.0 and (is_replay or not phase_idle)
	)
	_crowd_active = should_crowd_play
	var base_crowd_db: float = CROWD_DB + (REPLAY_CROWD_OFFSET_DB if is_replay else 0.0)
	_crowd_target_db = _effective_db(base_crowd_db) if should_crowd_play else SILENT_DB
	_apply_crowd_mix()

	if state.tick_index < _last_kick_trigger_tick:
		_last_kick_trigger_tick = -100
		_prev_kick_cooldown_ticks = 0
		_prev_player_kicking.clear()

	var current_cooldown: int = state.ball.kick_cooldown_ticks if state.ball != null else 0
	var kick_detected: bool = current_cooldown > _prev_kick_cooldown_ticks
	_prev_kick_cooldown_ticks = current_cooldown

	var current_kicking: Dictionary = {}
	for player: PlayerMatchData in state.players:
		if player == null:
			continue
		if player.state == "kick":
			current_kicking[player.player_id] = true
			if not bool(_prev_player_kicking.get(player.player_id, false)):
				kick_detected = true
	_prev_player_kicking = current_kicking

	var speed_blocks_kicks: bool = (
		not is_replay and speed_multiplier > HIGH_SPEED_KICK_MUTE_THRESHOLD
	)
	var can_play_kick: bool = (
		kick_detected
		and not is_paused
		and speed_multiplier > 0.0
		and not speed_blocks_kicks
		and (is_replay or not phase_idle)
		and (state.tick_index - _last_kick_trigger_tick >= KICK_COOLDOWN_TICKS)
	)
	if can_play_kick:
		_last_kick_trigger_tick = state.tick_index
		_play_cue("kick", _kick_player, KICK_DB)


func get_cue_play_count(cue_name: String) -> int:
	return int(_cue_counts.get(cue_name, 0))


func is_crowd_active() -> bool:
	return _crowd_active


func get_crowd_target_db() -> float:
	return _crowd_target_db


func is_stream_loaded(cue_name: String) -> bool:
	return bool(_streams_loaded.get(cue_name, false))


func _ensure_players() -> void:
	if _players_ready:
		return
	_players_ready = true
	_whistle_player = _create_player("WhistlePlayer", WHISTLE_PATH, "whistle", false)
	_kick_player = _create_player("KickPlayer", KICK_PATH, "kick", false)
	_crowd_player = _create_player("CrowdPlayer", CROWD_PATH, "crowd", true)
	_cheer_player = _create_player("CheerPlayer", CHEER_PATH, "cheer", false)
	_apply_all_mixes()


func _create_player(
	node_name: String, path: String, cue_key: String, enable_loop: bool
) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.name = node_name
	add_child(player)
	if ResourceLoader.exists(path):
		var resource: Resource = ResourceLoader.load(path)
		if resource is AudioStream:
			var stream: AudioStream = resource as AudioStream
			if enable_loop and stream is AudioStreamMP3:
				var mp3: AudioStreamMP3 = stream as AudioStreamMP3
				mp3.loop = true
			player.stream = stream
			_streams_loaded[cue_key] = true
			return player
	_streams_loaded[cue_key] = false
	push_warning("MatchAudioController could not load audio stream: %s" % path)
	return player


func _play_cue(cue_key: String, player: AudioStreamPlayer, base_db: float) -> void:
	_cue_counts[cue_key] = int(_cue_counts.get(cue_key, 0)) + 1
	if not _players_ready or player == null or player.stream == null:
		return
	if _settings.muted or _settings.master_volume <= 0.0001:
		return
	player.volume_db = _effective_db(base_db)
	player.play()


func _apply_all_mixes() -> void:
	_apply_crowd_mix()
	_apply_cue_mix(_whistle_player, WHISTLE_DB)
	_apply_cue_mix(_kick_player, KICK_DB)
	_apply_cue_mix(_cheer_player, CHEER_DB)


func _apply_cue_mix(player: AudioStreamPlayer, base_db: float) -> void:
	if not _players_ready or player == null or player.stream == null:
		return
	player.volume_db = _effective_db(base_db)


func _apply_crowd_mix() -> void:
	if not _players_ready or _crowd_player == null or _crowd_player.stream == null:
		return
	if not _crowd_active or _settings.muted or _settings.master_volume <= 0.0001:
		_crowd_player.stream_paused = true
		return
	_crowd_player.volume_db = _crowd_target_db
	if not _crowd_player.playing:
		_crowd_player.play()
	_crowd_player.stream_paused = false


func _effective_db(base_db: float) -> float:
	if _settings.muted or _settings.master_volume <= 0.0001:
		return SILENT_DB
	return base_db + linear_to_db(clampf(_settings.master_volume, 0.0, 1.0))


func _stop_player(player: AudioStreamPlayer) -> void:
	if player != null and player.playing:
		player.stop()

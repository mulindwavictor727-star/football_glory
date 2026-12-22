extends GutTest

## GUT coverage for match audio, audio settings persistence, highlight recording,
## and MatchScreen replay controls (spec 0011).

const TEST_ROOT_PREFIX: String = "user://test_audio_highlights_"
const MATCH_SCREEN_SCENE: PackedScene = preload("res://scenes/match_screen.tscn")


func _make_temp_repo() -> SaveRepository:
	var root: String = "%s%d" % [TEST_ROOT_PREFIX, Time.get_ticks_usec()]
	var repo: SaveRepository = SaveRepository.new()
	repo.init(root)
	return repo


func _cleanup_dir(path: String) -> void:
	var dir: DirAccess = DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while not entry.is_empty():
		if entry != "." and entry != "..":
			var full: String = path.path_join(entry)
			if dir.current_is_dir():
				_cleanup_dir(full)
			else:
				DirAccess.remove_absolute(full)
		entry = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(path)


func _make_state(
	tick: int, phase: String = "first_half", home_score: int = 0, away_score: int = 0
) -> MatchStateData:
	var state: MatchStateData = MatchStateData.new()
	state.match_id = "test_match"
	state.tick_index = tick
	state.half_number = 1 if phase != "second_half" else 2
	state.clock_seconds = float(tick) / 30.0
	state.home_score = home_score
	state.away_score = away_score
	state.phase = phase
	var ball: BallSnapshotData = BallSnapshotData.new()
	ball.position = Vector2(float(tick) * 0.5, float(tick) * 0.25)
	ball.velocity = Vector2(10.0, -5.0)
	ball.owner_player_id = "p_0"
	ball.kick_cooldown_ticks = 0
	state.ball = ball
	for i: int in range(22):
		var player: PlayerMatchData = PlayerMatchData.new()
		player.player_id = "p_%d" % i
		player.team_id = "home" if i < 11 else "away"
		player.position = Vector2(float(i * 4), float(tick % 50))
		player.facing_dir = Vector2.RIGHT if i < 11 else Vector2.LEFT
		player.shirt_number = (i % 11) + 1
		player.role_group = "GK" if (i % 11) == 0 else "MID"
		player.state = "recover"
		player.stamina = 95.0 - float(i) * 0.5
		state.players.append(player)
	return state


func _make_event(
	event_type: String, tick: int, scorer_id: String = "p_9", minute: int = 12
) -> MatchEventData:
	var event: MatchEventData = MatchEventData.new()
	event.event_type = event_type
	event.tick_index = tick
	event.half = 1
	event.match_minute = minute
	event.team_id = "home"
	event.primary_player_id = scorer_id
	return event


# covers: AC-1
func test_audio_settings_data_round_trip_and_clamping() -> void:
	var settings: AudioSettingsData = AudioSettingsData.new()
	settings.master_volume = 1.6
	settings.muted = true
	var dict: Dictionary = settings.to_dict()
	assert_eq(int(dict["schema_version"]), 1)
	assert_almost_eq(float(dict["master_volume"]), 1.0, 0.0001)
	assert_true(bool(dict["muted"]))

	var restored: AudioSettingsData = AudioSettingsData.new().from_dict(
		{"schema_version": 1, "master_volume": -0.4, "muted": false}
	)
	assert_almost_eq(restored.master_volume, 0.0, 0.0001)
	assert_false(restored.muted)

	var non_finite: AudioSettingsData = AudioSettingsData.new().from_dict(
		{"schema_version": 1, "master_volume": NAN, "muted": true}
	)
	assert_almost_eq(non_finite.master_volume, 0.8, 0.0001)
	assert_true(non_finite.muted)


# covers: AC-1
func test_highlight_frame_to_match_state_preserves_ball_and_players() -> void:
	var original: MatchStateData = _make_state(120, "first_half", 2, 1)
	original.ball.kick_cooldown_ticks = 4
	var frame: HighlightFrameData = HighlightFrameData.from_match_state(original)
	var rebuilt: MatchStateData = frame.to_match_state_data("replay_id")

	assert_eq(rebuilt.match_id, "replay_id")
	assert_eq(rebuilt.tick_index, 120)
	assert_eq(rebuilt.home_score, 2)
	assert_eq(rebuilt.away_score, 1)
	assert_eq(rebuilt.ball.position, original.ball.position)
	assert_eq(rebuilt.ball.velocity, original.ball.velocity)
	assert_eq(rebuilt.ball.kick_cooldown_ticks, 4)
	assert_eq(rebuilt.players.size(), 22)
	assert_eq(rebuilt.players[5].position, original.players[5].position)
	assert_eq(rebuilt.players[5].shirt_number, original.players[5].shirt_number)
	assert_eq(rebuilt.players[5].facing_dir, original.players[5].facing_dir)


# covers: AC-2
func test_save_repository_audio_settings_validation_and_corrupt_fallback() -> void:
	var repo: SaveRepository = _make_temp_repo()

	assert_false(repo.save_audio_settings(null).ok)
	var bad_schema: AudioSettingsData = AudioSettingsData.new()
	bad_schema.schema_version = 99
	assert_false(repo.save_audio_settings(bad_schema).ok)

	var bad_range: AudioSettingsData = AudioSettingsData.new()
	bad_range.master_volume = 1.5
	assert_false(repo.save_audio_settings(bad_range).ok)

	var bad_nan: AudioSettingsData = AudioSettingsData.new()
	bad_nan.master_volume = NAN
	assert_false(repo.save_audio_settings(bad_nan).ok)

	var valid: AudioSettingsData = AudioSettingsData.new()
	valid.master_volume = 0.35
	valid.muted = true
	var save_result: SaveResultData = repo.save_audio_settings(valid)
	assert_true(save_result.ok)

	var loaded: AudioSettingsData = repo.load_audio_settings()
	assert_almost_eq(loaded.master_volume, 0.35, 0.0001)
	assert_true(loaded.muted)

	var corrupt_file: FileAccess = FileAccess.open(
		repo.root_dir.path_join("settings").path_join("audio_settings.json"), FileAccess.WRITE
	)
	corrupt_file.store_string("{not valid json")
	corrupt_file.close()
	var fallback: AudioSettingsData = repo.load_audio_settings()
	assert_almost_eq(fallback.master_volume, 0.8, 0.0001)
	assert_false(fallback.muted)

	_cleanup_dir(repo.root_dir)


# covers: AC-6
func test_highlight_recorder_window_duplicate_guard_and_cap() -> void:
	var recorder: HighlightRecorder = HighlightRecorder.new()
	var emitted: Array[HighlightClipData] = []
	recorder.clip_ready.connect(func(clip: HighlightClipData) -> void: emitted.append(clip))

	for tick: int in range(260):
		recorder.record_state(_make_state(tick))
	# Duplicate tick should be ignored.
	recorder.record_state(_make_state(259))

	recorder.on_match_event(_make_event("goal", 260, "p_9", 23), null, null)
	assert_true(recorder.is_capturing_post_roll())

	for tick: int in range(260, 320):
		recorder.record_state(_make_state(tick, "goal_scored", 1, 0))

	assert_false(recorder.is_capturing_post_roll())
	assert_eq(emitted.size(), 1)
	var clip: HighlightClipData = emitted[0]
	assert_eq(
		clip.frames.size(), HighlightRecorder.PRE_ROLL_FRAMES + HighlightRecorder.POST_ROLL_FRAMES
	)
	assert_eq(clip.home_score, 1)
	assert_eq(clip.away_score, 0)
	assert_eq(clip.match_minute, 23)

	# Overlapping goal seals prior clip immediately.
	recorder.on_match_event(
		_make_event("goal", 321, "p_10", 30), null, _make_state(321, "goal_scored", 2, 0)
	)
	recorder.on_match_event(
		_make_event("goal", 325, "p_11", 31), null, _make_state(325, "goal_scored", 2, 1)
	)
	assert_eq(emitted.size(), 2)
	assert_true(recorder.is_capturing_post_roll())

	# Half time flushes pending clip immediately.
	recorder.on_match_event(_make_event("half_time", 326, "", 45))
	assert_false(recorder.is_capturing_post_roll())
	assert_eq(emitted.size(), 3)

	# 20-clip cap drops oldest.
	for i: int in range(25):
		recorder.on_match_event(_make_event("goal", 400 + i, "p_9", i), null, _make_state(400 + i))
		recorder.on_match_event(_make_event("half_time", 400 + i, "", i))
	assert_eq(recorder.get_clip_count(), HighlightRecorder.MAX_CLIPS)

	recorder.reset()
	assert_eq(recorder.get_clip_count(), 0)
	assert_false(recorder.is_capturing_post_roll())


# covers: AC-3, AC-4, AC-5
func test_match_audio_controller_streams_and_gating() -> void:
	var controller: MatchAudioController = add_child_autofree(MatchAudioController.new())
	assert_true(controller.is_stream_loaded("whistle"))
	assert_true(controller.is_stream_loaded("kick"))
	assert_true(controller.is_stream_loaded("crowd"))
	assert_true(controller.is_stream_loaded("cheer"))

	var settings: AudioSettingsData = AudioSettingsData.new()
	settings.master_volume = 1.0
	settings.muted = false
	controller.configure(settings)

	# Kickoff whistle + crowd active during live play.
	controller.on_match_event(_make_event("kickoff", 1), false)
	assert_eq(controller.get_cue_play_count("whistle"), 1)

	var state: MatchStateData = _make_state(10, "first_half")
	state.ball.kick_cooldown_ticks = 5
	controller.on_state_updated(state, 1.0, false, false)
	assert_true(controller.is_crowd_active())
	assert_almost_eq(controller.get_crowd_target_db(), MatchAudioController.CROWD_DB, 0.01)
	assert_eq(controller.get_cue_play_count("kick"), 1)

	# Cooldown dedup: kick within 1 tick does not retrigger.
	var next_tick: MatchStateData = _make_state(11, "first_half")
	next_tick.ball.kick_cooldown_ticks = 6
	controller.on_state_updated(next_tick, 1.0, false, false)
	assert_eq(controller.get_cue_play_count("kick"), 1)

	# Speed > 2.0 mutes kicks while whistle/cheer remain audible.
	var fast_tick: MatchStateData = _make_state(20, "first_half")
	fast_tick.ball.kick_cooldown_ticks = 8
	controller.on_state_updated(fast_tick, 3.0, false, false)
	assert_eq(controller.get_cue_play_count("kick"), 1)
	controller.on_match_event(_make_event("goal", 20), false)
	assert_eq(controller.get_cue_play_count("cheer"), 1)

	# Pause silences crowd and blocks live kicks.
	var paused_tick: MatchStateData = _make_state(25, "first_half")
	paused_tick.ball.kick_cooldown_ticks = 10
	controller.on_state_updated(paused_tick, 0.0, true, false)
	assert_false(controller.is_crowd_active())
	assert_eq(controller.get_cue_play_count("kick"), 1)

	# Replay mix: softer crowd (-6 dB), whistles suppressed, one-shot cheer.
	controller.begin_replay_clip()
	controller.on_match_event(_make_event("kickoff", 1), true)
	assert_eq(controller.get_cue_play_count("whistle"), 1)
	controller.on_state_updated(state, 1.0, false, true)
	assert_almost_eq(
		controller.get_crowd_target_db(),
		MatchAudioController.CROWD_DB + MatchAudioController.REPLAY_CROWD_OFFSET_DB,
		0.01
	)
	controller.trigger_replay_cheer()
	controller.trigger_replay_cheer()
	assert_eq(controller.get_cue_play_count("cheer"), 2)


# covers: AC-7, AC-8
func test_match_screen_replay_controls_and_drawer_handoff() -> void:
	var match_screen: MatchScreen = MATCH_SCREEN_SCENE.instantiate()
	match_screen.save_root_dir = "%s%d_screen" % [TEST_ROOT_PREFIX, Time.get_ticks_usec()]
	add_child_autofree(match_screen)

	var clip: HighlightClipData = HighlightClipData.new()
	clip.clip_id = 1
	clip.scorer_name = "Test Striker"
	clip.match_minute = 42
	clip.home_score = 1
	clip.away_score = 0
	clip.trigger_tick_index = 5
	for i: int in range(10):
		clip.frames.append(HighlightFrameData.from_match_state(_make_state(i, "first_half", 1, 0)))

	match_screen._set_speed_index(2)
	match_screen._start_replay(clip, false)
	assert_true(match_screen._replaying)
	assert_eq(match_screen._pre_replay_speed_index, 2)
	assert_true(match_screen._replay_banner_wrap.visible)
	assert_true(match_screen._replay_transport_wrap.visible)

	# Space toggles replay pause.
	var space_event: InputEventAction = InputEventAction.new()
	space_event.action = "match_toggle_pause"
	space_event.pressed = true
	match_screen._unhandled_input(space_event)
	assert_true(match_screen._replay_paused)

	# Esc exits replay and restores pre-replay speed index.
	var esc_event: InputEventAction = InputEventAction.new()
	esc_event.action = "ui_back_menu"
	esc_event.pressed = true
	match_screen._unhandled_input(esc_event)
	assert_false(match_screen._replaying)
	assert_eq(match_screen._current_speed_index, 2)

	# Opening MatchDrawer during replay cancels replay and transfers speed index.
	match_screen._start_replay(clip, true)
	match_screen._open_drawer("stats")
	assert_false(match_screen._replaying)
	assert_true(match_screen._drawer_open)
	assert_eq(match_screen._pre_drawer_speed_index, 2)
	match_screen._close_drawer()
	assert_eq(match_screen._current_speed_index, 2)

	_cleanup_dir(match_screen.save_root_dir)


# covers: AC-2
func test_save_repository_audio_settings_missing_and_bad_types() -> void:
	var repo: SaveRepository = _make_temp_repo()

	var missing_defaults: AudioSettingsData = repo.load_audio_settings()
	assert_almost_eq(missing_defaults.master_volume, 0.8, 0.0001)
	assert_false(missing_defaults.muted)

	var path: String = repo.root_dir.path_join("settings").path_join("audio_settings.json")
	var bad_muted: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	bad_muted.store_string('{"schema_version": 1, "master_volume": 0.4, "muted": "yes"}')
	bad_muted.close()
	var fallback_muted: AudioSettingsData = repo.load_audio_settings()
	assert_almost_eq(fallback_muted.master_volume, 0.8, 0.0001)
	assert_false(fallback_muted.muted)

	var bad_version: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	bad_version.store_string('{"schema_version": 2, "master_volume": 0.2, "muted": true}')
	bad_version.close()
	var fallback_version: AudioSettingsData = repo.load_audio_settings()
	assert_almost_eq(fallback_version.master_volume, 0.8, 0.0001)
	assert_false(fallback_version.muted)

	var unclamped: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	unclamped.store_string('{"schema_version": 1, "master_volume": 1.5, "muted": true}')
	unclamped.close()
	var clamped: AudioSettingsData = repo.load_audio_settings()
	assert_almost_eq(clamped.master_volume, 1.0, 0.0001)
	assert_true(clamped.muted)

	_cleanup_dir(repo.root_dir)


# covers: AC-4, AC-5
func test_match_audio_controller_restarts_player_kick_edge_and_volume() -> void:
	var controller: MatchAudioController = add_child_autofree(MatchAudioController.new())
	var half_vol: AudioSettingsData = AudioSettingsData.new()
	half_vol.master_volume = 0.5
	half_vol.muted = false
	controller.configure(half_vol)

	var active_state: MatchStateData = _make_state(10, "first_half")
	controller.on_state_updated(active_state, 1.0, false, false)
	assert_almost_eq(
		controller.get_crowd_target_db(), MatchAudioController.CROWD_DB + linear_to_db(0.5), 0.01
	)

	# Restart events all trigger whistle; half_time/full_time silence crowd.
	for event_type: String in ["throw_in", "corner", "goal_kick", "half_time", "full_time"]:
		controller.on_match_event(_make_event(event_type, 12), false)
	assert_eq(controller.get_cue_play_count("whistle"), 5)
	assert_false(controller.is_crowd_active())

	# Player entering kick state triggers kick cue even without cooldown tick rise.
	var kick_state: MatchStateData = _make_state(20, "first_half")
	kick_state.players[3].state = "kick"
	controller.on_state_updated(kick_state, 1.0, false, false)
	assert_eq(controller.get_cue_play_count("kick"), 1)

	# Muting drives crowd target db to SILENT_DB.
	var muted: AudioSettingsData = AudioSettingsData.new()
	muted.master_volume = 0.8
	muted.muted = true
	controller.configure(muted)
	controller.on_state_updated(_make_state(25, "first_half"), 1.0, false, false)
	assert_almost_eq(controller.get_crowd_target_db(), MatchAudioController.SILENT_DB, 0.01)


# covers: AC-6
func test_highlight_recorder_scorer_resolution_and_chronological_cap() -> void:
	var recorder: HighlightRecorder = HighlightRecorder.new()
	var config: MatchConfigData = MatchConfigData.new()
	var home_club: ClubData = ClubData.new()
	var known_player: PlayerData = PlayerData.new()
	known_player.id = "home_striker_9"
	known_player.name = "Alex Striker"
	home_club.players.append(known_player)
	config.home_club = home_club
	config.away_club = ClubData.new()

	recorder.record_state(_make_state(10, "first_half"))
	recorder.on_match_event(
		_make_event("goal", 10, known_player.id, 15), config, _make_state(10, "goal_scored", 1, 0)
	)
	recorder.on_match_event(_make_event("full_time", 12, "", 90))
	assert_eq(recorder.get_clip_count(), 1)
	assert_eq(recorder.get_clips()[0].scorer_name, known_player.name)

	recorder.on_match_event(_make_event("goal", 20, "unknown_id", 25), config, null)
	recorder.on_match_event(_make_event("full_time", 21, "", 90))
	assert_eq(recorder.get_clips()[1].scorer_name, "unknown_id")

	recorder.on_match_event(_make_event("goal", 30, "", 35), config, null)
	recorder.on_match_event(_make_event("full_time", 31, "", 90))
	assert_eq(recorder.get_clips()[2].scorer_name, "Goal")

	for i: int in range(25):
		recorder.on_match_event(_make_event("goal", 100 + i, "", i), null, _make_state(100 + i))
		recorder.on_match_event(_make_event("full_time", 100 + i, "", 90))
	var clips: Array[HighlightClipData] = recorder.get_clips()
	assert_eq(clips.size(), HighlightRecorder.MAX_CLIPS)
	assert_eq(clips[0].clip_id, 9)
	assert_eq(clips[clips.size() - 1].clip_id, 28)


# covers: AC-7, AC-8
func test_match_screen_replay_speed_guards_and_audio_persistence() -> void:
	var match_screen: MatchScreen = MATCH_SCREEN_SCENE.instantiate()
	var temp_root: String = "%s%d_persist" % [TEST_ROOT_PREFIX, Time.get_ticks_usec()]
	match_screen.save_root_dir = temp_root
	add_child_autofree(match_screen)

	# Mute toggle and volume drag-end persist via SaveRepository.
	match_screen._on_mute_toggled()
	assert_true(match_screen._audio_settings.muted)
	assert_eq(match_screen._mute_button.text, "Unmute")
	match_screen._volume_slider.value = 0.45
	match_screen._on_volume_drag_ended(true)
	var repo: SaveRepository = SaveRepository.new()
	repo.init(temp_root)
	var saved: AudioSettingsData = repo.load_audio_settings()
	assert_true(saved.muted)
	assert_almost_eq(saved.master_volume, 0.45, 0.001)

	# Record two clips and verify Highlights button & newest-first modal list.
	match_screen._highlight_recorder.on_match_event(
		_make_event("goal", 10, "p_1", 12), null, _make_state(10, "goal_scored", 1, 0)
	)
	match_screen._highlight_recorder.on_match_event(_make_event("half_time", 11, "", 45))
	match_screen._highlight_recorder.on_match_event(
		_make_event("goal", 20, "p_2", 34), null, _make_state(20, "goal_scored", 2, 0)
	)
	match_screen._highlight_recorder.on_match_event(_make_event("half_time", 21, "", 45))
	assert_false(match_screen._highlights_button.disabled)
	assert_eq(match_screen._highlights_button.text, "Highlights (2)")
	match_screen._open_highlights_modal()
	assert_true(match_screen._highlights_modal.visible)
	assert_eq(match_screen._highlights_list_box.get_child_count(), 2)
	var first_btn: Button = match_screen._highlights_list_box.get_child(0) as Button
	assert_true(first_btn.text.begins_with("34'"))

	# Live speed hotkeys are ignored while replaying.
	var clip: HighlightClipData = match_screen._highlight_recorder.get_clips()[0]
	match_screen._set_speed_index(1)
	match_screen._start_replay(clip, true)
	assert_eq(match_screen._replay_exit_button.text, "Skip to Live")
	var speed_4: InputEventAction = InputEventAction.new()
	speed_4.action = "match_speed_4"
	speed_4.pressed = true
	match_screen._unhandled_input(speed_4)
	assert_true(match_screen._replaying)
	assert_eq(match_screen._pre_replay_speed_index, 1)

	# Restarting cancels an active replay cleanly.
	match_screen._on_restart_pressed()
	assert_false(match_screen._replaying)

	_cleanup_dir(temp_root)


# covers: AC-7, AC-8
func test_match_screen_replay_hides_and_restores_halftime_overlay() -> void:
	var match_screen: MatchScreen = MATCH_SCREEN_SCENE.instantiate()
	match_screen.save_root_dir = "%s%d_halftime" % [TEST_ROOT_PREFIX, Time.get_ticks_usec()]
	add_child_autofree(match_screen)

	var clip: HighlightClipData = HighlightClipData.new()
	clip.clip_id = 1
	clip.scorer_name = "Late Scorer"
	clip.match_minute = 45
	clip.home_score = 1
	clip.away_score = 0
	clip.trigger_tick_index = 2
	for i: int in range(6):
		clip.frames.append(HighlightFrameData.from_match_state(_make_state(i, "first_half", 1, 0)))

	match_screen._halftime_overlay.visible = true
	match_screen._goal_banner.visible = true
	match_screen._start_replay(clip, true)
	assert_false(match_screen._halftime_overlay.visible)
	assert_false(match_screen._goal_banner.visible)
	assert_eq(match_screen._replay_exit_button.text, "Close Replay")

	match_screen._exit_replay()
	assert_true(match_screen._halftime_overlay.visible)

	_cleanup_dir(match_screen.save_root_dir)


# Regression coverage for PR #9 review findings:
# break highlights, tick-batch stop on replay, live pause crowd sync, active mute,
# and keyboard volume persistence.
func test_pr9_review_regressions_audio_and_highlights() -> void:
	var match_screen: MatchScreen = MATCH_SCREEN_SCENE.instantiate()
	var temp_root: String = "%s%d_pr9" % [TEST_ROOT_PREFIX, Time.get_ticks_usec()]
	match_screen.save_root_dir = temp_root
	add_child_autofree(match_screen)

	# Finding 2: half-time and full-time overlays expose Highlights buttons in sync.
	assert_not_null(match_screen._halftime_highlights_button)
	assert_not_null(match_screen._fulltime_highlights_button)
	assert_true(match_screen._halftime_highlights_button.disabled)
	assert_true(match_screen._fulltime_highlights_button.disabled)
	match_screen._highlight_recorder.on_match_event(
		_make_event("goal", 10, "p_1", 12), null, _make_state(10, "goal_scored", 1, 0)
	)
	match_screen._highlight_recorder.on_match_event(_make_event("half_time", 11, "", 45))
	assert_false(match_screen._halftime_highlights_button.disabled)
	assert_false(match_screen._fulltime_highlights_button.disabled)
	assert_eq(match_screen._halftime_highlights_button.text, "Highlights (1)")
	assert_eq(match_screen._fulltime_highlights_button.text, "Highlights (1)")
	# Recording the goal + half_time seals the clip and auto-starts replay; exit back to live.
	if match_screen._replaying:
		match_screen._exit_replay()

	# Finding 3: advance_frame stops draining ticks when speed becomes 0 inside state_updated.
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())
	runner.start_match(match_screen._config)
	runner.set_speed_multiplier(4.0)
	var ticks_seen: Array[int] = []
	runner.state_updated.connect(
		func(_s: MatchStateData) -> void:
			ticks_seen.append(1)
			runner.set_speed_multiplier(0.0)
	)
	var steps: int = runner.advance_frame(MatchRunner.MAX_FRAME_DELTA)
	assert_eq(steps, 1, "advance_frame must stop immediately when speed drops to 0")
	assert_eq(ticks_seen.size(), 1)

	# Finding 4: pausing live playback or opening the drawer immediately deactivates crowd.
	var state: MatchStateData = _make_state(30, "first_half", 0, 0)
	match_screen._audio_controller.on_state_updated(state, 1.0, false, false)
	assert_true(match_screen._audio_controller.is_crowd_active())
	match_screen._set_speed_index(0)
	assert_false(match_screen._audio_controller.is_crowd_active())
	match_screen._set_speed_index(1)
	match_screen._audio_controller.on_state_updated(state, 1.0, false, false)
	assert_true(match_screen._audio_controller.is_crowd_active())
	match_screen._open_drawer("stats")
	assert_false(match_screen._audio_controller.is_crowd_active())
	match_screen._close_drawer()

	# Finding 5: configure() updates volume_db on all active cue players, not just crowd.
	var audio: MatchAudioController = add_child_autofree(MatchAudioController.new())
	var loud: AudioSettingsData = AudioSettingsData.new()
	loud.muted = false
	loud.master_volume = 1.0
	audio.configure(loud)
	var muted: AudioSettingsData = AudioSettingsData.new()
	muted.muted = true
	muted.master_volume = 1.0
	audio.configure(muted)
	assert_almost_eq(audio._whistle_player.volume_db, MatchAudioController.SILENT_DB, 0.01)
	assert_almost_eq(audio._kick_player.volume_db, MatchAudioController.SILENT_DB, 0.01)
	assert_almost_eq(audio._cheer_player.volume_db, MatchAudioController.SILENT_DB, 0.01)
	var half: AudioSettingsData = AudioSettingsData.new()
	half.muted = false
	half.master_volume = 0.5
	audio.configure(half)
	assert_almost_eq(
		audio._whistle_player.volume_db, MatchAudioController.WHISTLE_DB + linear_to_db(0.5), 0.01
	)

	# Finding 7: keyboard volume change saves on focus_exited without requiring drag_ended.
	match_screen._volume_slider.value = 0.35
	match_screen._on_volume_slider_changed(0.35)
	assert_false(match_screen._volume_save_timer.is_stopped())
	match_screen._on_volume_commit()
	assert_true(match_screen._volume_save_timer.is_stopped())
	var repo: SaveRepository = SaveRepository.new()
	repo.init(temp_root)
	var loaded: AudioSettingsData = repo.load_audio_settings()
	assert_almost_eq(loaded.master_volume, 0.35, 0.001)

	_cleanup_dir(temp_root)

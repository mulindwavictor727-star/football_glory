extends GutTest

## Smoke tests for the decoupled simulation scaffold and layer boundaries.


# covers: AC-2
func test_match_rng_is_deterministic_for_same_seed() -> void:
	var rng_a := MatchRng.new(42)
	var rng_b := MatchRng.new(42)

	for _i in range(5):
		assert_eq(rng_a.ai.randi(), rng_b.ai.randi(), "AI stream must replay identically")
		assert_almost_eq(
			rng_a.ball.randf(), rng_b.ball.randf(), 0.00001, "Ball stream must replay identically"
		)
		assert_eq(
			rng_a.events.randi_range(1, 100),
			rng_b.events.randi_range(1, 100),
			"Events stream must replay identically"
		)


# covers: AC-2
func test_match_rng_streams_have_distinct_seeds() -> void:
	var rng := MatchRng.new(12345)
	assert_ne(rng.ai.seed, rng.ball.seed, "AI and ball streams must use distinct seeds")
	assert_ne(rng.ai.seed, rng.events.seed, "AI and events streams must use distinct seeds")
	assert_ne(rng.ball.seed, rng.events.seed, "Ball and events streams must use distinct seeds")


# covers: AC-2
func test_match_runner_fixed_step_and_ai_cadence() -> void:
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())
	runner.initialize(99)

	var ai_ticks: Array[int] = []
	runner.tick_completed.connect(
		func(tick_index: int, ai_ticked: bool) -> void:
			if ai_ticked:
				ai_ticks.append(tick_index)
	)

	for _i in range(6):
		runner.step_tick()

	var snap: Dictionary = runner.get_snapshot()
	assert_eq(int(snap["tick_count"]), 6, "Expected 6 simulation ticks")
	assert_eq(int(snap["ai_tick_count"]), 2, "Expected 2 AI ticks at 10 Hz over 6 sim ticks")
	assert_eq(ai_ticks, [3, 6], "AI ticks should fire on every 3rd sim tick")


# covers: AC-2
func test_match_runner_advance_frame_respects_speed_multiplier() -> void:
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())
	runner.initialize(7)
	runner.set_speed_multiplier(2.0)

	var steps: int = runner.advance_frame(MatchRunner.FIXED_DT)
	assert_eq(steps, 2, "2x speed over one 30 Hz step should run 2 simulation ticks")
	assert_eq(int(runner.get_snapshot()["tick_count"]), 2)


# covers: AC-2
func test_sim_scripts_have_no_presentation_dependencies() -> void:
	var forbidden: Array[String] = [
		"Node2D",
		"Control",
		"CanvasItem",
		"DisplayServer",
		"AudioServer",
		"src/render",
		"src/ui",
		"addons/",
		"func _process",
		"func _physics_process",
	]
	var directories: Array[String] = ["res://src/sim", "res://src/data"]
	for directory_path: String in directories:
		_scan_sim_directory(directory_path, forbidden)


# covers: AC-2
func test_match_runner_does_not_advance_for_negative_frame_delta() -> void:
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())
	runner.initialize(12)

	var steps: int = runner.advance_frame(-MatchRunner.FIXED_DT)

	assert_eq(steps, 0, "Negative frame time must not advance the simulation")
	assert_eq(int(runner.get_snapshot()["tick_count"]), 0)


# covers: AC-2
func test_match_runner_clamps_negative_speed_to_pause() -> void:
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())
	runner.initialize(12)
	runner.set_speed_multiplier(-1.0)

	var steps: int = runner.advance_frame(MatchRunner.FIXED_DT)

	assert_eq(steps, 0, "A negative speed must be clamped to a paused state")
	assert_eq(runner.get_snapshot()["speed_multiplier"], 0.0)


# covers: AC-2
func test_match_runner_caps_excessive_frame_delta() -> void:
	var capped_runner: MatchRunner = add_child_autofree(MatchRunner.new())
	var max_delta_runner: MatchRunner = add_child_autofree(MatchRunner.new())
	capped_runner.initialize(12)
	max_delta_runner.initialize(12)

	var capped_steps: int = capped_runner.advance_frame(1.0)
	var max_delta_steps: int = max_delta_runner.advance_frame(MatchRunner.MAX_FRAME_DELTA)

	assert_eq(capped_steps, max_delta_steps, "Excessive frame time must be capped")
	assert_eq(
		int(capped_runner.get_snapshot()["tick_count"]),
		int(max_delta_runner.get_snapshot()["tick_count"])
	)


# covers: AC-2
func test_match_runner_initializes_with_default_seed_when_advanced() -> void:
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())

	runner.step_tick()

	var snap: Dictionary = runner.get_snapshot()
	assert_eq(int(snap["master_seed"]), 1)
	assert_eq(int(snap["tick_count"]), 1)


func test_match_runner_carries_accumulator_across_frames() -> void:
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())
	runner.initialize(21)

	var first_steps: int = runner.advance_frame(MatchRunner.FIXED_DT * 0.5)
	var second_steps: int = runner.advance_frame(MatchRunner.FIXED_DT * 0.5)

	assert_eq(first_steps, 0)
	assert_eq(second_steps, 1)
	assert_eq(int(runner.get_snapshot()["tick_count"]), 1)


func test_match_runner_rejects_nan_and_infinite_values() -> void:
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())
	runner.initialize(21)

	runner.set_speed_multiplier(INF)
	assert_eq(runner.get_snapshot()["speed_multiplier"], 0.0)
	assert_eq(runner.advance_frame(NAN), 0)


func test_match_runner_get_rng_and_snapshot_initialize_lazily() -> void:
	var runner: MatchRunner = add_child_autofree(MatchRunner.new())

	var rng: MatchRng = runner.get_rng()
	var snap: Dictionary = runner.get_snapshot()

	assert_not_null(rng)
	assert_eq(int(snap["master_seed"]), 1)


func _scan_sim_directory(directory_path: String, forbidden: Array[String]) -> void:
	var directory: DirAccess = DirAccess.open(directory_path)
	assert_not_null(directory, "Expected directory to exist: %s" % directory_path)
	if directory == null:
		return
	directory.list_dir_begin()
	var file_name: String = directory.get_next()
	while not file_name.is_empty():
		if file_name == "." or file_name == "..":
			file_name = directory.get_next()
			continue
		var path: String = directory_path + "/" + file_name
		if directory.current_is_dir():
			_scan_sim_directory(path, forbidden)
		elif file_name.ends_with(".gd"):
			var content: String = FileAccess.get_file_as_string(path)
			assert_false(content.is_empty(), "Expected script file to exist: %s" % path)
			for token: String in forbidden:
				assert_false(
					content.contains(token), "Script %s must not reference %s" % [path, token]
				)
		file_name = directory.get_next()
	directory.list_dir_end()


# covers: AC-7
func test_main_scene_hosts_squad_tactics_coordinator() -> void:
	var main_scene: Control = load("res://scenes/main.tscn").instantiate()
	add_child_autofree(main_scene)

	var squad_screen: SquadTacticsScreen = main_scene.get_node("SquadTacticsScreen")
	assert_not_null(squad_screen)
	assert_true(squad_screen is SquadTacticsScreen)
	assert_null(main_scene.get_node_or_null("MatchScreen"))


# covers: AC-7
func test_match_screen_scene_runs_standalone_with_live_match() -> void:
	var match_scene: Control = load("res://scenes/match_screen.tscn").instantiate()
	add_child_autofree(match_scene)

	var runner: MatchRunner = match_scene.get_node("MatchRunner")
	var pitch_view: PitchView = match_scene.get_node("PitchView")
	assert_not_null(runner)
	assert_not_null(pitch_view)
	assert_not_null(match_scene.get_node("ScoreboardBar/Scoreboard"))
	assert_not_null(match_scene.get_node("MatchBarWrap/MatchBar"))

	var initial_state: MatchStateData = runner.get_match_state()
	assert_not_null(initial_state)
	assert_eq(initial_state.players.size(), 22)
	var initial_tick: int = initial_state.tick_index

	runner.step_tick()
	assert_gt(runner.get_match_state().tick_index, initial_tick)

extends SceneTree

## Temporary balance probe: runs seeded headless matches and prints aggregate
## stats so match_tuning.json can be tuned against AC-7 targets.


func _init() -> void:
	var registry: DataRegistry = DataRegistry.new()
	var loaded: LoadResultData = registry.load_all("res://data")
	if not loaded.errors.is_empty():
		print("LOAD ERRORS: ", loaded.errors)
		quit(1)
		return
	var home_setup: TacticalSetupData = registry.get_tactic("harbor_fc_442")
	var away_setup: TacticalSetupData = registry.get_tactic("redwood_athletic_433")
	var builder: MatchConfigBuilder = MatchConfigBuilder.new()
	for seed: int in [11, 22, 33, 2026]:
		var result: MatchConfigResultData = builder.build(
			registry.get_club("harbor_fc"),
			home_setup,
			registry.get_club("redwood_athletic"),
			away_setup,
			registry.get_tuning(),
			seed,
			registry.get_formation(home_setup.formation_id),
			registry.get_formation(away_setup.formation_id)
		)
		if not result.errors.is_empty():
			print("CONFIG ERRORS: ", result.errors)
			quit(1)
			return
		_run_and_report(result.config, seed)
	quit(0)


func _run_and_report(config: MatchConfigData, seed: int) -> void:
	var runner: MatchRunner = MatchRunner.new()
	root.add_child(runner)
	runner.start_match(config)
	var guard: int = 0
	while guard < 60000:
		guard += 1
		var state: MatchStateData = runner.get_match_state()
		if state.phase == "half_time":
			runner.resume_from_halftime()
		runner.step_tick()
		if runner.get_match_state().phase == "full_time":
			break
	var state: MatchStateData = runner.get_match_state()
	var total_passes: int = state.home_stats.passes + state.away_stats.passes
	var total_completed: int = state.home_stats.passes_completed + state.away_stats.passes_completed
	var completion: float = (
		float(total_completed) / float(total_passes) * 100.0 if total_passes > 0 else 0.0
	)
	print(
		(
			(
				"seed %d phase=%s score=%d-%d shots=%d-%d sot=%d-%d passes=%d comp=%d (%.1f%%) "
				+ "tackles=%d-%d saves=%d-%d poss=%.1f-%.1f"
			)
			% [
				seed,
				state.phase,
				state.home_score,
				state.away_score,
				state.home_stats.shots,
				state.away_stats.shots,
				state.home_stats.shots_on_target,
				state.away_stats.shots_on_target,
				total_passes,
				total_completed,
				completion,
				state.home_stats.tackles,
				state.away_stats.tackles,
				state.home_stats.saves,
				state.away_stats.saves,
				state.home_stats.possession_percent,
				state.away_stats.possession_percent,
			]
		)
	)
	runner.free()

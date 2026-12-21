extends SceneTree

## Temporary probe: how close does each team's attack get to the opponent goal?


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
	var result: MatchConfigResultData = builder.build(
		registry.get_club("harbor_fc"),
		home_setup,
		registry.get_club("redwood_athletic"),
		away_setup,
		registry.get_tuning(),
		11,
		registry.get_formation(home_setup.formation_id),
		registry.get_formation(away_setup.formation_id)
	)
	var config: MatchConfigData = result.config
	var runner: MatchRunner = MatchRunner.new()
	root.add_child(runner)
	runner.start_match(config)
	var guard: int = 0
	var home_min_dist: float = 9999.0
	var away_min_dist: float = 9999.0
	var home_in_range_ticks: int = 0
	var away_in_range_ticks: int = 0
	var shoot_intents: Dictionary = {"home": 0, "away": 0}
	while guard < 60000:
		guard += 1
		var state: MatchStateData = runner.get_match_state()
		if state.phase == "half_time":
			runner.resume_from_halftime()
		runner.step_tick()
		state = runner.get_match_state()
		if state.phase == "full_time":
			break
		if guard % 3 != 0:
			continue
		var half: int = 2 if state.phase == "second_half" else 1
		for team_id: String in [config.home_club_id, config.away_club_id]:
			var attack_y: float = MatchSides.attack_direction(team_id, config, half)
			var goal: Vector2 = Vector2(34.0, 0.0 if attack_y < 0.0 else 105.0)
			var best: float = 9999.0
			for player: PlayerMatchData in state.players:
				if player.team_id != team_id or player.role_group == "GK":
					continue
				best = minf(best, player.position.distance_to(goal))
			if team_id == config.home_club_id:
				home_min_dist = minf(home_min_dist, best)
				if best <= 23.0:
					home_in_range_ticks += 1
			else:
				away_min_dist = minf(away_min_dist, best)
				if best <= 23.0:
					away_in_range_ticks += 1
		for player: PlayerMatchData in state.players:
			if player.intent == "shoot":
				var side: String = "home" if player.team_id == config.home_club_id else "away"
				shoot_intents[side] = int(shoot_intents[side]) + 1
	var state: MatchStateData = runner.get_match_state()
	print(
		(
			(
				"score=%d-%d shots=%d-%d home_min_goal_dist=%.1f away_min=%.1f "
				+ "home_in_range_ticks=%d away_in_range_ticks=%d shoot_intents=%s"
			)
			% [
				state.home_score,
				state.away_score,
				state.home_stats.shots,
				state.away_stats.shots,
				home_min_dist,
				away_min_dist,
				home_in_range_ticks,
				away_in_range_ticks,
				str(shoot_intents),
			]
		)
	)
	quit(0)

extends SceneTree

## Temporary probe: samples ball owner team, owner intent, and pitch zone every
## 150 ticks for one seeded match to see where attacks stall.


func _init() -> void:
	var registry: DataRegistry = DataRegistry.new()
	var loaded: LoadResultData = registry.load_all("res://data")
	if not loaded.errors.is_empty():
		print("LOAD ERRORS: ", loaded.errors)
		quit(1)
		return
	var home_setup: TacticalSetupData = registry.get_tactic("harbor_fc_442")
	var away_setup: TacticalSetupData = registry.get_tactic("redwood_athletic_433")
	var result: MatchConfigResultData = MatchConfigBuilder.new().build(
		registry.get_club("harbor_fc"),
		home_setup,
		registry.get_club("redwood_athletic"),
		away_setup,
		registry.get_tuning(),
		11,
		registry.get_formation(home_setup.formation_id),
		registry.get_formation(away_setup.formation_id)
	)
	var runner: MatchRunner = MatchRunner.new()
	root.add_child(runner)
	runner.start_match(result.config)
	var guard: int = 0
	var next_dump: int = 300
	var owner_ticks: Dictionary = {}
	var intent_counts: Dictionary = {}
	while guard < 60000:
		guard += 1
		var state: MatchStateData = runner.get_match_state()
		if state.phase == "half_time":
			runner.resume_from_halftime()
		runner.step_tick()
		state = runner.get_match_state()
		if state.phase != "first_half" and state.phase != "second_half":
			continue
		var owner: PlayerMatchData = _find(state.players, state.ball.owner_player_id)
		var key: String = (
			"none"
			if owner == null
			else ("home" if owner.team_id == result.config.home_club_id else "away")
		)
		owner_ticks[key] = int(owner_ticks.get(key, 0)) + 1
		if owner != null:
			intent_counts[owner.intent] = int(intent_counts.get(owner.intent, 0)) + 1
		if state.tick_index >= next_dump:
			next_dump += 300
			print(
				(
					("t=%d ball=(%.0f,%.0f) owner=%s intent=%s speed=%.1f")
					% [
						state.tick_index,
						state.ball.position.x,
						state.ball.position.y,
						key,
						owner.intent if owner != null else "-",
						state.ball.velocity.length(),
					]
				)
			)
		if state.phase == "full_time":
			break
	var state: MatchStateData = runner.get_match_state()
	print("owner ticks: ", owner_ticks)
	print("owner intents: ", intent_counts)
	print(
		(
			("FINAL score=%d-%d home shots=%d away shots=%d home passes=%d away passes=%d")
			% [
				state.home_score,
				state.away_score,
				state.home_stats.shots,
				state.away_stats.shots,
				state.home_stats.passes,
				state.away_stats.passes,
			]
		)
	)
	quit(0)


func _find(players: Array[PlayerMatchData], player_id: String) -> PlayerMatchData:
	for p: PlayerMatchData in players:
		if p.player_id == player_id:
			return p
	return null

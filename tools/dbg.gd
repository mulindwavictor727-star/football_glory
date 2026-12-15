extends SceneTree

## Temporary diagnostic: runs one seeded match and dumps ball owner / intents
## periodically to find where play stalls.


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
	var next_dump: int = 900
	while guard < 60000:
		guard += 1
		var state: MatchStateData = runner.get_match_state()
		if state.phase == "half_time":
			runner.resume_from_halftime()
		runner.step_tick()
		state = runner.get_match_state()
		if (
			state.tick_index >= next_dump
			and (state.phase == "first_half" or state.phase == "second_half")
		):
			next_dump += 900
			_dump(state)
		if state.phase == "full_time":
			break
	var state: MatchStateData = runner.get_match_state()
	print(
		(
			("FINAL phase=%s score=%d-%d passes=%d-%d shots=%d-%d poss=%.1f-%.1f")
			% [
				state.phase,
				state.home_score,
				state.away_score,
				state.home_stats.passes,
				state.away_stats.passes,
				state.home_stats.shots,
				state.away_stats.shots,
				state.home_stats.possession_percent,
				state.away_stats.possession_percent,
			]
		)
	)
	quit(0)


func _dump(state: MatchStateData) -> void:
	var owner: String = state.ball.owner_player_id
	var owner_team: String = "?"
	var owner_pos: Vector2 = state.ball.position
	var owner_state: String = "-"
	var owner_intent: String = "-"
	for p: PlayerMatchData in state.players:
		if p.player_id == owner:
			owner_team = p.team_id
			owner_state = p.state
			owner_intent = p.intent
			print(
				(
					("  owner_detail pos=(%.1f,%.1f) vel=(%.2f,%.2f) stamina=%.1f state=%s")
					% [p.position.x, p.position.y, p.velocity.x, p.velocity.y, p.stamina, p.state]
				)
			)
	print(
		(
			("t=%d phase=%s ball=(%.0f,%.0f) owner=%s team=%s state=%s intent=%s speed=%.1f")
			% [
				state.tick_index,
				state.phase,
				state.ball.position.x,
				state.ball.position.y,
				owner if not owner.is_empty() else "LOOSE",
				owner_team,
				owner_state,
				owner_intent,
				state.ball.velocity.length(),
			]
		)
	)
	var intents: Dictionary = {}
	for p: PlayerMatchData in state.players:
		intents[p.intent] = int(intents.get(p.intent, 0)) + 1
	print("  intents: ", intents, " ball_pos=", owner_pos)

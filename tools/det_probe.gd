extends SceneTree

## Temporary determinism probe: runs the same seeded match twice and compares a
## full MatchStateData digest at a fixed tick.


func _init() -> void:
	var config_a: MatchConfigData = _make_builtin_config()
	var config_b: MatchConfigData = _make_builtin_config()
	var digest_a: String = _run_and_digest(config_a, 5400)
	var digest_b: String = _run_and_digest(config_b, 5400)
	print("digest lengths: %d vs %d" % [digest_a.length(), digest_b.length()])
	print("state digests identical: %s" % (digest_a == digest_b))
	if digest_a != digest_b:
		var min_len: int = mini(digest_a.length(), digest_b.length())
		var idx: int = 0
		while idx < min_len and digest_a[idx] == digest_b[idx]:
			idx += 1
		print("first diff at char %d" % idx)
		print("A: ...%s" % digest_a.substr(maxi(0, idx - 40), 120))
		print("B: ...%s" % digest_b.substr(maxi(0, idx - 40), 120))
	quit(0)


func _run_and_digest(config: MatchConfigData, ticks: int) -> String:
	var runner: MatchRunner = MatchRunner.new()
	root.add_child(runner)
	runner.start_match(config)
	for _i in range(ticks):
		var state: MatchStateData = runner.get_match_state()
		if state.phase == "half_time":
			runner.resume_from_halftime()
		runner.step_tick()
		if runner.get_match_state().phase == "full_time":
			break
	var state: MatchStateData = runner.get_match_state()
	var parts: PackedStringArray = []
	parts.append(
		(
			"phase=%s score=%d-%d clock=%.2f"
			% [state.phase, state.home_score, state.away_score, state.clock_seconds]
		)
	)
	(
		parts
		. append(
			(
				"ball=%s,%s v=%s,%s owner=%s"
				% [
					state.ball.position.x,
					state.ball.position.y,
					state.ball.velocity.x,
					state.ball.velocity.y,
					state.ball.owner_player_id,
				]
			)
		)
	)
	for player: PlayerMatchData in state.players:
		(
			parts
			. append(
				(
					"%s|%s|%.2f,%.2f|%.2f,%.2f|%.1f|%s|%s,%s,%s|%s|%s"
					% [
						player.player_id,
						player.team_id,
						player.position.x,
						player.position.y,
						player.velocity.x,
						player.velocity.y,
						player.stamina,
						player.state,
						player.facing_dir.x,
						player.facing_dir.y,
						player.intent,
						player.target_position.x,
						player.target_position.y,
					]
				)
			)
		)
	parts.append("home=%s" % _stats_digest(state.home_stats))
	parts.append("away=%s" % _stats_digest(state.away_stats))
	var digest: String = "\n".join(parts)
	runner.free()
	return digest


func _stats_digest(stats: TeamMatchStatsData) -> String:
	return (
		"g%d s%d sot%d p%d pc%d t%d sv%d poss%.2f"
		% [
			stats.goals,
			stats.shots,
			stats.shots_on_target,
			stats.passes,
			stats.passes_completed,
			stats.tackles,
			stats.saves,
			stats.possession_percent,
		]
	)


func _make_builtin_config() -> MatchConfigData:
	var registry: DataRegistry = DataRegistry.new()
	var loaded: LoadResultData = registry.load_all("res://data")
	if not loaded.errors.is_empty():
		print("LOAD ERRORS: ", loaded.errors)
		quit(1)
	var home_setup: TacticalSetupData = registry.get_tactic("harbor_fc_442")
	var away_setup: TacticalSetupData = registry.get_tactic("redwood_athletic_433")
	var result: MatchConfigResultData = MatchConfigBuilder.new().build(
		registry.get_club("harbor_fc"),
		home_setup,
		registry.get_club("redwood_athletic"),
		away_setup,
		registry.get_tuning(),
		2026,
		registry.get_formation(home_setup.formation_id),
		registry.get_formation(away_setup.formation_id)
	)
	if not result.errors.is_empty():
		print("CONFIG ERRORS: ", result.errors)
		quit(1)
	return result.config

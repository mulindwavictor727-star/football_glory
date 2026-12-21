extends SceneTree

## Temporary probe: runs seeded coastal(352) vs redwood(433) matches and prints
## candidate team-width metrics so the AC-6 separation assertion can use a
## measure that actually responds to attacking_width in live play.


func _init() -> void:
	var registry: DataRegistry = DataRegistry.new()
	var loaded: LoadResultData = registry.load_all("res://data")
	if not loaded.errors.is_empty():
		print("LOAD ERRORS: ", loaded.errors)
		quit(1)
		return
	var home_setup: TacticalSetupData = registry.get_tactic("coastal_united_352")
	var away_setup: TacticalSetupData = registry.get_tactic("redwood_athletic_433")
	var builder: MatchConfigBuilder = MatchConfigBuilder.new()
	for seed: int in [1, 2]:
		var result: MatchConfigResultData = builder.build(
			registry.get_club(home_setup.club_id),
			home_setup,
			registry.get_club(away_setup.club_id),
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
	var center_x: float = config.tuning.pitch_width_m * 0.5
	var stats: Dictionary = {}
	for team_id: String in [config.home_club_id, config.away_club_id]:
		stats[team_id] = {
			"w_all": [0.0, 0],
			"span": [0.0, 0],
			"w_fwd": [0.0, 0],
			"w_poss": [0.0, 0],
			"press": 0,
		}
	var guard: int = 0
	while guard < 60000:
		guard += 1
		var state: MatchStateData = runner.get_match_state()
		if state.phase == "half_time":
			runner.resume_from_halftime()
		runner.step_tick()
		state = runner.get_match_state()
		if state.phase != "first_half" and state.phase != "second_half":
			if state.phase == "full_time":
				break
			continue
		if guard % 30 != 0:
			continue
		var ball_team: String = _ball_team(state)
		for team_id: String in [config.home_club_id, config.away_club_id]:
			var s: Dictionary = stats[team_id]
			var w_all: Array = s["w_all"]
			var span: Array = s["span"]
			var w_fwd: Array = s["w_fwd"]
			var w_poss: Array = s["w_poss"]
			var min_x: float = 999.0
			var max_x: float = -999.0
			var fwd_total: float = 0.0
			var fwd_n: int = 0
			var poss_total: float = 0.0
			var poss_n: int = 0
			var presses: int = 0
			for player: PlayerMatchData in state.players:
				if player.team_id != team_id or player.role_group == "GK":
					continue
				w_all[0] = float(w_all[0]) + absf(player.position.x - center_x)
				w_all[1] = int(w_all[1]) + 1
				min_x = minf(min_x, player.position.x)
				max_x = maxf(max_x, player.position.x)
				if player.role_group == "FWD":
					fwd_total += absf(player.position.x - center_x)
					fwd_n += 1
				if ball_team == team_id:
					poss_total += absf(player.position.x - center_x)
					poss_n += 1
				if player.intent == "press":
					presses += 1
			span[0] = float(span[0]) + (max_x - min_x)
			span[1] = int(span[1]) + 1
			if fwd_n > 0:
				w_fwd[0] = float(w_fwd[0]) + fwd_total / float(fwd_n)
				w_fwd[1] = int(w_fwd[1]) + 1
			if poss_n > 0:
				w_poss[0] = float(w_poss[0]) + poss_total / float(poss_n)
				w_poss[1] = int(w_poss[1]) + 1
			s["press"] = int(s["press"]) + presses
	var state: MatchStateData = runner.get_match_state()
	for team_id: String in [config.home_club_id, config.away_club_id]:
		var s: Dictionary = stats[team_id]
		print(
			(
				"seed %d team %s w_all=%.3f span=%.3f w_fwd=%.3f w_poss=%.3f press=%d"
				% [
					seed,
					team_id,
					_avg(s["w_all"]),
					_avg(s["span"]),
					_avg(s["w_fwd"]),
					_avg(s["w_poss"]),
					int(s["press"]),
				]
			)
		)
	print(
		(
			"seed %d score=%d-%d poss=%.1f-%.1f shots=%d-%d"
			% [
				seed,
				state.home_score,
				state.away_score,
				state.home_stats.possession_percent,
				state.away_stats.possession_percent,
				state.home_stats.shots,
				state.away_stats.shots,
			]
		)
	)
	runner.queue_free()


func _avg(pair: Array) -> float:
	return float(pair[0]) / float(pair[1]) if int(pair[1]) > 0 else 0.0


func _ball_team(state: MatchStateData) -> String:
	if state.ball.owner_player_id.is_empty():
		return state.ball.last_touch_team_id
	for player: PlayerMatchData in state.players:
		if player.player_id == state.ball.owner_player_id:
			return player.team_id
	return ""

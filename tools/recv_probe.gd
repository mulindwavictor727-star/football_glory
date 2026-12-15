extends SceneTree

## Temporary probe: after a pass is kicked, trace the intended receiver's
## intent, target, and distance to the ball for the next two seconds.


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
	var engine: MatchEngine = MatchEngine.new()
	var state: MatchStateData = engine.start_match(result.config, MatchRng.new(11))
	state.phase = "first_half"
	var traced: bool = false
	var trace_target: String = ""
	var trace_start: int = 0
	for tick: int in range(1, 4001):
		engine.step_tick(1.0 / 30.0, tick % 3 == 0)
		var pending: Variant = state.ext.get("pending_pass", null)
		if not traced and pending is Dictionary:
			var target_id: String = str((pending as Dictionary).get("target_id", ""))
			if not target_id.is_empty():
				traced = true
				trace_target = target_id
				trace_start = state.tick_index
				print(
					(
						("PASS kicked t=%d target=%s ball=%s")
						% [state.tick_index, target_id, state.ball.position]
					)
				)
		if traced and state.tick_index - trace_start <= 60 and state.tick_index % 6 == 0:
			var receiver: PlayerMatchData = _find(state.players, trace_target)
			if receiver != null:
				print(
					(
						"  t+%d receiver pos=%s target=%s intent=%s state=%s dist_ball=%.1f ball=%s speed=%.1f"
						% [
							state.tick_index - trace_start,
							receiver.position,
							receiver.target_position,
							receiver.intent,
							receiver.state,
							receiver.position.distance_to(state.ball.position),
							state.ball.position,
							state.ball.velocity.length(),
						]
					)
				)
		if traced and state.tick_index - trace_start > 66:
			break
	quit(0)


func _find(players: Array[PlayerMatchData], player_id: String) -> PlayerMatchData:
	for p: PlayerMatchData in players:
		if p.player_id == player_id:
			return p
	return null

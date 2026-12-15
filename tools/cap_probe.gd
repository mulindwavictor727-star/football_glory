extends SceneTree

## Temporary probe: counts how often a loose ball is catchable (slow enough,
## cooldown zero, a player within range) versus actually captured.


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
	var catchable: int = 0
	var captured: int = 0
	var owned_prev: bool = false
	var near_misses: int = 0
	var dist_buckets: Dictionary = {}
	var unowned_ticks: int = 0
	for tick: int in range(1, 3001):
		engine.step_tick(1.0 / 30.0, tick % 3 == 0)
		var ball: BallSnapshotData = state.ball
		var owned: bool = not ball.owner_player_id.is_empty()
		if owned and not owned_prev:
			captured += 1
		owned_prev = owned
		if owned:
			continue
		unowned_ticks += 1
		var min_dist: float = 9999.0
		for p: PlayerMatchData in state.players:
			min_dist = minf(min_dist, p.position.distance_to(ball.position))
		var bucket: int = int(min_dist / 5.0)
		dist_buckets[bucket] = int(dist_buckets.get(bucket, 0)) + 1
		if (
			ball.kick_cooldown_ticks > 0
			or ball.velocity.length() > result.config.tuning.ball_max_control_speed_mps
		):
			continue
		if min_dist <= 3.0:
			catchable += 1
			if min_dist > result.config.tuning.ball_capture_radius_m:
				near_misses += 1
	print(
		(
			"unowned=%d catchable=%d near_misses=%d captures=%d dist_buckets(5m)=%s"
			% [unowned_ticks, catchable, near_misses, captured, dist_buckets]
		)
	)
	quit(0)

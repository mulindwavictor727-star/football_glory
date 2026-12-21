class_name MatchEngine
extends RefCounted

## Orchestrates headless 11v11 match simulation across flow, physics, steering,
## and autonomous player AI (perception, UtilityAi, FSM, duels) at 10 Hz AI
## and 30 Hz sim ticks.

var _config: MatchConfigData
var _state: MatchStateData
var _rng: MatchRng
var _flow: MatchFlow = MatchFlow.new()
var _ball_physics: BallPhysics = BallPhysics.new()
var _goalkeeper_logic: GoalkeeperLogic = GoalkeeperLogic.new()
var _player_steer: PlayerSteer = PlayerSteer.new()
var _player_perception: PlayerPerception = PlayerPerception.new()
var _utility_ai: UtilityAi = UtilityAi.new()
var _player_fsm: PlayerFsm = PlayerFsm.new()
var _duel_resolver: DuelResolver = DuelResolver.new()
var _team_tactics: TeamTactics = TeamTactics.new()
var _set_piece_logic: SetPieceLogic = SetPieceLogic.new()
var _team_contexts: Dictionary = {}
var _brains: Dictionary = {}
var _gk_save_resolved: bool = false
var _resolved_kick_seq: int = -1
var _kickoff_team_id: String = ""
var _home_possession_ticks: int = 0
var _away_possession_ticks: int = 0
var _total_play_ticks: int = 0


func start_match(config: MatchConfigData, rng: MatchRng) -> MatchStateData:
	_config = config.clone()
	_rng = rng if rng != null else MatchRng.new(_config.master_seed)
	_state = MatchStateData.new()
	_state.match_id = _config.match_id
	_state.tick_index = 0
	_state.home_score = 0
	_state.away_score = 0
	_state.ball = BallSnapshotData.new()
	_state.home_stats = TeamMatchStatsData.new()
	_state.away_stats = TeamMatchStatsData.new()
	_home_possession_ticks = 0
	_away_possession_ticks = 0
	_total_play_ticks = 0

	_flow.initialize(_state)
	_state.players = _player_steer.create_players(_config, 1)
	_init_brains(1)
	_player_fsm.set_brains(_brains)
	_kickoff_team_id = _config.home_club_id
	_reset_for_kickoff()
	return _state


func get_state() -> MatchStateData:
	return _state


func step_tick(delta_seconds: float, ai_ticked: bool) -> Array[MatchEventData]:
	var events: Array[MatchEventData] = []
	if _state == null or _config == null or _config.tuning == null:
		return events
	if _state.phase == "half_time" or _state.phase == "full_time":
		return events

	_state.tick_index += 1
	_state.half_number = _flow.get_half_number()
	var previous_phase: String = _state.phase
	events = _flow.step(_state, delta_seconds, _config.tuning.half_duration_sec)

	if previous_phase == "goal_scored" and _state.phase == "kickoff_ready":
		_reset_for_kickoff()
		_sync_snapshot_fields()
		return events

	if _state.phase == "first_half" or _state.phase == "second_half":
		if ai_ticked:
			_run_ai_tick()

		_player_steer.step_movement(_state.players, _brains, _config, delta_seconds)
		_goalkeeper_logic.step_movement(_state.players, _config, delta_seconds)
		for brain: PlayerBrainState in _brains.values():
			brain.tackle_cooldown_ticks = maxi(brain.tackle_cooldown_ticks - 1, 0)

		_try_goalkeeper_saves()
		var physics_result: Dictionary = _ball_physics.step_with_result(
			_state.ball, _state.players, _config, _flow.get_half_number(), delta_seconds
		)
		var exit_type: String = str(physics_result.get("exit_type", ""))
		if not exit_type.is_empty():
			_flow.begin_set_piece(
				_state,
				exit_type,
				str(physics_result.get("restart_team_id", "")),
				"",
				physics_result.get("spot_pos", Vector2.ZERO)
			)
			var targets: Dictionary = _set_piece_logic.prepare_restart(
				_state, _config, _flow.get_half_number(), physics_result, _rng
			)
			for player_id: Variant in targets:
				var brain: PlayerBrainState = _brains.get(player_id)
				if brain != null:
					brain.target_position = targets[player_id]
		else:
			var scoring_team_id: String = str(physics_result.get("scoring_team_id", ""))
			_update_pending_pass()
			_update_possession_stats()
			_sync_snapshot_fields()

			if not scoring_team_id.is_empty():
				var scorer_id: String = _resolve_scorer_id(scoring_team_id)
				var goal_event: MatchEventData = _flow.register_goal(
					_state, scoring_team_id, scorer_id
				)
				if scoring_team_id == _config.home_club_id:
					_state.home_score += 1
					_state.home_stats.goals += 1
					_kickoff_team_id = _config.away_club_id
				else:
					_state.away_score += 1
					_state.away_stats.goals += 1
					_kickoff_team_id = _config.home_club_id
				if goal_event != null:
					events.append(goal_event)
	elif _state.phase == "throw_in" or _state.phase == "corner" or _state.phase == "goal_kick":
		var taker_id: String = ""
		if _state.set_piece != null:
			taker_id = _state.set_piece.taker_player_id
		_player_steer.step_movement(_state.players, _brains, _config, delta_seconds, taker_id)
		_goalkeeper_logic.step_movement(_state.players, _config, delta_seconds, _brains)
		for brain: PlayerBrainState in _brains.values():
			brain.tackle_cooldown_ticks = maxi(brain.tackle_cooldown_ticks - 1, 0)

		var restart_complete: bool = _set_piece_logic.step_setup(
			_state, _brains, _config, _flow.get_half_number(), delta_seconds, _rng
		)
		if restart_complete:
			var set_piece_event: MatchEventData = _flow.complete_set_piece(_state)
			if set_piece_event != null:
				events.append(set_piece_event)
			_gk_save_resolved = false
		_sync_snapshot_fields()

	return events


func resume_from_halftime() -> bool:
	if _state == null:
		return false
	if not _flow.resume_from_halftime(_state):
		return false
	_kickoff_team_id = _config.away_club_id
	_reset_for_kickoff()
	return true


func _run_ai_tick() -> void:
	for brain: PlayerBrainState in _brains.values():
		brain.action_cooldown_ticks = maxi(brain.action_cooldown_ticks - 1, 0)

	var frames: Dictionary = {}
	for player: PlayerMatchData in _state.players:
		var brain: PlayerBrainState = _brains[player.player_id]
		frames[player.player_id] = _player_perception.build_frame(player, brain, _state, _config)

	_team_contexts = {
		_config.home_club_id:
		_team_tactics.build_context(_config.home_club_id, _state, _config, _brains),
		_config.away_club_id:
		_team_tactics.build_context(_config.away_club_id, _state, _config, _brains),
	}
	var claimed_marks: Dictionary = {
		_config.home_club_id: {},
		_config.away_club_id: {},
	}
	for player: PlayerMatchData in _state.players:
		var brain: PlayerBrainState = _brains[player.player_id]
		if brain.stagger_ticks > 0:
			continue
		var frame: PerceptionFrame = frames[player.player_id]
		var team_context: TeamTacticsContext = _team_contexts.get(player.team_id)
		var is_primary_presser: bool = (
			team_context != null and team_context.primary_presser_id == player.player_id
		)
		var roster_player: PlayerData = _find_roster_player(player.player_id)
		var team_marks: Dictionary = claimed_marks.get(player.team_id, {})
		var decision: Dictionary = _utility_ai.choose_action(
			player,
			roster_player,
			brain,
			frame,
			_state,
			_config,
			is_primary_presser,
			team_marks,
			team_context
		)
		if str(decision.get("intent", "")) == "mark":
			var target_id: String = str(decision.get("target_player_id", ""))
			if not target_id.is_empty():
				team_marks[target_id] = true
		_player_fsm.apply_decision(player, brain, decision, _state, _config, _rng)

	_goalkeeper_logic.update_targets(_state.players, _state.ball, _config, _flow.get_half_number())


func _try_goalkeeper_saves() -> void:
	if _state.ball == null:
		return
	var kick_seq: int = int(_state.ext.get("kick_seq", 0))
	if kick_seq != _resolved_kick_seq:
		_gk_save_resolved = false
	if not _state.ball.owner_player_id.is_empty():
		_gk_save_resolved = false
		_resolved_kick_seq = kick_seq
		return
	if _gk_save_resolved:
		return
	for player: PlayerMatchData in _state.players:
		if player.role_group != "GK":
			continue
		var half_number: int = _flow.get_half_number()
		var attacks_up: bool = (
			MatchSides.attack_direction(player.team_id, _config, half_number) < 0.0
		)
		var own_goal_y: float = _config.tuning.pitch_length_m if attacks_up else 0.0
		var ball_speed: float = _state.ball.velocity.length()
		if ball_speed < DuelResolver.MIN_SHOT_SPEED_MPS:
			continue
		if player.position.distance_to(_state.ball.position) > _config.tuning.gk_save_reach_m:
			continue
		var to_goal: Vector2 = Vector2(
			_config.tuning.pitch_width_m * 0.5 - _state.ball.position.x,
			own_goal_y - _state.ball.position.y,
		)
		if to_goal.normalized().dot(_state.ball.velocity.normalized()) <= 0.4:
			continue
		_gk_save_resolved = true
		_resolved_kick_seq = kick_seq
		var gk_data: PlayerData = _find_roster_player(player.player_id)
		var outcome: String = _duel_resolver.resolve_gk_save(
			player, gk_data, _state.ball, _config.tuning, _rng
		)
		if outcome == "none":
			return
		var stats: TeamMatchStatsData = _team_stats(player.team_id)
		stats.saves += 1
		if outcome == "catch":
			_state.ball.owner_player_id = player.player_id
			_state.ball.last_touch_player_id = player.player_id
			_state.ball.last_touch_team_id = player.team_id
			_state.ball.velocity = Vector2.ZERO
			_state.ball.kick_cooldown_ticks = 0
		else:
			var lateral: float = _rng.ball.randf_range(-3.0, 3.0)
			var away_y: float = absf(_state.ball.velocity.y) * 0.4
			_state.ball.velocity = Vector2(
				_state.ball.velocity.x * 0.25 + lateral,
				away_y if own_goal_y == 0.0 else -away_y,
			)
			_state.ball.owner_player_id = ""
			_state.ball.last_touch_player_id = player.player_id
			_state.ball.last_touch_team_id = player.team_id
		var brain: PlayerBrainState = _brains.get(player.player_id)
		if brain != null:
			brain.fsm_state = "gk_hold"
			brain.current_intent = "gk_hold"
			brain.target_position = player.position
		return


func _update_pending_pass() -> void:
	var pending_variant: Variant = _state.ext.get("pending_pass", null)
	if not pending_variant is Dictionary:
		return
	var pending: Dictionary = pending_variant
	var owner: PlayerMatchData = _find_player(_state.ball.owner_player_id)
	if owner != null:
		if owner.team_id == str(pending.get("team_id", "")):
			_team_stats(owner.team_id).passes_completed += 1
		_state.ext.erase("pending_pass")
		return
	if _state.tick_index > int(pending.get("expiry_tick", 0)):
		_state.ext.erase("pending_pass")


func _init_brains(half_number: int) -> void:
	_brains.clear()
	for player: PlayerMatchData in _state.players:
		var brain: PlayerBrainState = PlayerBrainState.new()
		var anchor: Vector2 = _player_steer.formation_anchor(player.player_id, _config, half_number)
		brain.reset(anchor)
		_brains[player.player_id] = brain
		player.intent = ""
		player.target_position = anchor


func _reset_for_kickoff() -> void:
	var half_number: int = _flow.get_half_number()
	_player_steer.reset_positions(_state.players, _config, half_number)
	for player: PlayerMatchData in _state.players:
		var brain: PlayerBrainState = _brains.get(player.player_id)
		if brain == null:
			continue
		var anchor: Vector2 = _player_steer.formation_anchor(player.player_id, _config, half_number)
		brain.reset(anchor)
		player.intent = ""
		player.target_position = anchor
	_state.ext.erase("pending_pass")
	_team_contexts.clear()
	var center: Vector2 = Vector2(
		_config.tuning.pitch_width_m * 0.5, _config.tuning.pitch_length_m * 0.5
	)
	_state.ball.position = center
	_state.ball.velocity = Vector2.ZERO
	_state.ball.kick_cooldown_ticks = 0
	var kicker_id: String = _player_steer.assign_kickoff_kicker(
		_state.players, _config, _kickoff_team_id, half_number
	)
	_state.ball.owner_player_id = kicker_id
	_state.ball.last_touch_player_id = kicker_id
	_state.ball.last_touch_team_id = _kickoff_team_id
	_state.possession_team_id = _kickoff_team_id
	_gk_save_resolved = false
	_resolved_kick_seq = int(_state.ext.get("kick_seq", 0))


func _sync_snapshot_fields() -> void:
	for player: PlayerMatchData in _state.players:
		var brain: PlayerBrainState = _brains.get(player.player_id)
		if brain == null:
			continue
		player.intent = brain.current_intent
		player.target_position = brain.target_position
		# Goalkeepers skip PlayerSteer, so GoalkeeperLogic would otherwise hide
		# the kick state for distribute_short/distribute_clear intents.
		if player.role_group == "GK" and brain.fsm_state in PlayerFsm.GK_KICK_INTENTS:
			player.state = "kick"


func _update_possession_stats() -> void:
	var active_team: String = ""
	if not _state.ball.owner_player_id.is_empty():
		var owner: PlayerMatchData = _find_player(_state.ball.owner_player_id)
		if owner != null:
			active_team = owner.team_id
	elif not _state.ball.last_touch_team_id.is_empty():
		active_team = _state.ball.last_touch_team_id

	if active_team.is_empty():
		return
	_state.possession_team_id = active_team
	_total_play_ticks += 1
	if active_team == _config.home_club_id:
		_home_possession_ticks += 1
	elif active_team == _config.away_club_id:
		_away_possession_ticks += 1
	_state.home_stats.possession_percent = (
		float(_home_possession_ticks) / float(_total_play_ticks) * 100.0
	)
	_state.away_stats.possession_percent = (
		float(_away_possession_ticks) / float(_total_play_ticks) * 100.0
	)


func _resolve_scorer_id(scoring_team_id: String) -> String:
	if not _state.ball.owner_player_id.is_empty():
		var owner: PlayerMatchData = _find_player(_state.ball.owner_player_id)
		if owner != null and owner.team_id == scoring_team_id:
			return owner.player_id
	if not _state.ball.last_touch_player_id.is_empty():
		var last_touch: PlayerMatchData = _find_player(_state.ball.last_touch_player_id)
		if last_touch != null and last_touch.team_id == scoring_team_id:
			return last_touch.player_id
	var chosen_id: String = ""
	var best_dist_sq: float = INF
	for player: PlayerMatchData in _state.players:
		if player.team_id != scoring_team_id:
			continue
		var dist_sq: float = player.position.distance_squared_to(_state.ball.position)
		if dist_sq < best_dist_sq or (dist_sq == best_dist_sq and player.player_id < chosen_id):
			best_dist_sq = dist_sq
			chosen_id = player.player_id
	return chosen_id


func _find_player(player_id: String) -> PlayerMatchData:
	if player_id.is_empty():
		return null
	for player: PlayerMatchData in _state.players:
		if player.player_id == player_id:
			return player
	return null


func _find_roster_player(player_id: String) -> PlayerData:
	for roster_player: PlayerData in _config.home_club.players:
		if roster_player.id == player_id:
			return roster_player
	for roster_player: PlayerData in _config.away_club.players:
		if roster_player.id == player_id:
			return roster_player
	return null


func _team_stats(team_id: String) -> TeamMatchStatsData:
	return _state.home_stats if team_id == _config.home_club_id else _state.away_stats

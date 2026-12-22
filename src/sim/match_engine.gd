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
var _stats_tracker: MatchStatsTracker = MatchStatsTracker.new()
var _team_contexts: Dictionary = {}
var _brains: Dictionary = {}
var _active_lineup_home: Array[String] = []
var _active_lineup_away: Array[String] = []
var _substitution_history: Array[SubstitutionCommand] = []
var _halftime_sub_events: Array[MatchEventData] = []
var _gk_save_resolved: bool = false
var _resolved_kick_seq: int = -1
var _kickoff_team_id: String = ""
var _home_possession_ticks: int = 0
var _away_possession_ticks: int = 0
var _total_play_ticks: int = 0
var _debug_capture_enabled: bool = false
var _ai_tick_index: int = 0
var _latest_debug_snapshot: AiDebugSnapshotData = null
var _pending_debug_log_entries: Array[DiagnosticLogEntryData] = []
var _kickoff_home_formation_id: String = ""
var _kickoff_away_formation_id: String = ""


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
	_state.pending_subs.clear()
	_substitution_history.clear()
	_halftime_sub_events.clear()
	_active_lineup_home = _extract_lineup(_config.home_setup)
	_active_lineup_away = _extract_lineup(_config.away_setup)
	_home_possession_ticks = 0
	_away_possession_ticks = 0
	_total_play_ticks = 0
	_ai_tick_index = 0
	_latest_debug_snapshot = null
	_pending_debug_log_entries.clear()
	_kickoff_home_formation_id = (
		_config.home_formation.id if _config.home_formation != null else ""
	)
	_kickoff_away_formation_id = (
		_config.away_formation.id if _config.away_formation != null else ""
	)

	_flow.initialize(_state)
	_state.players = _player_steer.create_players(_config, 1)
	_stats_tracker.initialize(_state)
	_init_brains(1)
	_player_fsm.set_brains(_brains)
	_player_fsm.set_stats_tracker(_stats_tracker)
	_kickoff_team_id = _config.home_club_id
	_reset_for_kickoff()
	return _state


func get_state() -> MatchStateData:
	return _state


func set_debug_capture_enabled(enabled: bool) -> void:
	_debug_capture_enabled = enabled
	if not enabled:
		_latest_debug_snapshot = null


func is_debug_capture_enabled() -> bool:
	return _debug_capture_enabled


func get_ai_debug_snapshot() -> AiDebugSnapshotData:
	return _latest_debug_snapshot if _debug_capture_enabled else null


func consume_debug_log_entries() -> Array[DiagnosticLogEntryData]:
	var flushed: Array[DiagnosticLogEntryData] = _pending_debug_log_entries.duplicate()
	_pending_debug_log_entries.clear()
	return flushed


func get_kickoff_formation_id(side: String) -> String:
	return _kickoff_home_formation_id if side == "home" else _kickoff_away_formation_id


func get_active_config() -> MatchConfigData:
	return _config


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

	if _state.phase == "full_time":
		_state.pending_subs.clear()
		_stats_tracker.update_ratings(_state)
		_stats_tracker.record_events(events)
		return events

	if _state.phase == "half_time":
		_execute_pending_substitutions(events)
		_stats_tracker.update_ratings(_state)
		_stats_tracker.record_events(events)
		return events

	if previous_phase == "goal_scored" and _state.phase == "kickoff_ready":
		_execute_pending_substitutions(events)
		_reset_for_kickoff()
		_sync_snapshot_fields()
		_stats_tracker.record_events(events)
		return events

	if _state.phase == "first_half" or _state.phase == "second_half":
		_stats_tracker.accumulate_minutes(_state, _config.tuning.half_duration_sec, delta_seconds)
		if ai_ticked:
			_run_ai_tick()
			_maybe_queue_away_fatigue_sub()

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
			_stats_tracker.clear_assist_chain()
			_execute_pending_substitutions(events)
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
				_stats_tracker.record_goal(scoring_team_id, scorer_id, _state.players)
				if goal_event != null:
					events.append(goal_event)
	elif _state.phase == "throw_in" or _state.phase == "corner" or _state.phase == "goal_kick":
		_stats_tracker.accumulate_minutes(_state, _config.tuning.half_duration_sec, delta_seconds)
		_execute_pending_substitutions(events)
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

	if not events.is_empty():
		_stats_tracker.record_events(events)
	if ai_ticked:
		_stats_tracker.update_ratings(_state)
	return events


func resume_from_halftime() -> bool:
	if _state == null:
		return false
	if not _flow.resume_from_halftime(_state):
		return false
	_halftime_sub_events.clear()
	_execute_pending_substitutions(_halftime_sub_events)
	if not _halftime_sub_events.is_empty():
		_stats_tracker.record_events(_halftime_sub_events)
	_kickoff_team_id = _config.away_club_id
	_reset_for_kickoff()
	return true


func consume_halftime_sub_events() -> Array[MatchEventData]:
	var flushed: Array[MatchEventData] = _halftime_sub_events.duplicate()
	_halftime_sub_events.clear()
	return flushed


func get_active_setup(team_id: String) -> TacticalSetupData:
	if _config == null:
		return null
	if team_id == "home" and _config.home_setup != null:
		return _config.home_setup.clone()
	if team_id == "away" and _config.away_setup != null:
		return _config.away_setup.clone()
	return null


func apply_tactical_change(
	command: TacticalChangeCommand, formation: FormationData = null
) -> Array[String]:
	if _state == null or _config == null or _config.tuning == null:
		return ["match engine is not initialized"]
	if _state.phase == "full_time":
		return ["cannot change tactics after full time"]
	if command == null:
		return ["tactical change command is required"]
	if command.team_id != "home" and command.team_id != "away":
		return ["tactical change team id must be home or away"]
	var current_setup: TacticalSetupData = (
		_config.home_setup if command.team_id == "home" else _config.away_setup
	)
	var errors: Array[String] = command.validate(_state, current_setup, _config.tuning)
	if formation != null:
		if command.new_setup == null or formation.id != command.new_setup.formation_id:
			errors.append("formation id does not match tactical setup")
		if formation.slots.size() != 11:
			errors.append("formation must define 11 slots")
	if not errors.is_empty():
		return errors

	var updated_setup: TacticalSetupData = command.new_setup.clone()
	if command.team_id == "home":
		_config.home_setup = updated_setup
		if formation != null:
			_config.home_formation = formation.clone()
	else:
		_config.away_setup = updated_setup
		if formation != null:
			_config.away_formation = formation.clone()

	var half_number: int = _flow.get_half_number()
	for slot: TacticalSlotData in updated_setup.slots:
		var match_player: PlayerMatchData = _find_player(slot.player_id)
		if match_player != null:
			match_player.role_group = PlayerSteer.role_group_for_code(slot.position_code)
		var brain: PlayerBrainState = _brains.get(slot.player_id)
		if brain != null:
			brain.anchor_position = _player_steer.formation_anchor(
				slot.player_id, _config, half_number
			)
	return []


func queue_substitution(command: SubstitutionCommand) -> Array[String]:
	if _state == null or _config == null or _config.tuning == null:
		return ["match engine is not initialized"]
	if _state.phase == "full_time":
		return ["cannot queue substitution after full time"]
	if command == null:
		return ["substitution command is required"]
	if command.team_id != "home" and command.team_id != "away":
		return ["substitution team id must be home or away"]
	var setup: TacticalSetupData = (
		_config.home_setup if command.team_id == "home" else _config.away_setup
	)
	var lineup: Array[String] = (
		_active_lineup_home if command.team_id == "home" else _active_lineup_away
	)
	var errors: Array[String] = command.validate(
		_state, setup, _config.tuning, lineup, _substitution_history, _state.pending_subs
	)
	if not errors.is_empty():
		return errors
	var copy: SubstitutionCommand = SubstitutionCommand.new()
	copy.team_id = command.team_id
	copy.out_player_id = command.out_player_id
	copy.in_player_id = command.in_player_id
	_state.pending_subs.append(copy)
	return []


func cancel_pending_substitution(team_id: String, out_player_id: String) -> bool:
	if _state == null or out_player_id.is_empty():
		return false
	if team_id != "home" and team_id != "away":
		return false
	for i: int in range(_state.pending_subs.size() - 1, -1, -1):
		var sub: SubstitutionCommand = _state.pending_subs[i]
		if sub != null and sub.team_id == team_id and sub.out_player_id == out_player_id:
			_state.pending_subs.remove_at(i)
			return true
	return false


func build_match_report() -> MatchReportData:
	return _stats_tracker.build_match_report(_state, _config)


func _run_ai_tick() -> void:
	_ai_tick_index += 1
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
	var debug_players: Array[PlayerAiDebugData] = []
	for player: PlayerMatchData in _state.players:
		var brain: PlayerBrainState = _brains[player.player_id]
		var frame: PerceptionFrame = frames[player.player_id]
		if brain.stagger_ticks > 0:
			if _debug_capture_enabled:
				debug_players.append(
					_build_player_debug_data(player, brain, frame, brain.current_intent, null)
				)
			continue
		var team_context: TeamTacticsContext = _team_contexts.get(player.team_id)
		var is_primary_presser: bool = (
			team_context != null and team_context.primary_presser_id == player.player_id
		)
		var roster_player: PlayerData = _find_roster_player(player.player_id)
		var team_marks: Dictionary = claimed_marks.get(player.team_id, {})
		var previous_intent: String = brain.current_intent
		var previous_pass_target_id: String = brain.pass_target_id
		var debug_trace: AiDebugTraceData = (
			AiDebugTraceData.new() if _debug_capture_enabled else null
		)
		var decision: Dictionary = _utility_ai.choose_action(
			player,
			roster_player,
			brain,
			frame,
			_state,
			_config,
			is_primary_presser,
			team_marks,
			team_context,
			debug_trace
		)
		if str(decision.get("intent", "")) == "mark":
			var target_id: String = str(decision.get("target_player_id", ""))
			if not target_id.is_empty():
				team_marks[target_id] = true
		_player_fsm.apply_decision(player, brain, decision, _state, _config, _rng)
		if _debug_capture_enabled:
			debug_players.append(
				_build_player_debug_data(player, brain, frame, previous_intent, debug_trace)
			)
			if (
				brain.current_intent != previous_intent
				or brain.pass_target_id != previous_pass_target_id
			):
				_record_ai_change(
					player, brain, previous_intent, previous_pass_target_id, debug_trace
				)

	_goalkeeper_logic.update_targets(_state.players, _state.ball, _config, _flow.get_half_number())
	if _debug_capture_enabled:
		var snapshot: AiDebugSnapshotData = AiDebugSnapshotData.new()
		snapshot.tick_index = _state.tick_index
		snapshot.ai_tick_index = _ai_tick_index
		snapshot.clock_seconds = _state.clock_seconds
		snapshot.half_number = _flow.get_half_number()
		snapshot.phase = _state.phase
		snapshot.players = debug_players
		snapshot.teams = [
			_build_team_debug_data(_team_contexts.get(_config.home_club_id)),
			_build_team_debug_data(_team_contexts.get(_config.away_club_id)),
		]
		_latest_debug_snapshot = snapshot


func _build_player_debug_data(
	player: PlayerMatchData,
	brain: PlayerBrainState,
	frame: PerceptionFrame,
	previous_intent: String,
	debug_trace: AiDebugTraceData
) -> PlayerAiDebugData:
	var data: PlayerAiDebugData = PlayerAiDebugData.new()
	data.player_id = player.player_id
	data.team_id = player.team_id
	data.position = player.position
	data.facing_dir = frame.facing_dir
	data.fsm_state = brain.fsm_state
	data.intent = brain.current_intent
	data.previous_intent = previous_intent
	data.target_position = brain.target_position
	data.pass_target_id = brain.pass_target_id
	data.vision_cone_half_deg = frame.vision_cone_half_deg
	data.vision_range_m = frame.vision_range_m
	data.awareness_radius_m = frame.awareness_radius_m
	data.ball_visible = frame.ball_visible
	data.ball_memory_age_sec = brain.ball_memory_age_sec
	data.pressure_score = frame.pressure_score
	data.nearest_opponent_dist_m = frame.nearest_opponent_dist_m
	data.stamina = player.stamina
	data.stagger_ticks = brain.stagger_ticks
	if debug_trace != null:
		data.winning_score = debug_trace.winning_score
		data.hysteresis_bonus = debug_trace.hysteresis_bonus
		data.commit_locked = debug_trace.commit_locked
		data.utility_scores = debug_trace.utility_scores.duplicate(true)
		data.candidate_passes = debug_trace.candidate_passes.duplicate(true)
	return data


func _build_team_debug_data(context: TeamTacticsContext) -> TeamTacticsDebugData:
	var data: TeamTacticsDebugData = TeamTacticsDebugData.new()
	if context == null:
		return data
	data.team_id = context.team_id
	data.phase = context.phase
	data.ball_zone_progress = context.ball_zone_progress
	data.defensive_line_y = context.defensive_line_y
	data.pressing_trigger_active = context.pressing_trigger_active
	data.primary_presser_id = context.primary_presser_id
	data.cover_targets = context.cover_targets.duplicate(true)
	data.overlap_runner_id = context.overlap_runner_id
	data.overlap_target = context.overlap_target
	data.third_man_runner_id = context.third_man_runner_id
	data.third_man_target = context.third_man_target
	data.dynamic_anchors = context.dynamic_anchors.duplicate(true)
	return data


func _record_ai_change(
	player: PlayerMatchData,
	brain: PlayerBrainState,
	previous_intent: String,
	previous_pass_target_id: String,
	debug_trace: AiDebugTraceData
) -> void:
	var entry: DiagnosticLogEntryData = DiagnosticLogEntryData.new()
	entry.tick_index = _state.tick_index
	entry.half_number = _flow.get_half_number()
	entry.clock_seconds = _state.clock_seconds
	entry.category = "ai_change"
	entry.level = "info"
	entry.team_id = player.team_id
	entry.player_id = player.player_id
	entry.message = "%s -> %s" % [previous_intent, brain.current_intent]
	entry.payload = {
		"previous_intent": previous_intent,
		"intent": brain.current_intent,
		"previous_pass_target_id": previous_pass_target_id,
		"pass_target_id": brain.pass_target_id,
		"winning_score": debug_trace.winning_score if debug_trace != null else 0.0,
		"commit_locked": debug_trace.commit_locked if debug_trace != null else false,
	}
	_pending_debug_log_entries.append(entry)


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
		_stats_tracker.record_save(player.player_id)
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
		var passer_team_id: String = str(pending.get("team_id", ""))
		var passer_id: String = str(pending.get("passer_id", ""))
		if owner.team_id == passer_team_id and owner.player_id != passer_id:
			_team_stats(owner.team_id).passes_completed += 1
			_stats_tracker.record_pass_completed(passer_id, owner.player_id, owner.team_id)
		elif owner.team_id != passer_team_id:
			_stats_tracker.clear_assist_chain()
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
	_stats_tracker.clear_assist_chain()
	_team_contexts.clear()
	_latest_debug_snapshot = null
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
			var last_passer_team: String = _stats_tracker.get_last_passer_team_id()
			if not last_passer_team.is_empty() and owner.team_id != last_passer_team:
				_stats_tracker.clear_assist_chain()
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


func _extract_lineup(setup: TacticalSetupData) -> Array[String]:
	var lineup: Array[String] = []
	if setup == null:
		return lineup
	for slot: TacticalSlotData in setup.slots:
		lineup.append(slot.player_id)
	return lineup


func _execute_pending_substitutions(events: Array[MatchEventData]) -> void:
	if _state == null or _state.pending_subs.is_empty():
		return
	var queued: Array[SubstitutionCommand] = _state.pending_subs.duplicate()
	_state.pending_subs.clear()
	for sub: SubstitutionCommand in queued:
		if sub != null:
			_execute_single_substitution(sub, events)


func _execute_single_substitution(sub: SubstitutionCommand, events: Array[MatchEventData]) -> void:
	var out_index: int = -1
	var out_player: PlayerMatchData = null
	for i: int in range(_state.players.size()):
		if _state.players[i].player_id == sub.out_player_id:
			out_index = i
			out_player = _state.players[i]
			break
	if out_player == null:
		return
	var in_roster_player: PlayerData = _find_roster_player(sub.in_player_id)
	if in_roster_player == null:
		return
	var is_home: bool = sub.team_id == "home"
	var setup: TacticalSetupData = _config.home_setup if is_home else _config.away_setup
	var lineup: Array[String] = _active_lineup_home if is_home else _active_lineup_away
	for slot: TacticalSlotData in setup.slots:
		if slot.player_id == sub.out_player_id:
			slot.player_id = sub.in_player_id
			break
	setup.bench_player_ids.erase(sub.in_player_id)
	for i: int in range(lineup.size()):
		if lineup[i] == sub.out_player_id:
			lineup[i] = sub.in_player_id
			break
	_player_steer.register_player_attrs(in_roster_player)

	var in_match_player: PlayerMatchData = PlayerMatchData.new()
	in_match_player.player_id = in_roster_player.id
	in_match_player.team_id = out_player.team_id
	in_match_player.shirt_number = in_roster_player.shirt_number
	in_match_player.role_group = out_player.role_group
	in_match_player.position = out_player.position
	in_match_player.velocity = Vector2.ZERO
	in_match_player.facing_dir = out_player.facing_dir
	in_match_player.stamina = 100.0
	in_match_player.state = "hold_shape"
	in_match_player.intent = ""
	in_match_player.target_position = out_player.position
	_state.players[out_index] = in_match_player

	var old_brain: PlayerBrainState = _brains.get(sub.out_player_id)
	_brains.erase(sub.out_player_id)
	var new_brain: PlayerBrainState = PlayerBrainState.new()
	var anchor: Vector2 = _player_steer.formation_anchor(
		sub.in_player_id, _config, _flow.get_half_number()
	)
	new_brain.reset(anchor)
	if old_brain != null:
		new_brain.target_position = old_brain.target_position
	_brains[sub.in_player_id] = new_brain
	_goalkeeper_logic.clear_target(sub.out_player_id)

	if _state.set_piece != null and _state.set_piece.taker_player_id == sub.out_player_id:
		_state.set_piece.taker_player_id = sub.in_player_id
	if _state.ball != null:
		if _state.ball.owner_player_id == sub.out_player_id:
			_state.ball.owner_player_id = sub.in_player_id
		if _state.ball.last_touch_player_id == sub.out_player_id:
			_state.ball.last_touch_player_id = sub.in_player_id

	if is_home:
		_state.subs_used_home += 1
	else:
		_state.subs_used_away += 1
	_substitution_history.append(sub)
	_stats_tracker.record_substitution(sub.in_player_id, in_match_player.team_id, _state)

	var event: MatchEventData = MatchEventData.new()
	event.event_id = _flow.allocate_event_id()
	event.tick_index = _state.tick_index
	event.half = _flow.get_half_number()
	event.match_minute = int(
		floor(
			(float(event.half - 1) * _config.tuning.half_duration_sec + _state.clock_seconds) / 60.0
		)
	)
	event.event_type = "substitution"
	event.team_id = in_match_player.team_id
	event.primary_player_id = sub.in_player_id
	event.secondary_player_id = sub.out_player_id
	event.pitch_pos = out_player.position
	events.append(event)


func _maybe_queue_away_fatigue_sub() -> void:
	if _state.phase != "second_half" or _config.tuning.half_duration_sec <= 0.0:
		return
	var elapsed_ratio: float = (
		(
			float(_flow.get_half_number() - 1) * _config.tuning.half_duration_sec
			+ _state.clock_seconds
		)
		/ (_config.tuning.half_duration_sec * 2.0)
	)
	if elapsed_ratio < _config.tuning.ai_sub_minute_ratio:
		return
	var pending_away: int = 0
	var pending_out_ids: Dictionary = {}
	var pending_in_ids: Dictionary = {}
	for pending: SubstitutionCommand in _state.pending_subs:
		if pending != null and pending.team_id == "away":
			pending_away += 1
			pending_out_ids[pending.out_player_id] = true
			pending_in_ids[pending.in_player_id] = true
	if _state.subs_used_away + pending_away >= _config.tuning.max_substitutions:
		return

	var out_candidate: PlayerMatchData = _pick_away_fatigue_candidate(pending_out_ids)
	if out_candidate == null:
		return
	var in_candidate_id: String = _pick_away_bench_replacement(
		out_candidate.role_group, pending_in_ids
	)
	if in_candidate_id.is_empty():
		return
	var cmd: SubstitutionCommand = SubstitutionCommand.new()
	cmd.team_id = "away"
	cmd.out_player_id = out_candidate.player_id
	cmd.in_player_id = in_candidate_id
	queue_substitution(cmd)


func _pick_away_fatigue_candidate(pending_out_ids: Dictionary) -> PlayerMatchData:
	var slot_by_id: Dictionary = {}
	for slot: TacticalSlotData in _config.away_setup.slots:
		slot_by_id[slot.player_id] = slot.slot_index
	var best_player: PlayerMatchData = null
	var best_slot: int = 999
	for player: PlayerMatchData in _state.players:
		if player.team_id != _config.away_club_id or player.role_group == "GK":
			continue
		if pending_out_ids.has(player.player_id):
			continue
		if player.stamina >= _config.tuning.ai_sub_stamina_threshold:
			continue
		var slot_idx: int = int(slot_by_id.get(player.player_id, 999))
		if best_player == null:
			best_player = player
			best_slot = slot_idx
		elif player.stamina < best_player.stamina:
			best_player = player
			best_slot = slot_idx
		elif is_equal_approx(player.stamina, best_player.stamina):
			if (
				slot_idx < best_slot
				or (slot_idx == best_slot and player.player_id < best_player.player_id)
			):
				best_player = player
				best_slot = slot_idx
	return best_player


func _pick_away_bench_replacement(target_role_group: String, pending_in_ids: Dictionary) -> String:
	var subbed_in: Dictionary = {}
	for past: SubstitutionCommand in _substitution_history:
		if past != null and past.team_id == "away":
			subbed_in[past.in_player_id] = true
	var fallback_id: String = ""
	for bench_id: String in _config.away_setup.bench_player_ids:
		if subbed_in.has(bench_id) or pending_in_ids.has(bench_id):
			continue
		if _active_lineup_away.has(bench_id):
			continue
		var roster_player: PlayerData = _find_roster_player(bench_id)
		if roster_player == null or roster_player.natural_position == "GK":
			continue
		var group: String = PlayerSteer.role_group_for_code(roster_player.natural_position)
		if group == target_role_group:
			return bench_id
		if fallback_id.is_empty():
			fallback_id = bench_id
	return fallback_id

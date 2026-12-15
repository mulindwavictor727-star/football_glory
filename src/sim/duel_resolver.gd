class_name DuelResolver
extends RefCounted

## Deterministic one on one ball challenges and goalkeeper shot saves.
## All randomness flows through the provided MatchRng streams only.

const MIN_SHOT_SPEED_MPS: float = 8.0
const TACKLE_PRESS_WEIGHT: float = 0.6
const TACKLE_PRESS_STRENGTH_WEIGHT: float = 0.25
const TACKLE_PRESS_COMPOSURE_WEIGHT: float = 0.15
const TACKLE_RESIST_DRIBBLE_WEIGHT: float = 0.55
const TACKLE_RESIST_COMPOSURE_WEIGHT: float = 0.25
const TACKLE_RESIST_STRENGTH_WEIGHT: float = 0.2
const GK_SAVE_BASE_PROB: float = 0.45
const GK_SAVE_REFLEXES_SCALE: float = 0.005
const GK_SAVE_HANDLING_SCALE: float = 0.004
const GK_SAVE_SPEED_PENALTY: float = 0.003
const GK_CATCH_BASE_PROB: float = 0.35
const GK_CATCH_HANDLING_SCALE: float = 0.006
const GK_CATCH_REFLEXES_SCALE: float = 0.002


func resolve_tackle(
	challenger: PlayerMatchData,
	carrier: PlayerMatchData,
	challenger_data: PlayerData,
	carrier_data: PlayerData,
	_tuning: MatchTuningData,
	rng: MatchRng
) -> bool:
	if (
		challenger == null
		or carrier == null
		or challenger_data == null
		or carrier_data == null
		or rng == null
	):
		return false
	var press_skill: float = (
		float(challenger_data.outfield_attrs.tackling) * TACKLE_PRESS_WEIGHT
		+ float(challenger_data.outfield_attrs.strength) * TACKLE_PRESS_STRENGTH_WEIGHT
		+ float(challenger_data.outfield_attrs.composure) * TACKLE_PRESS_COMPOSURE_WEIGHT
	)
	var resist_skill: float = (
		float(carrier_data.outfield_attrs.dribbling) * TACKLE_RESIST_DRIBBLE_WEIGHT
		+ float(carrier_data.outfield_attrs.composure) * TACKLE_RESIST_COMPOSURE_WEIGHT
		+ float(carrier_data.outfield_attrs.strength) * TACKLE_RESIST_STRENGTH_WEIGHT
	)
	var win_prob: float = clampf(0.5 + (press_skill - resist_skill) * 0.008, 0.05, 0.95)
	return rng.ball.randf() < win_prob


func resolve_gk_save(
	gk_player: PlayerMatchData,
	gk_data: PlayerData,
	ball: BallSnapshotData,
	tuning: MatchTuningData,
	rng: MatchRng
) -> String:
	if gk_player == null or gk_data == null or ball == null or tuning == null or rng == null:
		return "none"
	var ball_speed: float = ball.velocity.length()
	if ball_speed < MIN_SHOT_SPEED_MPS:
		return "none"
	if gk_player.position.distance_to(ball.position) > tuning.gk_save_reach_m:
		return "none"
	var reflexes: float = float(gk_data.gk_attrs.reflexes)
	var handling: float = float(gk_data.gk_attrs.handling)
	var save_prob: float = clampf(
		(
			GK_SAVE_BASE_PROB
			+ (reflexes - 50.0) * GK_SAVE_REFLEXES_SCALE
			+ (handling - 50.0) * GK_SAVE_HANDLING_SCALE
			- ball_speed * GK_SAVE_SPEED_PENALTY
		),
		0.1,
		0.95,
	)
	if rng.ball.randf() >= save_prob:
		return "none"
	var catch_prob: float = clampf(
		(
			GK_CATCH_BASE_PROB
			+ (handling - 50.0) * GK_CATCH_HANDLING_SCALE
			+ (reflexes - 50.0) * GK_CATCH_REFLEXES_SCALE
		),
		0.1,
		0.9,
	)
	return "catch" if rng.ball.randf() < catch_prob else "parry"

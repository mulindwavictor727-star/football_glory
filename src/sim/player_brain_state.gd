class_name PlayerBrainState
extends RefCounted

## Private per player decision memory, keyed 1:1 by player_id inside MatchEngine.
## Holds short term perception memory, FSM state, hysteresis cooldowns, and the
## last chosen intent so Utility AI can avoid oscillating between ticks.

var memory_positions: Dictionary = {}
var memory_ages_sec: Dictionary = {}
var ball_last_seen_pos: Vector2 = Vector2.ZERO
var ball_last_seen_vel: Vector2 = Vector2.ZERO
var ball_memory_age_sec: float = 0.0
var ball_last_seen_valid: bool = false
var action_cooldown_ticks: int = 0
var tackle_cooldown_ticks: int = 0
var stagger_ticks: int = 0
var fsm_state: String = "hold_shape"
var current_intent: String = ""
var target_position: Vector2 = Vector2.ZERO
var pass_target_id: String = ""
var anchor_position: Vector2 = Vector2.ZERO


func reset(anchor: Vector2) -> void:
	memory_positions.clear()
	memory_ages_sec.clear()
	ball_last_seen_pos = anchor
	ball_last_seen_vel = Vector2.ZERO
	ball_memory_age_sec = 0.0
	ball_last_seen_valid = false
	action_cooldown_ticks = 0
	tackle_cooldown_ticks = 0
	stagger_ticks = 0
	fsm_state = "hold_shape"
	current_intent = ""
	target_position = anchor
	pass_target_id = ""
	anchor_position = anchor

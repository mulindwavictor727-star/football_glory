class_name MatchRng
extends RefCounted

## Deterministic container holding isolated PCG32 streams for a single match.

var master_seed: int
var ai: RandomNumberGenerator
var ball: RandomNumberGenerator
var events: RandomNumberGenerator


func _init(seed_value: int = 1) -> void:
	master_seed = seed_value
	var master := RandomNumberGenerator.new()
	master.seed = seed_value

	ai = RandomNumberGenerator.new()
	ai.seed = (master.randi() << 32) | master.randi()

	ball = RandomNumberGenerator.new()
	ball.seed = (master.randi() << 32) | master.randi()

	events = RandomNumberGenerator.new()
	events.seed = (master.randi() << 32) | master.randi()

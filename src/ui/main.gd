extends Control

## Minimal UI shell that hosts MatchRunner and displays simulation ticks.

const DEFAULT_MATCH_SEED: int = 2026

var _match_runner: MatchRunner

@onready var _status_label: Label = $CenterContainer/StatusLabel


func _ready() -> void:
	UiInputConfig.register_default_actions()
	_match_runner = MatchRunner.new()
	_match_runner.name = "MatchRunner"
	add_child(_match_runner)
	_match_runner.initialize(DEFAULT_MATCH_SEED)
	_match_runner.tick_completed.connect(_on_tick_completed)
	_refresh_status()


func _process(delta: float) -> void:
	_match_runner.advance_frame(delta)


func _on_tick_completed(_tick_index: int, _ai_ticked: bool) -> void:
	_refresh_status()


func _refresh_status() -> void:
	var snap: Dictionary = _match_runner.get_snapshot()
	_status_label.text = (
		"Football Glory · Scaffold Ready\nSeed: %d · Sim Tick: %d · AI Tick: %d"
		% [int(snap["master_seed"]), int(snap["tick_count"]), int(snap["ai_tick_count"])]
	)

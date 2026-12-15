class_name TeamTacticsContext
extends RefCounted

## Transient per team tactical view rebuilt once per 10 Hz AI tick by
## TeamTactics. Carries the team phase, dynamic formation anchors, pressing
## assignments, and overlap runner targets that UtilityAi consumes. Never
## persisted; all positions are pitch meters.

var team_id: String = ""
var phase: String = "reset"
var ball_zone_progress: float = 0.5
var defensive_line_y: float = 0.0
var pressing_trigger_active: bool = false
var primary_presser_id: String = ""
var cover_targets: Dictionary = {}
var overlap_runner_id: String = ""
var overlap_target: Vector2 = Vector2.ZERO
var third_man_runner_id: String = ""
var third_man_target: Vector2 = Vector2.ZERO
var dynamic_anchors: Dictionary = {}


func reset() -> void:
	team_id = ""
	phase = "reset"
	ball_zone_progress = 0.5
	defensive_line_y = 0.0
	pressing_trigger_active = false
	primary_presser_id = ""
	cover_targets.clear()
	overlap_runner_id = ""
	overlap_target = Vector2.ZERO
	third_man_runner_id = ""
	third_man_target = Vector2.ZERO
	dynamic_anchors.clear()

class_name PerceptionFrame
extends RefCounted

## Transient per player view of the pitch built once per 10 Hz AI tick.
## Only contains what the player could realistically see this tick.

var visible_teammates: Array[PlayerMatchData] = []
var visible_opponents: Array[PlayerMatchData] = []
var nearest_opponent_dist_m: float = 9999.0
var pressure_score: float = 0.0
var open_space_dir: Vector2 = Vector2.ZERO
var ball_visible: bool = false
var known_ball_pos: Vector2 = Vector2.ZERO
var facing_dir: Vector2 = Vector2.UP
var vision_cone_half_deg: float = 0.0
var vision_range_m: float = 0.0
var awareness_radius_m: float = 0.0

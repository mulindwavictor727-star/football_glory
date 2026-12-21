class_name BallView
extends Node2D

## Draws the match ball at the node origin. PitchView owns positioning.

const BALL_RADIUS_PX: float = 7.0


func _draw() -> void:
	draw_circle(Vector2.ZERO, BALL_RADIUS_PX + 1.5, Color("#1c2733"))
	draw_circle(Vector2.ZERO, BALL_RADIUS_PX, Color("#f4f1e6"))
	var pentagon := PackedVector2Array()
	for index: int in range(5):
		var angle: float = -PI * 0.5 + TAU * float(index) / 5.0
		pentagon.append(Vector2(cos(angle), sin(angle)) * (BALL_RADIUS_PX * 0.55))
	draw_colored_polygon(pentagon, Color("#1c2733"))

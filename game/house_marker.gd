extends Node2D
## Brass house medallion over a painted door.
const DARK := Color("211720")
const LIGHT := Color("ffdc91")
var unlocked := true:
	set(value):
		if unlocked != value:
			unlocked = value
			queue_redraw()


func _draw() -> void:
	var tint := LIGHT if unlocked else Color("bda697")
	if unlocked:
		for i in range(6, 0, -1):
			draw_circle(Vector2.ZERO, 26 + i * 4, Color(1, 0.53, 0.12, 0.048))
		draw_set_transform(Vector2(0, 250), 0, Vector2(1, 0.19))
		for i in range(6, 0, -1):
			draw_circle(Vector2.ZERO, 14*i, Color(1, 0.63, 0.1, 0.06))
		draw_set_transform(Vector2.ZERO)
	draw_circle(Vector2.ZERO, 26, DARK, true, -1, true)
	draw_circle(Vector2.ZERO, 23, Color("9f5c27"), true, -1, true)
	draw_circle(Vector2.ZERO, 22, tint, false, 2, true)
	draw_circle(Vector2.ZERO, 19, Color("3d2722"), true, -1, true)
	draw_polyline(PackedVector2Array([Vector2(-13,0),Vector2(0,-11),Vector2(13,0)]), tint, 3.5, true)
	draw_rect(Rect2(-9,0,18,10), tint)
	draw_rect(Rect2(-3,3,6,8), DARK)

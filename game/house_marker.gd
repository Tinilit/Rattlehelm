extends Node2D
## Brass house medallion over a painted door.
const Backdrop := preload("res://game/depth_backdrop.gd")
const THRESHOLD := Backdrop.CURB - Backdrop.DOOR_CROWN
const DARK := Color("211720")
const LIGHT := Color("ffdc91")
var _shop := false
var _watchman := false
var _herbalist := false
var _smithy := false
var _church := false
var unlocked := true:
	set(value):
		if unlocked != value:
			unlocked = value
			queue_redraw()


func place(door: Vector2, shop := false, watchman := false, herbalist := false, smithy := false, church := false) -> void:
	_church = church
	_watchman = watchman
	_herbalist = herbalist
	_smithy = smithy
	_shop = shop
	queue_redraw()
	position = Vector2(door.x, Backdrop.DOOR_CROWN)


func hit_test(point: Vector2) -> bool:
	return Rect2(-70, -48, 140, THRESHOLD + 52).has_point(point)


func _draw() -> void:
	var tint := LIGHT if unlocked else Color("bda697")
	if unlocked:
		for i in range(6, 0, -1):
			draw_circle(Vector2.ZERO, 26 + i * 4, Color(1, 0.53, 0.12, 0.048))
		draw_set_transform(Vector2(0, THRESHOLD), 0, Vector2(1, 0.19))
		for i in range(6, 0, -1):
			draw_circle(Vector2.ZERO, 14*i, Color(1, 0.63, 0.1, 0.06))
		draw_set_transform(Vector2.ZERO)
	draw_circle(Vector2.ZERO, 26, DARK, true, -1, true)
	draw_circle(Vector2.ZERO, 23, Color("9f5c27"), true, -1, true)
	draw_circle(Vector2.ZERO, 22, tint, false, 2, true)
	draw_circle(Vector2.ZERO, 19, Color("3d2722"), true, -1, true)
	if _church:
		draw_cross(self, tint)
		return
	if _smithy:
		# Anvil and hammer.
		draw_colored_polygon(PackedVector2Array([Vector2(-15,-3), Vector2(14,-3), Vector2(14,1),
			Vector2(7,3), Vector2(5,7), Vector2(10,9), Vector2(10,12), Vector2(-8,12),
			Vector2(-8,9), Vector2(-3,7), Vector2(-5,3), Vector2(-11,1)]), tint)
		draw_set_transform(Vector2(-4,-10), -0.32)
		draw_rect(Rect2(-4,-4,8,8), tint)
		draw_rect(Rect2(3,-1.5,11,3), tint)
		return
	if _watchman:
		draw_colored_polygon(PackedVector2Array([Vector2(-11,-10),Vector2(11,-10),Vector2(10,3),
			Vector2(6,9),Vector2(0,14),Vector2(-6,9),Vector2(-10,3)]), tint)
		draw_line(Vector2(0,-7), Vector2(0,9), DARK, 3, true)
		draw_line(Vector2(-7,-3), Vector2(7,-3), DARK, 3, true)
		return
	if _herbalist:
		draw_circle(Vector2(-2,0), 13, tint, true, -1, true)
		draw_circle(Vector2(4,-4), 11, Color("3d2722"), true, -1, true)
		draw_colored_polygon(PackedVector2Array([Vector2(7,-11), Vector2(9,-5), Vector2(14,-3), Vector2(9,-1),
			Vector2(7,5), Vector2(5,-1), Vector2(0,-3), Vector2(5,-5)]), tint)
		return
	if _shop:
		draw_circle(Vector2.ZERO, 13, tint, true, -1, true)
		draw_circle(Vector2.ZERO, 10, Color("985224"), true, -1, true)
		draw_rect(Rect2(-2,-6,4,12), tint)
		return
	draw_polyline(PackedVector2Array([Vector2(-13,0),Vector2(0,-11),Vector2(13,0)]), tint, 3.5, true)
	draw_rect(Rect2(-9,0,18,10), tint)
	draw_rect(Rect2(-3,3,6,8), DARK)


static func draw_cross(canvas: Node2D, tint: Color) -> void:
	canvas.draw_rect(Rect2(-3,-13,6,27), tint)
	canvas.draw_rect(Rect2(-11,-7,22,6), tint)
	canvas.draw_circle(Vector2(0,-4), 4, Color("88361c"), true, -1, true)
	canvas.draw_circle(Vector2(0,-4), 2.5, Color("abedff"), true, -1, true)

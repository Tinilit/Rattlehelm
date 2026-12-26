extends Node2D
## One spark flies from the offhand to the center of the seal.
const AURA := preload("res://actors/demon/art/aura.png")
const FLARE := Color("f86dff")
const CORE := Color("fff6c8")
var _charge := 0.0
var _palm := Vector2.ZERO


func _init() -> void:
	z_as_relative = false
	z_index = 1


func charge(rig: EmberGuard, progress: float) -> void:
	_charge = progress
	_palm = to_local(rig.spell_origin(&"far"))
	show()
	queue_redraw()


func _draw() -> void:
	var flight := smoothstep(0.82, 1.0, _charge)
	var intensity := smoothstep(0.13, 0.52, _charge)
	var lift := Vector2.UP * (11 + 3 * sin(_charge * 20))
	var spark := (_palm + lift).lerp(Vector2.ZERO, flight) + Vector2.UP * sin(PI * flight) * 36
	var size := intensity * (5.0 + 1.5 * sin(27 * _charge))
	draw_texture_rect(AURA, Rect2(spark - Vector2.ONE * 26, Vector2.ONE * 52), false,
		Color(0.95, 0.14, 1, intensity))
	draw_circle(spark, size, FLARE, true, -1, true)
	draw_circle(spark, size * 0.6, CORE, true, -1, true)
	for j in 4:
		var ray := Vector2.UP.rotated(TAU * j / 4.0 + _charge * 5)
		draw_line(spark + ray * size, spark + ray * size * 1.8, Color(FLARE, intensity), 1.4, true)

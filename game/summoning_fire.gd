extends Node2D
## The seal stays under the cast. Only its two sparks fly above the actors.
const AURA := preload("res://actors/demon/art/aura.png")
const FLARE := Color("f86dff")
const CORE := Color("fff6c8")
var _charge := 0.0
var _palms := PackedVector2Array([Vector2.ZERO, Vector2.ZERO])


func _init() -> void:
	z_as_relative = false
	z_index = 1


func charge(rig: EmberGuard, progress: float) -> void:
	_charge = progress
	_palms[0] = to_local(rig.spell_origin(&"near"))
	_palms[1] = to_local(rig.spell_origin(&"far"))
	show()
	queue_redraw()


func _draw() -> void:
	var flight := smoothstep(0.82, 1.0, _charge)
	var intensity := smoothstep(0.13, 0.52, _charge)
	for i in 2:
		var from := _palms[i]
		var lift := Vector2(0, -11 - 3 * sin(_charge * 20 + i))
		var target := Vector2(-32 if i == 0 else 32, 0)
		var spark := (from + lift).lerp(target, flight) + Vector2.UP * sin(PI * flight) * 36
		var size := intensity * (5.0 + 1.5 * sin(27 * _charge + i))
		draw_texture_rect(AURA, Rect2(spark - Vector2.ONE * 26, Vector2.ONE * 52), false,
			Color(0.95, 0.14, 1, intensity))
		draw_circle(spark, size, FLARE, true, -1, true)
		draw_circle(spark, size * 0.6, CORE, true, -1, true)
		for j in 4:
			var ray := Vector2.UP.rotated(TAU * j / 4.0 + _charge * 5)
			draw_line(spark + ray * size, spark + ray * size * 1.8, Color(FLARE, intensity), 1.4, true)

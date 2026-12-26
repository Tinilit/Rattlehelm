extends Node2D
## One spark flies from the staff crystal to the center of the seal.
const AURA := preload("res://actors/demon/art/aura.png")
const FLARE := Color("f86dff")
const CORE := Color("fff6c8")
var _charge := 0.0
var _source := Vector2.ZERO


func _init() -> void:
	z_as_relative = false
	z_index = 1


func charge(rig: EmberGuard, progress: float) -> void:
	_charge = progress
	var origin := rig.ritual_origin()
	if not origin.is_finite():
		hide()
		return
	_source = to_local(origin)
	show()
	queue_redraw()


func _draw() -> void:
	var flight := smoothstep(0.82, 1.0, _charge)
	var intensity := smoothstep(0.13, 0.52, _charge)
	var spark := _source.lerp(Vector2.ZERO, flight) + Vector2.UP * sin(PI * flight) * 36
	# Keep the small core inside the gem until it leaves the staff.
	var bloom := smoothstep(0.0, 0.25, flight)
	var size := intensity * (lerpf(2.0, 5.0, bloom) + 0.65 * sin(27 * _charge))
	var radius := Vector2.ONE * lerpf(17.0, 26.0, bloom)
	draw_texture_rect(AURA, Rect2(spark - radius, radius * 2), false,
		Color(0.95, 0.14, 1, intensity * lerpf(0.72, 1.0, bloom)))
	draw_circle(spark, size, FLARE, true, -1, true)
	draw_circle(spark, size * 0.6, CORE, true, -1, true)
	for j in 4:
		var ray := Vector2.UP.rotated(TAU * j / 4.0 + _charge * 5)
		draw_line(spark + ray * size, spark + ray * size * 1.8, Color(FLARE, intensity), 1.4, true)

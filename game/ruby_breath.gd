extends Node2D
## The ruby powers the spell. The fire itself comes from the painted lips.
const Jet := preload("res://game/fire_jet.gd")
const Spells := preload("res://game/spell_book.gd")
const Cast := preload("res://actors/ember_guard/guard_cast.gd")

var gem := Vector2.ZERO
var mouth := Vector2.ZERO
var _direction := 1
var _distance := 0.0
var axis := Vector2.RIGHT
var _time := 0.0


func _init() -> void:
	hide()


static func reach(guard: EmberGuard) -> float:
	return Spells.BREATH_RANGE - absf(guard.breath_origin().x - guard.global_position.x)


func present(guard: EmberGuard, facing: int, time: float, direction: Vector2) -> void:
	if time >= Cast.EXHALE_END - 0.00001:
		hide()
		return
	_time = time - Cast.RELEASE
	_direction = facing
	gem = guard.ruby_center()
	mouth = guard.breath_origin()
	axis = direction
	_distance = reach(guard)
	show()
	queue_redraw()


func _level(_u: float) -> float:
	return 0.0


func _draw() -> void:
	var heat := smoothstep(-Cast.RELEASE, 0.0, _time)
	var fade := 1.0 - smoothstep(Spells.BREATH_LENGTH - 0.15, Spells.BREATH_LENGTH, _time)
	var pulse := heat * (0.9 + 0.10 * sin(25.0 * _time)) * fade
	draw_set_transform(to_local(gem), 0, Vector2(_direction, 1))
	var halo := Vector2.ONE * (22.0 + 32.0 * pulse)
	draw_texture_rect(Jet.AURA, Rect2(-halo, halo * 2.0), false, Color(1, 0.17, 0.03, pulse))
	draw_texture_rect(Jet.AURA, Rect2(-16, -16, 32, 32), false, Color(1.0, 0.68, 0.16, pulse))
	var glint := Color(1.0, 0.97, 0.74, pulse)
	draw_circle(Vector2.ZERO, 3.2 * pulse, glint, true, -1, true)
	for i in 4:
		var ray := Vector2.from_angle(0.42 + i * PI / 2)
		var width := ray.orthogonal() * 1.7
		draw_colored_polygon(PackedVector2Array([width, -width, ray * (5.0 + 12.0 * pulse)]), glint)
	for i in 8:
		var t := fposmod(_time * 2.2 + i * 0.378, 1.0)
		var p := Vector2.from_angle(i * 2.4 + t) * (8.0 + 14.0 * t) - Vector2(0, 11.0 * t)
		draw_circle(p, 1.25, Color(1, 0.75, 0.17, sin(t * PI) * pulse), true, -1, true)
	if _time < -0.00001 or fade <= 0.001:
		return
	draw_set_transform(to_local(mouth), axis.angle(), Vector2(1, _direction))
	draw_texture_rect(Jet.AURA, Rect2(-11, -14, 28, 28), false, Color(1, 0.49, 0.12, pulse * 0.56))
	# Round off the narrow root just inside the glowing lip.
	draw_circle(Vector2.ZERO, 2.6, Jet.FLAME[1], true, -1, true)
	draw_circle(Vector2.ZERO, 1.85, Jet.FLAME[3], true, -1, true)
	Jet.draw(self, _distance * fade, _distance, _time, _level, 2.0)

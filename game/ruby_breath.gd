extends Node2D
## The ruby powers the spell. The fire itself comes from the painted lips.
const Jet := preload("res://game/fire_jet.gd")
const Spells := preload("res://game/spell_book.gd")
const Cast := preload("res://actors/ember_guard/guard_cast.gd")

var gem := Vector2.ZERO
var mouth := Vector2.ZERO
var _direction := 1
var _distance := 0.0
var _descent := 0.0
var _time := 0.0


func _init() -> void:
	hide()


static func covers(offset: Vector2, facing: int) -> bool:
	var forward := offset.x * facing
	return forward >= 0.0 and forward <= Spells.BREATH_RANGE \
		and absf(offset.y) <= 25.0 + 40.0 * forward / Spells.BREATH_RANGE


func present(guard: EmberGuard, facing: int, time: float) -> void:
	if time >= Cast.EXHALE_END - 0.00001:
		hide()
		return
	_time = time - Cast.RELEASE
	_direction = facing
	gem = guard.ruby_center()
	mouth = guard.breath_origin()
	var feet := guard.global_position
	_distance = Spells.BREATH_RANGE - (mouth.x - feet.x) * facing
	_descent = feet.y - 82.0 - mouth.y
	show()
	queue_redraw()


func _drop(u: float) -> float:
	return _descent * u * (1.6 - 0.6 * u)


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
	draw_set_transform(to_local(mouth), 0, Vector2(_direction, 1))
	draw_texture_rect(Jet.AURA, Rect2(-24, -24, 48, 48), false, Color(1, 0.39, 0.07, pulse))
	draw_circle(Vector2.ZERO, 5.2, Color("74221a"), true, -1, true)
	Jet.draw(self, _distance * fade, _distance, _time, _drop)

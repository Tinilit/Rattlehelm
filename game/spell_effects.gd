extends Node2D
## Flights and aftermath live on the room canvas, independently of the caster.

signal struck(target: int, spell: StringName, position: Vector2, facing: int)
signal impacted(spell: StringName, position: Vector2)

const BOOK := preload("res://game/spell_book.gd")
const CAST := preload("res://actors/ember_guard/guard_cast.gd")
const BEAM_LIFE := 0.12
const BURST_LIFE := 0.22
const WHITE := Color("fff6df")

var contact_query: Callable
var _shots: Array[Dictionary] = []
var _beams: Array[Dictionary] = []
var _bursts: Array[Dictionary] = []
var _charging := &""
var _palm := Vector2.ZERO
var _charge_time := 0.0
var _facing := 1


func show_charge(kind: StringName, palm: Vector2, facing: int, time: float) -> void:
	_charging = kind if time < CAST.RELEASE else &""
	_palm = palm
	_facing = facing
	_charge_time = time
	queue_redraw()


func clear() -> void:
	_shots.clear()
	_beams.clear()
	_bursts.clear()
	_charging = &""
	queue_redraw()


func release(kind: StringName, palm: Vector2, facing: int, lane: float, wall: float, elapsed: float) -> void:
	var spec: Dictionary = BOOK.SPELLS[kind]
	var edge := wall - facing * float(spec.radius)
	var origin := palm
	origin.x = minf(palm.x, edge) if facing > 0 else maxf(palm.x, edge)
	_burst(kind, origin, true)
	if (edge - palm.x) * facing <= 0.0:
		_impact(kind, origin)
		return
	var shot := {&"kind": kind, &"position": origin, &"facing": facing, &"lane": lane,
		&"wall": edge, &"range": spec.range, &"age": 0.0}
	if kind == &"lightning":
		_step_shot(shot, spec.range)
		_beams.append({&"start": origin, &"end": shot.position, &"age": 0.0})
	elif not _step_shot(shot, float(spec.speed) * elapsed):
		_shots.append(shot)
	queue_redraw()


func advance(delta: float) -> void:
	_age(_beams, delta, BEAM_LIFE)
	_age(_bursts, delta, BURST_LIFE)
	for index in range(_shots.size() - 1, -1, -1):
		var shot := _shots[index]
		shot.age += delta
		if _step_shot(shot, float(BOOK.SPELLS[shot.kind].speed) * delta):
			_shots.remove_at(index)
	queue_redraw()


func _step_shot(shot: Dictionary, distance: float) -> bool:
	var spec: Dictionary = BOOK.SPELLS[shot.kind]
	var start: Vector2 = shot.position
	var wall_distance: float = (shot.wall - start.x) * shot.facing
	var travel := minf(distance, minf(shot.range, wall_distance))
	var end := start + Vector2(travel * shot.facing, 0)
	var contact: Dictionary = contact_query.call(shot.lane, start, end, spec.radius)
	if contact.fraction < INF:
		shot.position = start.lerp(end, contact.fraction)
		struck.emit(contact.target, shot.kind, shot.position, shot.facing)
		_impact(shot.kind, shot.position)
		return true
	shot.position = end
	shot.range -= travel
	if travel >= wall_distance - 0.001:
		_impact(shot.kind, end)
		return true
	return shot.range <= 0.001


func _impact(kind: StringName, point: Vector2) -> void:
	_burst(kind, point, false)
	impacted.emit(kind, point)


func _burst(kind: StringName, point: Vector2, release_flash: bool) -> void:
	_bursts.append({&"kind": kind, &"position": point, &"age": 0.0, &"flash": release_flash})


func _age(effects: Array[Dictionary], delta: float, lifetime: float) -> void:
	for index in range(effects.size() - 1, -1, -1):
		effects[index].age += delta
		if effects[index].age >= lifetime:
			effects.remove_at(index)


func _draw() -> void:
	if not _charging.is_empty():
		var phase := smoothstep(0.025, 0.19, _charge_time)
		var center := to_local(_palm) + Vector2(_facing * 4.0, 0.0)
		if _charging == &"lightning":
			var flicker := sin(_charge_time * 85.0)
			_arc(PackedVector2Array([center + Vector2(-5, -5), center + Vector2(0, -1),
				center + Vector2(-1, 3), center + Vector2(6, flicker * 4.0)]), phase)
			_arc(PackedVector2Array([center + Vector2(3, -7), center + Vector2(1, -2),
				center + Vector2(5, 0)]), phase * 0.7)
		else:
			_bolt(_charging, center, _facing, 0.18 + phase * 0.36, _charge_time)
	for shot: Dictionary in _shots:
		_bolt(shot.kind, to_local(shot.position), shot.facing, 1.0, shot.age)
	for beam: Dictionary in _beams:
		_draw_beam(beam)
	for burst: Dictionary in _bursts:
		_draw_burst(burst)


func _bolt(kind: StringName, center: Vector2, facing: int, amount: float, age: float) -> void:
	var spec: Dictionary = BOOK.SPELLS[kind]
	var axis := Vector2(facing, 0.0)
	var unit := Vector2(facing, 1.0) * amount
	if kind == &"fire":
		var ripple := sin(age * 55.0)
		var flame := PackedVector2Array([Vector2(5, -4), Vector2(-4, -8), Vector2(-13, -4),
			Vector2(-23, ripple * 4), Vector2(-13, 2), Vector2(-7, 7), Vector2(4, 5)])
		_shape(center, flame, unit, spec.color.darkened(0.21))
		draw_circle(center, 7.0 * amount, spec.color, true, -1.0, true)
		draw_circle(center + axis * amount, 4.7 * amount, spec.light, true, -1.0, true)
		draw_circle(center + axis * 2.4 * amount - Vector2(0, 1.5) * amount, 2.4 * amount, WHITE, true, -1.0, true)
		return
	var frost := Color(0.57, 0.85, 1.0, 0.45)
	draw_line(center - axis * 24.0 * amount, center - axis * 5.0 * amount, frost, maxf(1.0, 2.5 * amount), true)
	var shard := PackedVector2Array([Vector2(-11, 1), Vector2(-6, -5), Vector2(0, -4),
		Vector2(6, 0), Vector2(0, 4), Vector2(-5, 5)])
	_shape(center, shard, unit, spec.color.darkened(0.36))
	_shape(center, PackedVector2Array([Vector2(-9, 1), Vector2(-5, -3), Vector2(0, -3),
		Vector2(5, 0), Vector2(-1, 1)]), unit, spec.light)
	_shape(center, PackedVector2Array([Vector2(-9, 1), Vector2(-1, 1), Vector2(5, 0),
		Vector2(-1, 3), Vector2(-5, 4)]), unit, spec.color)


func _draw_beam(beam: Dictionary) -> void:
	var start := to_local(beam.start)
	var end := to_local(beam.end)
	var distance := start.distance_to(end)
	var fade := 1.0 - smoothstep(0.022, BEAM_LIFE, beam.age)
	var count := clampi(ceili(distance / 20.0), 2, 15)
	var points := PackedVector2Array([start])
	for index in range(1, count):
		var t := float(index) / count
		var wobble := (1.0 if index % 2 else -1.0) * (3.5 + 2.8 * sin(index * 1.9))
		points.append(start.lerp(end, t) + Vector2(0.0, wobble))
	points.append(end)
	_arc(points, fade)
	for index in [2, 5, 9]:
		if index >= count:
			break
		var peak := points[index]
		var branch := Vector2(signf(end.x - start.x) * 13.0, -12.0 if index % 2 else 10.0)
		_arc(PackedVector2Array([peak, peak + branch * Vector2(0.5, 0.85), peak + branch]), fade * 0.55)


func _arc(points: PackedVector2Array, alpha: float) -> void:
	draw_polyline(points, Color(0.26, 0.47, 1.0, alpha * 0.60), 6.0, true)
	draw_polyline(points, Color(0.52, 0.82, 1.0, alpha), 3.1, true)
	draw_polyline(points, Color(0.93, 1.0, 1.0, alpha), 1.4, true)


func _draw_burst(burst: Dictionary) -> void:
	var spec: Dictionary = BOOK.SPELLS[burst.kind]
	var point := to_local(burst.position)
	var phase := float(burst.age) / BURST_LIFE
	var fade := 1.0 - phase
	if burst.flash:
		draw_circle(point, 5.0 + 3.0 * phase, Color(spec.light, fade * fade * 0.6), true, -1.0, true)
		return
	draw_arc(point, 5.0 + 17.0 * phase, 0.0, TAU, 26, Color(spec.color, 0.68 * fade), 2.1, true)
	draw_circle(point, 5.0 * fade, Color(spec.light, fade), true, -1.0, true)
	for index in 7:
		var ray := Vector2.from_angle(TAU * index / 7.0 + 0.17)
		var tip := point + ray * (5.0 + (13.0 + 2.0 * (index % 3)) * phase)
		if burst.kind == &"ice":
			var cross := ray.orthogonal() * 2.7 * fade
			draw_colored_polygon(PackedVector2Array([tip + ray * 5.0 * fade, tip + cross,
				tip - ray * 2.0, tip - cross]), Color(spec.light, fade))
		else:
			draw_line(tip, tip - ray * (3.0 + 4.0 * fade), Color(spec.light, fade), 1.8, true)


func _shape(center: Vector2, points: PackedVector2Array, unit: Vector2, color: Color) -> void:
	var painted := PackedVector2Array()
	for point: Vector2 in points:
		painted.append(center + point * unit)
	draw_colored_polygon(painted, color)

extends Node2D
## Flights and aftermath live on the room canvas, independently of the caster.

signal struck(target: int, spell: StringName, position: Vector2, direction: Vector2)
signal impacted(spell: StringName, position: Vector2)

const BOOK := preload("res://game/spell_book.gd")
const CAST := preload("res://actors/ember_guard/guard_cast.gd")
const FLIGHT := preload("res://game/ranged_trajectory.gd")
const BEAM_LIFE := 0.12
const BURST_LIFE := 0.22
const WHITE := Color("fff6df")
const IMPACT_RAY_COUNT := 7

var contact_query: Callable
var _shots: Array[Dictionary] = []
var _pool: Array[Dictionary] = []
var _beams: Array[Dictionary] = []
var _channels: Dictionary = {}
var _bursts: Array[Dictionary] = []
var _charging := &""
var _palm := Vector2.ZERO
var _charge_time := 0.0
var _direction := Vector2.RIGHT
var _impact_rays := PackedVector2Array()


func show_charge(kind: StringName, palm: Vector2, direction: Vector2, time: float) -> void:
	var visible_charge := kind if time < CAST.RELEASE else &""
	if visible_charge.is_empty() and _charging.is_empty():
		return
	_charging = visible_charge
	_palm = palm
	_direction = direction
	_charge_time = time
	queue_redraw()


func clear() -> void:
	for shot in _shots:
		_reclaim(shot)
	_shots.clear()
	_beams.clear()
	_channels.clear()
	_bursts.clear()
	_charging = &""
	queue_redraw()


func _reclaim(shot: Dictionary) -> void:
	if _pool.size() < 32:
		_pool.append(shot)


func release(kind: StringName, source: Vector2, direction: Vector2, feet: Vector2, room: Rect2,
		blockers: Array[Rect2], elapsed: float, check_muzzle := false) -> void:
	var spec := BOOK.projectile(kind)
	var bounds := room.grow(-float(spec.radius))
	var height := feet.y - source.y
	var ground := Vector2(source.x, feet.y)
	var muzzle_reach := ground - feet
	var muzzle_length := muzzle_reach.length()
	if muzzle_length > FLIGHT.EPS:
		var safe := FLIGHT.ray_exit(feet, muzzle_reach.normalized(), bounds, blockers)
		if safe <= muzzle_length:
			var blocked := feet + muzzle_reach.normalized() * safe - Vector2(0, height)
			muzzle_flash(kind, blocked, direction)
			_impact(kind, blocked)
			return
		if check_muzzle:
			# At point-blank range the end of a long barrel can already be
			# inside or beyond a demon or breakable when the trigger fires.
			var base := feet - Vector2(0, height)
			var hit: Dictionary = contact_query.call(height, base, source, spec.radius)
			if hit.fraction < INF:
				var point := base.lerp(source, hit.fraction)
				muzzle_flash(kind, source, direction)
				if kind == BOOK.GUNS.SHOTGUN:
					for offset: float in BOOK.SHOTGUN_SPREAD:
						struck.emit(hit.target, kind, point, direction.rotated(offset))
				else:
					struck.emit(hit.target, kind, point, direction)
				_impact(kind, point)
				return
	muzzle_flash(kind, source, direction)
	if kind == BOOK.GUNS.SHOTGUN:
		for offset: float in BOOK.SHOTGUN_SPREAD:
			var ray := direction.rotated(offset)
			var range_left := minf(BOOK.SHOTGUN_RANGE, FLIGHT.ray_exit(ground, ray, bounds, blockers))
			_launch(kind, source, ray, height, range_left, elapsed)
	else:
		_launch(kind, source, direction, height, FLIGHT.ray_exit(ground, direction, bounds, blockers), elapsed)
	queue_redraw()


func _launch(kind: StringName, source: Vector2, direction: Vector2, height: float, limit: float, elapsed: float) -> void:
	if limit <= 0.0:
		_impact(kind, source)
		return
	var speed := FLIGHT.velocity(direction, BOOK.projectile(kind).speed).length()
	var shot: Dictionary = {} if _pool.is_empty() else _pool.pop_back()
	shot.kind = kind
	shot.position = source
	shot.direction = direction
	shot.height = height
	shot.remaining = limit
	shot.speed = speed
	shot.age = 0.0
	if kind == &"lightning":
		_step_shot(shot, limit)
		show_lightning(source, shot.position)
		_reclaim(shot)
	elif _step_shot(shot, speed * elapsed):
		_reclaim(shot)
	else:
		_shots.append(shot)


func advance(delta: float) -> void:
	# Charges and sustained channels request a redraw when their owner updates them.
	if _shots.is_empty() and _beams.is_empty() and _bursts.is_empty():
		return
	_age(_beams, delta, BEAM_LIFE)
	_age(_bursts, delta, BURST_LIFE)
	for index in range(_shots.size() - 1, -1, -1):
		var shot := _shots[index]
		shot.age += delta
		if _step_shot(shot, float(shot.speed) * delta):
			_shots.remove_at(index)
			_reclaim(shot)
	queue_redraw()


func _step_shot(shot: Dictionary, distance: float) -> bool:
	var spec := BOOK.projectile(shot.kind)
	var start: Vector2 = shot.position
	var travel := minf(distance, shot.remaining)
	var end: Vector2 = start + shot.direction * travel
	var contact: Dictionary = contact_query.call(shot.height, start, end, spec.radius)
	if contact.fraction < INF:
		shot.position = start.lerp(end, contact.fraction)
		struck.emit(contact.target, shot.kind, shot.position, shot.direction)
		_impact(shot.kind, shot.position)
		return true
	shot.position = end
	shot.remaining -= travel
	if shot.remaining <= FLIGHT.EPS:
		_impact(shot.kind, end)
		return true
	return false


func _impact(kind: StringName, point: Vector2) -> void:
	_bursts.append({&"kind": kind, &"position": point, &"age": 0.0, &"flash": false})
	impacted.emit(kind, point)


func channel(source: Vector2, end: Vector2, delta: float, emitter := &"spell") -> void:
	# One live beam per emitter. A pair of guns may be released independently.
	if not _channels.has(emitter):
		_channels[emitter] = {&"age": 0.0, &"phase": 2.4 if emitter == &"far" else 0.0}
	var beam: Dictionary = _channels[emitter]
	beam.start = source
	beam.end = end
	beam.phase += delta * 38.0
	queue_redraw()


func channel_active(emitter := &"spell") -> bool:
	return _channels.has(emitter)


func arc(emitter := &"spell") -> Dictionary:
	return _channels.get(emitter, {})


func channel_impact(point: Vector2) -> void:
	_impact(&"lightning", point)


func stop_channel(emitter := &"spell") -> void:
	if _channels.erase(emitter):
		queue_redraw()


func show_lightning(source: Vector2, end: Vector2) -> void:
	_beams.append({&"start": source, &"end": end, &"age": 0.0})
	queue_redraw()


func muzzle_flash(kind: StringName, point: Vector2, direction := Vector2.RIGHT) -> void:
	_bursts.append({&"kind": kind, &"position": point, &"age": 0.0, &"flash": true, &"axis": direction})
	queue_redraw()


func _age(effects: Array[Dictionary], delta: float, lifetime: float) -> void:
	for index in range(effects.size() - 1, -1, -1):
		effects[index].age += delta
		if effects[index].age >= lifetime:
			effects.remove_at(index)


func _draw() -> void:
	var local := global_transform.affine_inverse()
	if not _charging.is_empty():
		var phase := smoothstep(0.025, 0.19, _charge_time)
		var center := local * _palm + _direction * 4.0
		if _charging == &"lightning":
			var flicker := sin(_charge_time * 85.0)
			_arc(PackedVector2Array([center + Vector2(-5, -5), center + Vector2(0, -1),
				center + Vector2(-1, 3), center + Vector2(6, flicker * 4.0)]), phase)
			_arc(PackedVector2Array([center + Vector2(3, -7), center + Vector2(1, -2),
				center + Vector2(5, 0)]), phase * 0.7)
		else:
			_bolt(_charging, center, _direction, 0.18 + phase * 0.36, _charge_time)
	for shot: Dictionary in _shots:
		_bolt(shot.kind, local * shot.position, shot.direction, 1.0, shot.age)
	for live: Dictionary in _channels.values():
		_draw_beam(live, local)
		var glow := Color(0.51, 0.82, 1.0, 0.42)
		for point: Vector2 in [live.start, live.end]:
			draw_circle(local * point, 8.0 + sin(live.phase), glow, true, -1, true)
			draw_circle(local * point, 3.6, WHITE, true, -1, true)
	for beam: Dictionary in _beams:
		_draw_beam(beam, local)
	for burst: Dictionary in _bursts:
		_draw_burst(burst, local * burst.position)


func _bolt(kind: StringName, center: Vector2, axis: Vector2, amount: float, age: float) -> void:
	var spec := BOOK.projectile(kind)
	var orientation := Transform2D(axis.angle(), center).scaled_local(Vector2.ONE * amount)
	if BOOK.GUNS.ITEMS.has(kind):
		draw_line(center - axis * 16.0, center, Color(spec.color, 0.50), 2.6, true)
		draw_line(center - axis * 5.0, center + axis * 2.0, spec.light, 3.2, true)
		draw_circle(center, 2.1, WHITE, true, -1, true)
		return
	if kind == &"fire":
		var ripple := sin(age * 55.0)
		var flame := PackedVector2Array([Vector2(5, -4), Vector2(-4, -8), Vector2(-13, -4),
			Vector2(-23, ripple * 4), Vector2(-13, 2), Vector2(-7, 7), Vector2(4, 5)])
		_shape(orientation, flame, spec.color.darkened(0.21))
		draw_circle(center, 7.0 * amount, spec.color, true, -1.0, true)
		draw_circle(center + axis * amount, 4.7 * amount, spec.light, true, -1.0, true)
		draw_circle(center + axis * 2.4 * amount - Vector2(0, 1.5) * amount, 2.4 * amount, WHITE, true, -1.0, true)
		return
	var frost := Color(0.57, 0.85, 1.0, 0.45)
	draw_line(center - axis * 24.0 * amount, center - axis * 5.0 * amount, frost, maxf(1.0, 2.5 * amount), true)
	var shard := PackedVector2Array([Vector2(-11, 1), Vector2(-6, -5), Vector2(0, -4),
		Vector2(6, 0), Vector2(0, 4), Vector2(-5, 5)])
	_shape(orientation, shard, spec.color.darkened(0.36))
	_shape(orientation, PackedVector2Array([Vector2(-9, 1), Vector2(-5, -3), Vector2(0, -3),
		Vector2(5, 0), Vector2(-1, 1)]), spec.light)
	_shape(orientation, PackedVector2Array([Vector2(-9, 1), Vector2(-1, 1), Vector2(5, 0),
		Vector2(-1, 3), Vector2(-5, 4)]), spec.color)


func _draw_beam(beam: Dictionary, local: Transform2D) -> void:
	var start: Vector2 = local * beam.start
	var end: Vector2 = local * beam.end
	var distance := start.distance_to(end)
	var axis := (end - start).normalized()
	var fade := 1.0 - smoothstep(0.022, BEAM_LIFE, beam.age)
	var phase: float = beam.get(&"phase", 0.0)
	var count := clampi(ceili(distance / 20.0), 2, 15)
	var points := PackedVector2Array([start])
	for index in range(1, count):
		var t := float(index) / count
		var wobble := (1.0 if index % 2 else -1.0) * (3.5 + 2.8 * sin(index * 1.9 + phase))
		points.append(start.lerp(end, t) + axis.orthogonal() * wobble)
	points.append(end)
	_arc(points, fade)
	for index in [2, 5, 9]:
		if index >= count:
			break
		var peak := points[index]
		var branch := axis * 13.0 + axis.orthogonal() * (-12.0 if index % 2 else 10.0)
		_arc(PackedVector2Array([peak, peak + branch * Vector2(0.5, 0.85), peak + branch]), fade * 0.55)


func _arc(points: PackedVector2Array, alpha: float) -> void:
	draw_polyline(points, Color(0.26, 0.47, 1.0, alpha * 0.60), 6.0, true)
	draw_polyline(points, Color(0.52, 0.82, 1.0, alpha), 3.1, true)
	draw_polyline(points, Color(0.93, 1.0, 1.0, alpha), 1.4, true)


func _draw_burst(burst: Dictionary, point: Vector2) -> void:
	var spec := BOOK.projectile(burst.kind)
	var phase := float(burst.age) / BURST_LIFE
	var fade := 1.0 - phase
	if burst.flash:
		if BOOK.GUNS.is_long_gun(burst.kind) or burst.kind == BOOK.GUNS.SMG:
			var intensity := 1.0 - smoothstep(0.0, 0.073, burst.age)
			if intensity <= 0.0:
				return
			var size := Vector2.ONE if burst.kind == BOOK.GUNS.RIFLE else Vector2.ONE * .72
			if burst.kind == BOOK.GUNS.SHOTGUN:
				size = Vector2(1.30, 1.72)
			var frame := Transform2D((burst.axis as Vector2).angle(), point).scaled_local(size * intensity)
			var bloom := PackedVector2Array([Vector2(0, -3), Vector2(12, -10), Vector2(9, -4),
				Vector2(29, 0), Vector2(11, 3), Vector2(15, 9), Vector2(0, 3)])
			_shape(frame, bloom, Color("ff922b"))
			_shape(frame.scaled_local(Vector2(0.7, 0.55)), bloom, WHITE)
			draw_circle(point, 10.0 * intensity, Color(spec.light, 0.38 * intensity), true, -1, true)
			return
		if burst.kind == &"pistol":
			for i in 5:
				var ray := Vector2.from_angle(TAU * i / 5.0)
				draw_line(point, point + ray * 12.0 * fade * fade, Color(spec.light, fade * fade), 2.5, true)
		draw_circle(point, 5.0 + 3.0 * phase, Color(spec.light, fade * fade * 0.6), true, -1.0, true)
		return
	draw_arc(point, 5.0 + 17.0 * phase, 0.0, TAU, 26, Color(spec.color, 0.68 * fade), 2.1, true)
	draw_circle(point, 5.0 * fade, Color(spec.light, fade), true, -1.0, true)
	if _impact_rays.is_empty():
		for index in IMPACT_RAY_COUNT:
			_impact_rays.append(Vector2.from_angle(TAU * index / IMPACT_RAY_COUNT + 0.17))
	var streaks := PackedVector2Array()
	var light := Color(spec.light, fade)
	for index in _impact_rays.size():
		var ray := _impact_rays[index]
		var tip := point + ray * (5.0 + (13.0 + 2.0 * (index % 3)) * phase)
		if burst.kind == &"ice":
			var cross := ray.orthogonal() * 2.7 * fade
			draw_colored_polygon(PackedVector2Array([tip + ray * 5.0 * fade, tip + cross,
				tip - ray * 2.0, tip - cross]), light)
		else:
			streaks.append(tip)
			streaks.append(tip - ray * (3.0 + 4.0 * fade))
	if not streaks.is_empty():
		draw_multiline(streaks, light, 1.8, true)


func _shape(frame: Transform2D, points: PackedVector2Array, color: Color) -> void:
	var painted := PackedVector2Array()
	for point: Vector2 in points:
		painted.append(frame * point)
	draw_colored_polygon(painted, color)

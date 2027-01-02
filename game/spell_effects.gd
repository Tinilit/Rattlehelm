extends Node2D
## Flights and aftermath live on the room canvas, independently of the caster.

signal struck(target: int, spell: StringName, position: Vector2, direction: Vector2, shell_rolls: Dictionary)
signal impacted(spell: StringName, position: Vector2)
signal detonated(point: Vector2, target: int)

const Grenade := preload("res://game/grenade.gd")
const RailFX := preload("res://game/railgun_effects.gd")
const BOOK := preload("res://game/spell_book.gd")
const CAST := preload("res://actors/ember_guard/guard_cast.gd")
const FLIGHT := preload("res://game/ranged_trajectory.gd")
const BEAM_LIFE := 0.12
const TRACER_LIFE := 0.055
const RICOCHET_LIFE := 0.14
const BURST_LIFE := 0.22
const RENEWAL_LIFE := 0.72
const AURA := preload("res://actors/demon/art/aura.png")
const EMERALD := Color("49ff96")
const MINT := Color("d3ffb2")
const WHITE := Color("fff6df")
const IMPACT_RAY_COUNT := 7

var contact_query: Callable
var rail_query: Callable
var _rail: RailFX
var _shots: Array[Dictionary] = []
var _pool: Array[Dictionary] = []
var _tracers: Array[Dictionary] = []
var _blasts: Array[Dictionary] = []
var _beams: Array[Dictionary] = []
var _channels: Dictionary = {}
var _bursts: Array[Dictionary] = []
var _renewals: Array[Dictionary] = []
var _charging := &""
var _palm := Vector2.ZERO
var _charge_time := 0.0
var _direction := Vector2.RIGHT
var _impact_rays := PackedVector2Array()


func _rail_effects() -> RailFX:
	if _rail == null:
		_rail = RailFX.new()
		add_child(_rail)
	return _rail


func rail_charge(actor: EmberGuard, motion) -> void:
	var amount: float = motion.rail_charge()
	if amount > 0.0:
		_rail_effects().charge(actor.pistol_origin(), actor.pistol_direction(), amount)
	elif _rail != null:
		_rail.charge(Vector2.ZERO, Vector2.RIGHT, 0.0)


func rail_fire(start: Vector2, end: Vector2, impacts: PackedVector2Array) -> void:
	_rail_effects().fire(start, end, impacts)


func ricochet(kind: StringName, start: Vector2, tip: Vector2) -> void:
	_tracers.append({kind = kind, origin = start, position = tip, age = 0.0, reflected = true, life = RICOCHET_LIFE})
	queue_redraw()


func show_charge(kind: StringName, palm: Vector2, direction: Vector2, time: float) -> void:
	var visible_charge := kind if time < CAST.RELEASE else &""
	if visible_charge.is_empty() and _charging.is_empty():
		return
	_charging = visible_charge
	_palm = palm
	_direction = direction
	_charge_time = time
	queue_redraw()


func show_renewal(origin: Vector2, radius: float) -> void:
	_renewals.append({position = origin, radius = radius, age = 0.0})
	queue_redraw()


func clear() -> void:
	if _rail != null:
		_rail.clear()
	for shot in _shots:
		_reclaim(shot)
	_shots.clear()
	_tracers.clear()
	_blasts.clear()
	_beams.clear()
	_channels.clear()
	_bursts.clear()
	_renewals.clear()
	_charging = &""
	queue_redraw()


func _reclaim(shot: Dictionary) -> void:
	if _pool.size() < 32:
		_pool.append(shot)


func release(kind: StringName, source: Vector2, direction: Vector2, feet: Vector2, room: Rect2,
		blockers: Array[Rect2], elapsed: float, check_muzzle := false) -> void:
	var spec := BOOK.projectile(kind)
	var firearm := BOOK.GUNS.AMMUNITION.has(kind)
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
		if check_muzzle and kind != BOOK.GUNS.RAILGUN:
			# At point-blank range the end of a long barrel can already be
			# inside or beyond a demon or breakable when the trigger fires.
			var base := feet - Vector2(0, height)
			var hit: Dictionary = contact_query.call(height, base, source, spec.radius, firearm, kind)
			if hit.fraction < INF:
				var point := base.lerp(source, hit.fraction)
				muzzle_flash(kind, source, direction)
				if BOOK.GUNS.is_launcher(kind):
					_impact(kind, point, hit.target)
					return
				var count := BOOK.spread(kind).size() if BOOK.is_shotgun(kind) else 1
				var shell_rolls := {}
				for pellet in count:
					struck.emit(hit.target, kind, point, direction, shell_rolls)
				_impact(kind, point)
				return
	if firearm:
		# Aim over the whole visible room, from above the back row down to
		# the foreground floor. Keep wall X and ground-based blockers intact.
		bounds.position.y += height
		bounds = bounds.grow_individual(0, 400.0, 0, 0)
	if kind == BOOK.GUNS.RAILGUN:
		var end := source + direction * FLIGHT.ray_exit(ground, direction, bounds, blockers)
		_pierce(feet - Vector2(0, height), source, end, height, direction)
		return
	muzzle_flash(kind, source, direction)
	if BOOK.is_shotgun(kind):
		# Pellets can arrive on different ticks. Keep the per-target
		# critical rolls with their shell until the last pellet is gone.
		var shell := {}
		for offset: float in BOOK.spread(kind):
			var ray := direction.rotated(offset)
			_launch(kind, source, ray, height, FLIGHT.ray_exit(ground, ray, bounds, blockers), elapsed, direction, shell)
	else:
		_launch(kind, source, direction, height, FLIGHT.ray_exit(ground, direction, bounds, blockers), elapsed)
	queue_redraw()


func _pierce(base: Vector2, muzzle: Vector2, end: Vector2, height: float, direction: Vector2) -> void:
	# Resolve both segments before applying damage. An enemy straddling the
	# muzzle appears in both sweeps and must take only one hit.
	var hits := {}
	var start := base
	for tip: Vector2 in [muzzle, end]:
		var stop: Dictionary = rail_query.call(height, start, tip, BOOK.RAIL.radius, hits)
		if stop.fraction < INF:
			end = start.lerp(tip, stop.fraction)
			hits[stop.target] = end
			if start == base:
				muzzle = end
			break
		start = tip
	var impacts := PackedVector2Array()
	for target: int in hits:
		impacts.append(hits[target])
		struck.emit(target, BOOK.GUNS.RAILGUN, hits[target], direction, {})
	rail_fire(muzzle, end, impacts)


func _launch(kind: StringName, source: Vector2, direction: Vector2, height: float, limit: float,
		elapsed: float, blast_axis := Vector2.ZERO, shell: Dictionary = {}) -> void:
	if limit <= 0.0:
		_impact(kind, source)
		return
	var speed := FLIGHT.velocity(direction, BOOK.projectile(kind).speed).length()
	var shot: Dictionary = {} if _pool.is_empty() else _pool.pop_back()
	shot.kind = kind
	shot.shell = shell
	shot.origin = source
	shot.position = source
	shot.direction = direction
	# Pellet paths fan out, but the push follows the barrel. Which pellet
	# lands first in a long frame must not change the victim's fall direction.
	shot.impulse = direction if blast_axis == Vector2.ZERO else blast_axis
	shot.height = height
	var reach := BOOK.SAWED_OFF_RANGE if kind == BOOK.GUNS.SAWED_OFF else BOOK.SHOTGUN_RANGE
	shot.range_limited = BOOK.is_shotgun(kind) and limit > reach
	shot.remaining = reach if shot.range_limited else limit
	shot.speed = speed
	if kind == &"lightning":
		_step_shot(shot, limit)
		show_lightning(source, shot.position)
		_reclaim(shot)
	elif _step_shot(shot, speed * elapsed):
		_reclaim(shot)
	else:
		_shots.append(shot)


func advance(delta: float) -> void:
	if _rail != null:
		_rail.advance(delta)
	# Charges and sustained channels request a redraw when their owner updates them.
	if _shots.is_empty() and _tracers.is_empty() and _beams.is_empty() and _bursts.is_empty() \
			and _blasts.is_empty() and _renewals.is_empty():
		return
	_age(_blasts, delta, Grenade.LIFE)
	_age(_tracers, delta, TRACER_LIFE)
	_age(_beams, delta, BEAM_LIFE)
	_age(_bursts, delta, BURST_LIFE)
	_age(_renewals, delta, RENEWAL_LIFE)
	for index in range(_shots.size() - 1, -1, -1):
		var shot := _shots[index]
		if _step_shot(shot, float(shot.speed) * delta):
			_shots.remove_at(index)
			_reclaim(shot)
	queue_redraw()


func _step_shot(shot: Dictionary, distance: float) -> bool:
	var spec := BOOK.projectile(shot.kind)
	var start: Vector2 = shot.position
	var travel := minf(distance, shot.remaining)
	var end: Vector2 = start + shot.direction * travel
	var contact: Dictionary = contact_query.call(shot.height, start, end, spec.radius,
		BOOK.GUNS.AMMUNITION.has(shot.kind), shot.kind)
	var hit: bool = contact.fraction < INF
	shot.position = start.lerp(end, contact.fraction) if hit else end
	shot.remaining -= travel
	if not hit and shot.remaining > FLIGHT.EPS:
		return false
	if BOOK.GUNS.is_launcher(shot.kind):
		# The direct target belongs to the blast, never a second bullet hit.
		_impact(shot.kind, shot.position, contact.target if hit else Grenade.NO_TARGET)
		return true
	# Keep the last visible path for a few frames even when one simulation
	# step crosses the entire target. Only the swept projectile deals damage.
	if BOOK.GUNS.AMMUNITION.has(shot.kind) and shot.kind != BOOK.GUNS.CROSSBOW:
		_tracers.append({&"kind": shot.kind, &"origin": shot.origin, &"position": shot.position, &"age": 0.0})
	if hit:
		struck.emit(contact.target, shot.kind, shot.position, shot.impulse, shot.shell)
	if hit or not shot.range_limited:
		_impact(shot.kind, shot.position)
	return true


func _impact(kind: StringName, point: Vector2, target := Grenade.NO_TARGET) -> void:
	if BOOK.GUNS.is_launcher(kind):
		_blasts.append({&"position": point, &"age": 0.0})
		detonated.emit(point, target)
	else:
		_bursts.append({&"kind": kind, &"position": point, &"age": 0.0, &"flash": false})
	impacted.emit(kind, point)


func channel(source: Vector2, end: Vector2, delta: float, emitter := &"spell",
		bounces: PackedVector2Array = PackedVector2Array()) -> void:
	# One live beam per emitter. A pair of guns may be released independently.
	if not _channels.has(emitter):
		_channels[emitter] = {&"age": 0.0, &"phase": 2.4 if emitter == &"far" else 0.0}
	var beam: Dictionary = _channels[emitter]
	beam.start = source
	beam.end = end
	beam.bounces = bounces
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


func show_lightning(source: Vector2, end: Vector2, chained := false) -> void:
	_beams.append({&"start": source, &"end": end, &"age": 0.0, &"chained": chained})
	queue_redraw()


func muzzle_flash(kind: StringName, point: Vector2, direction := Vector2.RIGHT) -> void:
	if kind == BOOK.GUNS.CROSSBOW:
		return
	_bursts.append({&"kind": kind, &"position": point, &"age": 0.0, &"flash": true, &"axis": direction})
	queue_redraw()


func _age(effects: Array[Dictionary], delta: float, lifetime: float) -> void:
	for index in range(effects.size() - 1, -1, -1):
		effects[index].age += delta
		if effects[index].age >= effects[index].get(&"life", lifetime):
			effects.remove_at(index)


func _draw() -> void:
	var local := global_transform.affine_inverse()
	if not _charging.is_empty():
		var phase := smoothstep(0.025, 0.19, _charge_time)
		var center := local * _palm + _direction * 4.0
		var flicker := sin(_charge_time * 85.0)
		if _charging == &"renewal":
			var radius := 7.0 + phase * 17.0 + flicker
			draw_texture_rect(AURA, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, EMERALD)
			draw_circle(center, 4.0 * phase, MINT)
		else:
			_arc(PackedVector2Array([center + Vector2(-5, -5), center + Vector2(0, -1),
				center + Vector2(-1, 3), center + Vector2(6, flicker * 4.0)]), phase)
			_arc(PackedVector2Array([center + Vector2(3, -7), center + Vector2(1, -2),
				center + Vector2(5, 0)]), phase * 0.7)
	for shot: Dictionary in _shots:
		if BOOK.GUNS.is_launcher(shot.kind):
			Grenade.draw_round(self, local * shot.origin, local * shot.position, shot.direction)
		elif shot.kind == BOOK.GUNS.CROSSBOW:
			_bolt(local * shot.position, shot.direction)
		else:
			_tracer(shot.kind, local * shot.origin, local * shot.position, 1.0)
	for trace: Dictionary in _tracers:
		var tip: Vector2 = trace.position
		var fade: float = 1.0 - trace.age / trace.get(&"life", TRACER_LIFE)
		if trace.has(&"reflected"):
			tip = trace.origin.lerp(tip, minf(1.0, 0.22 + trace.age * 15.0))
			draw_circle(local * tip, 3.0, Color(WHITE, fade), true, -1, true)
		_tracer(trace.kind, local * trace.origin, local * tip, fade)
	for live: Dictionary in _channels.values():
		_draw_beam(live, local)
		var previous: Vector2 = local * live.end
		_draw_contact(local * live.start, live.phase)
		_draw_contact(previous, live.phase)
		var phase: float = live.phase
		for target: Vector2 in live.bounces:
			var next := local * target
			# Offset the wobble on each hop so a return path remains legible.
			phase += 1.7
			_draw_bolt(previous, next, 1.0, phase, 1.0)
			_draw_contact(next, phase)
			previous = next
	for beam: Dictionary in _beams:
		_draw_beam(beam, local)
	for burst: Dictionary in _bursts:
		_draw_burst(burst, local * burst.position)
	for blast: Dictionary in _blasts:
		Grenade.draw_blast(self, local * blast.position, blast.age)
	for wave in _renewals:
		_draw_renewal(local * wave.position, wave.radius, wave.age / RENEWAL_LIFE)


func _draw_renewal(feet: Vector2, radius: float, phase: float) -> void:
	# The swift ground pulse fades first, leaving a trail of rising sparks.
	var spread := 1.0 - pow(1.0 - phase, 6.0)
	var reach := maxf(4.0, radius * spread)
	var glow := 1.0 - smoothstep(0.13, 0.8, phase)
	draw_set_transform(feet, 0.0, Vector2(1.0, 0.28))
	draw_circle(Vector2.ZERO, reach, Color(EMERALD, glow * 0.14))
	draw_arc(Vector2.ZERO, reach, 0.0, TAU, 70, Color(EMERALD, glow * 0.5), 14.0, true)
	draw_arc(Vector2.ZERO, reach, 0.0, TAU, 70, Color(MINT, glow), 4.0, true)
	draw_set_transform(Vector2.ZERO)
	for i in 22:
		var radial := Vector2.from_angle(TAU * i / 22.0) * reach * (0.5 + (i % 4) * 0.15)
		var point := feet + radial * Vector2(1.0, 0.28) + Vector2.UP * phase * (65 + i % 5 * 26)
		var size := (3.0 + i % 4) * sin(PI * phase)
		var extent := Vector2.ONE * size * 2.8
		draw_texture_rect(AURA, Rect2(point - extent, extent * 2), false, EMERALD)
		draw_line(point - Vector2.UP * size, point + Vector2.UP * size, MINT, 2.4, true)
		draw_line(point - Vector2.RIGHT * size, point + Vector2.RIGHT * size, MINT, 2.4, true)


func _bolt(tip: Vector2, direction: Vector2) -> void:
	draw_set_transform(tip, direction.angle())
	draw_line(Vector2(-42, 0), Vector2(-4, 0), Color("23181b"), 4.4, true)
	draw_line(Vector2(-42, 0), Vector2(-4, 0), Color("f1b265"), 2.0, true)
	draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(-10, -4), Vector2(-10, 4)]), Color("f0e1ca"))
	for side in [-1, 1]:
		draw_line(Vector2(-41, 4 * side), Vector2(-31, 0), Color("ad3220"), 3.0, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _tracer(kind: StringName, origin: Vector2, tip: Vector2, fade: float) -> void:
	if kind == BOOK.GUNS.CROSSBOW:
		_bolt(tip, origin.direction_to(tip))
		return
	var pellet := BOOK.is_shotgun(kind)
	var span := (origin - tip).limit_length(225.0 if pellet else 320.0) * fade
	if span.length_squared() < 1.0:
		return
	# A fading amber wake and a fine white-hot core. Clip both at the
	# true contact so even a long tracer never appears behind a wall.
	var spec := BOOK.projectile(kind)
	var width := 1.65 if kind == BOOK.GUNS.MUSKET else 1.0
	var path := PackedVector2Array([tip + span, tip + span * 0.32, tip])
	var amber := Color(spec.color, fade * (0.36 if pellet else 0.51))
	draw_polyline_colors(path, PackedColorArray([Color(spec.color, 0.0), amber, Color(spec.light, fade * 0.25)]),
		3.1 if pellet else 5.4 * width, true)
	draw_polyline_colors(path, PackedColorArray([Color(spec.light, 0.0), Color(spec.light, fade), Color(WHITE, fade)]),
		1.0 if pellet else 2.0 * width, true)
	draw_line(path[1], tip, Color(WHITE, fade), 1.0 if pellet else 1.3, true)


func _draw_contact(point: Vector2, phase: float) -> void:
	draw_circle(point, 8.0 + sin(phase), Color(0.51, 0.82, 1.0, 0.42), true, -1, true)
	draw_circle(point, 3.6, WHITE, true, -1, true)


func _draw_beam(beam: Dictionary, local: Transform2D) -> void:
	var fade := 1.0 - smoothstep(0.022, BEAM_LIFE, beam.age)
	var phase: float = beam.get(&"phase", 0.0)
	var width := 2.4 if beam.get(&"chained", false) else 1.0
	_draw_bolt(local * beam.start, local * beam.end, fade, phase, width)


func _draw_bolt(start: Vector2, end: Vector2, fade: float, phase: float, width: float) -> void:
	var distance := start.distance_to(end)
	var axis := (end - start).normalized()
	var count := clampi(ceili(distance / 20.0), 2, 15)
	var points := PackedVector2Array([start])
	for index in range(1, count):
		var t := float(index) / count
		var wobble := (1.0 if index % 2 else -1.0) * (3.5 + 2.8 * sin(index * 1.9 + phase))
		points.append(start.lerp(end, t) + axis.orthogonal() * wobble * sqrt(width))
	points.append(end)
	_arc(points, fade, width)
	for index in [2, 5, 9]:
		if index >= count:
			break
		var peak := points[index]
		var branch := (axis * 13.0 + axis.orthogonal() * (-12.0 if index % 2 else 10.0)) * width
		_arc(PackedVector2Array([peak, peak + branch * Vector2(0.5, 0.85), peak + branch]), fade * 0.55, sqrt(width))


func _arc(points: PackedVector2Array, alpha: float, width := 1.0) -> void:
	draw_polyline(points, Color(0.26, 0.47, 1.0, alpha * 0.60), 6.0 * width, true)
	draw_polyline(points, Color(0.52, 0.82, 1.0, alpha), 3.1 * width, true)
	draw_polyline(points, Color(0.93, 1.0, 1.0, alpha), 1.4 * width, true)


func _draw_burst(burst: Dictionary, point: Vector2) -> void:
	var spec := BOOK.projectile(burst.kind)
	var phase := float(burst.age) / BURST_LIFE
	var fade := 1.0 - phase
	if burst.flash:
		if burst.kind == &"lightning":
			var glow := 1.0 - smoothstep(0.035, BEAM_LIFE, burst.age)
			draw_circle(point, 13.0 * glow, Color(spec.light, glow * 0.42), true, -1, true)
			draw_circle(point, 4.5 * glow, Color(WHITE, glow), true, -1, true)
			return
		if BOOK.GUNS.is_long_gun(burst.kind) or burst.kind == BOOK.GUNS.SMG:
			if burst.kind == BOOK.GUNS.MUSKET:
				# A short cloud of powder smoke drifts up after the flash.
				for i in 4:
					var puff: Vector2 = point + burst.axis * (7 + i * 4 + phase * 16) \
						+ Vector2(0, sin(i * 4.0) * phase * 9 - phase * 14)
					draw_circle(puff, 5 + phase * (7 + i), Color("f1e6d7", 0.33 * fade * fade), true, -1, true)
			var intensity := 1.0 - smoothstep(0.0, 0.073, burst.age)
			if intensity <= 0.0:
				return
			var size := Vector2.ONE if burst.kind == BOOK.GUNS.RIFLE else Vector2.ONE * .72
			if BOOK.is_shotgun(burst.kind) or burst.kind == BOOK.GUNS.LAUNCHER:
				size = Vector2(1.30, 1.72)
			elif burst.kind == BOOK.GUNS.MUSKET:
				size = Vector2(1.78, 1.52)
			var frame := Transform2D((burst.axis as Vector2).angle(), point).scaled_local(size * intensity)
			var bloom := PackedVector2Array([Vector2(0, -3), Vector2(12, -10), Vector2(9, -4),
				Vector2(29, 0), Vector2(11, 3), Vector2(15, 9), Vector2(0, 3)])
			# Triangulate at full size. Near expiry the subpixel points
			# collapse together if translated to world coordinates first.
			draw_set_transform_matrix(frame)
			draw_colored_polygon(bloom, Color("ff922b"))
			draw_set_transform_matrix(frame.scaled_local(Vector2(0.7, 0.55)))
			draw_colored_polygon(bloom, WHITE)
			draw_set_transform_matrix(Transform2D.IDENTITY)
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
		streaks.append(tip)
		streaks.append(tip - ray * (3.0 + 4.0 * fade))
	draw_multiline(streaks, light, 1.8, true)

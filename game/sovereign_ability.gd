extends Node2D
## The warning and its hit test share the same arena clock and floor projection.
## Marks are committed on cast, so a dodge never moves a target circle.

signal release(kind: StringName, point: Vector2)

const AURA := preload("res://actors/demon/art/aura.png")
const WINDUP := 0.90
const WAVE_RANGE := 440.0
const WAVE_TIME := 0.92
const PROJECTION := Vector2(1.0, 0.39)
const MARK_SIZE := Vector2(58, 28)
const INTERVAL := 0.18
const FLAME_TIME := 0.52

var kind: StringName = &""
var elapsed := 0.0
var origin := Vector2.ZERO
var _marks := PackedVector2Array()
var _spent := false
var _floor: Rect2


func start(phase: int, source: Vector2, target: Vector2, room: Rect2) -> void:
	kind = &"shockwave" if phase == 2 else &"eruption"
	elapsed = 0.0
	origin = source
	_floor = room.grow(38)
	_spent = false
	_marks.clear()
	if kind == &"eruption":
		_marks.append(target)
		# At the walls fold the flanking marks back along the open lane.
		for side: int in [-1, 1]:
			var x := target.x + side * 124.0
			if x < room.position.x or x > room.end.x:
				x = target.x - side * 248.0
			_marks.append(Vector2(x, clampf(target.y + side * 9.0, room.position.y, room.end.y)))
	show()
	queue_redraw()


func cancel() -> void:
	kind = &""
	_marks.clear()
	hide()


func advance(delta: float, feet: Vector2, height: float) -> bool:
	var before := elapsed
	elapsed += delta
	queue_redraw()
	if elapsed < WINDUP:
		return false
	var contact := false
	if kind == &"shockwave":
		if before < WINDUP:
			release.emit(&"heavy", origin)
		# The front crosses a given player only once. Jumping over it or
		# dashing through it spends that crossing, even after landing.
		if not _spent and ((feet - origin) / PROJECTION).length() <= _radius():
			_spent = true
			contact = height < 22.0
		if elapsed >= WINDUP + WAVE_TIME + 0.16:
			cancel()
	else:
		for i in _marks.size():
			var strike := WINDUP + i * INTERVAL
			if before < strike and elapsed >= strike:
				release.emit(&"fire", _marks[i])
				if not _spent and ((feet - _marks[i]) / MARK_SIZE).length_squared() <= 1.0:
					_spent = true
					contact = true
		if elapsed >= WINDUP + 2.0 * INTERVAL + FLAME_TIME:
			cancel()
	return contact


func _radius() -> float:
	return WAVE_RANGE * clampf((elapsed - WINDUP) / WAVE_TIME, 0.0, 1.0)


func _draw() -> void:
	if kind == &"shockwave":
		if elapsed < WINDUP:
			_warning(origin, Vector2(110, 43), elapsed / WINDUP, Color("ff922b"))
		else:
			_wave()
	elif kind == &"eruption":
		for i in _marks.size():
			var strike := WINDUP + i * INTERVAL
			if elapsed < strike:
				_warning(_marks[i], MARK_SIZE, elapsed / strike, Color("ff3544"))
			elif elapsed < strike + FLAME_TIME:
				_flame(_marks[i], (elapsed - strike) / FLAME_TIME)


func _warning(center: Vector2, size: Vector2, charge: float, hot: Color) -> void:
	var pulse := 0.5 + 0.5 * sin(elapsed * 27.0)
	var glow := size * (1.3 + pulse * 0.15)
	draw_texture_rect(AURA, Rect2(center - glow, glow * 2.0), false, Color(1, 0.7, 0.46, 0.68))
	draw_set_transform(center, 0.0, Vector2(1.0, size.y / size.x))
	var r := size.x
	draw_circle(Vector2.ZERO, r, Color(0.23, 0.005, 0.025, 0.58))
	draw_arc(Vector2.ZERO, r, 0, TAU, 64, Color("4c0a13"), 8.0, true)
	draw_arc(Vector2.ZERO, r, 0, TAU, 64, hot, 4.0, true)
	draw_arc(Vector2.ZERO, r * charge, 0, TAU, 64, Color(1.0, 0.93, 0.56, 0.65 + 0.35 * pulse), 3.4, true)
	for i in 10:
		var ray := Vector2.from_angle(TAU * i / 10.0 + elapsed * 1.6)
		var wing := ray.orthogonal() * 5
		var tip := ray * r
		draw_polyline(PackedVector2Array([tip * 0.82 - wing, tip * 1.13, tip * 0.82 + wing]),
			Color("ffe58b"), 2.6, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _wave() -> void:
	var r := _radius()
	var alpha := 1.0 - smoothstep(WAVE_TIME, WAVE_TIME + 0.16, elapsed - WINDUP)
	# Clip the projected ring to the floor as it reaches the back wall.
	var depth := maxf(0.1, r * PROJECTION.y)
	var top := asin(clampf((_floor.position.y - origin.y) / depth, -1, 1))
	var bottom := asin(clampf((_floor.end.y - origin.y) / depth, -1, 1))
	draw_set_transform(origin, 0, PROJECTION)
	for layer in 3:
		var color := [Color("fe380c"), Color("ff9329"), Color("fff6b5")][layer] as Color
		color.a = alpha * (0.4 + 0.30 * layer)
		var radius := maxf(r - 8.0 + layer * 4, 0.2)
		draw_arc(Vector2.ZERO, radius, top, bottom, 48, color, 19.0 - layer * 7.5, true)
		draw_arc(Vector2.ZERO, radius, PI - bottom, PI - top, 48, color, 19.0 - layer * 7.5, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for i in 40:
		var ray := Vector2.from_angle(i * TAU / 40.0) * PROJECTION
		var start := origin + ray * r
		if start.y < _floor.position.y or start.y > _floor.end.y:
			continue
		var lift := (11.0 + sin(i * 43.0 + elapsed * 24.0) * 7.0) * alpha
		draw_line(start, start - ray * 12.0 + Vector2.UP * lift, Color(1, 0.57, 0.09, alpha), 3.0, true)
		if i % 2 == 0:
			draw_texture_rect(AURA, Rect2(start - Vector2(28, 23), Vector2(56, 46)), false, Color(1, 1, 1, alpha))


func _flame(center: Vector2, age: float) -> void:
	var power := (0.55 + 0.45 * smoothstep(0.0, 0.14, age)) * (1.0 - smoothstep(0.26, 1.0, age))
	if power < 0.01:
		return
	var glow := Vector2(125, 177) * power
	draw_texture_rect(AURA, Rect2(center - glow * Vector2(1, 1.65), glow * 2), false)
	draw_set_transform(center, 0, Vector2(1.0, MARK_SIZE.y / MARK_SIZE.x))
	draw_circle(Vector2.ZERO, MARK_SIZE.x * power, Color("ff5617"))
	draw_circle(Vector2.ZERO, MARK_SIZE.x * power * 0.75, Color("ffeda2"))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for i in 7:
		var k := float(i - 3) / 3.0
		var p := center + Vector2(k * 45.0, 8.0 * sin(i * 3.9))
		var high := (193.0 - 90.0 * absf(k) + 26.0 * sin(i * 2.4 + age * 13.0)) * power
		var tip := Vector2(k * 26.0 + 12.0 * sin(age * 20.0 + i), -high)
		for layer in 3:
			var w := (21.0 - layer * 6.0) * power
			var end := tip * (1.0 - layer * 0.2)
			var bend := Vector2(9 * sin(i + elapsed * 13), 0)
			draw_colored_polygon(PackedVector2Array([p - Vector2(w, 0), p + end * 0.44 + bend - Vector2(w * 0.6, 0),
				p + end, p + end * 0.44 + bend + Vector2(w * 0.6, 0), p + Vector2(w, 0)]),
				[Color("c62723"), Color("ff7b15"), Color("fff6ac")][layer])
		draw_line(p + tip + Vector2.UP * 24, p + tip + Vector2.UP * 12, Color(1, 0.82, 0.22, power), 2, true)

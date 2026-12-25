extends Node2D
## Room-local draw calls, driven by arena time (including pause and hit stop).

const GATE := preload("res://actors/demon/art/gate.png")
const VORTEX := preload("res://actors/demon/art/vortex.png")
const AURA := preload("res://actors/demon/art/aura.png")
const CENTRE := Vector2(0, -140)
const FLASH_SECONDS := 0.38

const BREAK_DURATION := 1.25
const GATE_ORIGIN := CENTRE - Vector2(150, 182)

var _break_time := -1.0
var _time := 0.0
var _flash := 0.0
var _spawn := Vector2.ZERO


func reset() -> void:
	_break_time = -1.0
	_time = 0.0
	_flash = 0.0
	queue_redraw()


func burst(world_point: Vector2) -> void:
	_spawn = to_local(world_point)
	_flash = FLASH_SECONDS
	queue_redraw()


func shatter() -> void:
	if _break_time < 0.0:
		_break_time = 0.0
		queue_redraw()


func destroyed() -> bool:
	return _break_time >= BREAK_DURATION


func advance(delta: float) -> void:
	if destroyed():
		return
	if _break_time >= 0.0:
		_break_time = minf(BREAK_DURATION, _break_time + delta)
		if is_equal_approx(_break_time, BREAK_DURATION):
			_break_time = BREAK_DURATION
	_time += delta
	_flash = maxf(0.0, _flash - delta)
	queue_redraw()


func _draw() -> void:
	if _break_time >= 0.0:
		_draw_break()
		return
	var pulse := 0.5 + 0.5 * sin(3.2 * _time + 0.4 * sin(5.5 * _time))
	var flash := _flash / FLASH_SECONDS
	# Two different projections of the same light on the masonry and on the floor.
	_glow(CENTRE, Vector2(242, 276), 0.40 + 0.13 * pulse + 0.46 * flash)
	_glow(Vector2(0, -9), Vector2(282, 66), 0.39 + 0.16 * pulse + 0.35 * flash)
	_draw_vortex(-_time * 1.64, 1.0, 1.0)
	_draw_vortex(_time * 0.83, 0.92 + 0.045 * pulse, 0.32)
	_draw_sparks()
	draw_texture_rect(GATE, Rect2(GATE_ORIGIN, Vector2(300, 340)), false)
	for side: int in [-1, 1]:
		_glow(CENTRE + Vector2(side * 15, -121), Vector2(24, 21), 0.16 + 0.47 * pulse + 0.26 * flash)
		_glow(CENTRE + Vector2(side * 77, 0), Vector2(58, 153), 0.18 + 0.13 * pulse)
	_glow(CENTRE + Vector2(0, 103), Vector2(124, 50), 0.28 + 0.23 * pulse)
	_draw_embers()
	if _flash > 0.0:
		_draw_burst(flash)


func _glow(point: Vector2, radii: Vector2, opacity: float) -> void:
	draw_texture_rect(AURA, Rect2(point - radii, radii * 2.0), false, Color(1, 1, 1, opacity))


func _draw_vortex(angle: float, size: float, opacity: float) -> void:
	# Spin in circular space before projecting the opening onto the oval arch.
	var aperture := Transform2D(0.0, Vector2(1, 1.28) * size, 0.0, CENTRE)
	draw_set_transform_matrix(aperture * Transform2D(angle, Vector2.ZERO))
	draw_texture_rect(VORTEX, Rect2(-96, -96, 192, 192), false, Color(1, 1, 1, opacity))
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_sparks() -> void:
	# Light is drawn into the opening while the surrounding cinders rise.
	var sparks := PackedVector2Array()
	var colors := PackedColorArray()
	for i in 11:
		var life := fposmod(_time * 0.72 + i * 0.618, 1.0)
		var radius := 76.0 - life * 57.0
		var ray := Vector2.from_angle(i * 2.7 - life * 3.8)
		var p := CENTRE + ray * Vector2(1, 1.28) * radius
		var light := sin(PI * life)
		_glow(p, Vector2(10, 10), light * 0.70)
		sparks.append(p)
		sparks.append(p + ray.orthogonal() * light * 5.0)
		colors.append(Color(1, 0.93, 0.55, light))
	draw_multiline_colors(sparks, colors, 1.3, true)


func _draw_embers() -> void:
	# Deterministic lifetimes bound both draw count and memory during the fight.
	var embers := PackedVector2Array()
	var colors := PackedColorArray()
	for i in 36:
		var life := fposmod(_time * (0.42 + 0.13 * (i % 5)) + i * 0.618, 1.0)
		var x := sin(i * 5.81) * 116.0 + sin(i + life * 7.0) * 8.0
		var y := -21.0 - life * (205.0 + 32.0 * (i % 5))
		var heat := sin(PI * life)
		var point := Vector2(x, y)
		embers.append(point)
		embers.append(point + Vector2(1, 2 + i % 4))
		colors.append(Color(1, 0.32 + heat * 0.50, 0.21, heat))
		if i % 3 == 0:
			_glow(point, Vector2(10, 13), heat * 0.56)
	draw_multiline_colors(embers, colors, 1.5, true)


func _draw_burst(remaining: float) -> void:
	var life := 1.0 - remaining
	var source := _spawn - Vector2(0, 83)
	var sweep := CENTRE.lerp(source, smoothstep(0.0, 0.32, life))
	_glow(CENTRE, Vector2(157, 192), remaining)
	_glow(sweep, Vector2(110, 174), remaining)
	_glow(_spawn, Vector2(120, 28), remaining)
	draw_set_transform(_spawn, 0.0, Vector2(1, 0.26))
	draw_arc(Vector2.ZERO, 18.0 + 68.0 * sqrt(life), 0.0, TAU, 40, Color(1, 0.72, 0.24, remaining), 3.0, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var rays := PackedVector2Array()
	for i in 17:
		var dir := Vector2.from_angle(i * TAU / 17.0) * Vector2(1.0, 1.29)
		var p := sweep + dir * (24 + 72 * life + (i % 3) * 8)
		rays.append(p)
		rays.append(p + dir * 22.0 * remaining)
	draw_multiline(rays, Color(1, 0.91, 0.58, remaining), 2.0, true)


# Cut along masonry seams in the original gate texture. Keep the two feet
# anchored, throw the arch stones outwards and drop its crest between them.
func _draw_break() -> void:
	var pull := 1.0 - smoothstep(0.0, 0.34, _break_time)
	if pull > 0:
		_draw_vortex(-_time * 5.5, pull, pull)
	var elapsed := maxf(0.0, _break_time - 0.12)
	var cooled := smoothstep(0.14, 1.12, _break_time)
	var tint := Color.WHITE.lerp(Color("6f6068"), cooled)
	for side: int in [-1, 1]:
		_stone(side, [Vector2(0, 537), Vector2(86, 551), Vector2(118, 529), Vector2(172, 544),
			Vector2(300, 544), Vector2(300, 680), Vector2(0, 680)], Vector2.ZERO, Vector2.ZERO, 0, 0, tint)
		_stone(side, [Vector2(0, 0), Vector2(146, 0), Vector2(147, 99), Vector2(176, 125),
			Vector2(208, 137), Vector2(237, 168), Vector2(237, 201), Vector2(300, 201),
			Vector2(300, 299), Vector2(142, 299), Vector2(99, 280), Vector2(0, 299)],
			Vector2(150, 197), Vector2(side * 64, -24), 1.12, elapsed / 0.83, tint)
		_stone(side, [Vector2(0, 299), Vector2(99, 280), Vector2(142, 299), Vector2(300, 299),
			Vector2(300, 416), Vector2(172, 416), Vector2(111, 390), Vector2(55, 408), Vector2(0, 389)],
			Vector2(107, 355), Vector2(side * 166, -16), -1.29, elapsed / 0.67, tint)
		_stone(side, [Vector2(0, 389), Vector2(55, 408), Vector2(111, 390), Vector2(172, 416),
			Vector2(300, 416), Vector2(300, 544), Vector2(172, 544), Vector2(118, 529),
			Vector2(86, 551), Vector2(0, 537)], Vector2(90, 472), Vector2(side * 125, -8),
			0.46, elapsed / 0.58, tint)
	_stone(-1, [Vector2(146, 0), Vector2(454, 0), Vector2(453, 99), Vector2(424, 125),
		Vector2(392, 137), Vector2(363, 168), Vector2(363, 201), Vector2(237, 201),
		Vector2(237, 168), Vector2(208, 137), Vector2(176, 125), Vector2(147, 99)],
		Vector2(300, 106), Vector2(0, -18), -0.22, elapsed / 0.76, tint)
	if _break_time < 0.52:
		var heat := 1.0 - _break_time / 0.52
		_glow(CENTRE, Vector2(290, 342), heat)
		_glow(CENTRE, Vector2(124, 140), heat)
		for i in 25:
			var ray := Vector2.from_angle(i * TAU / 25)
			var p := CENTRE + ray * (26 + i % 4 * 10 + (1.0 - heat) * 164)
			draw_line(p, p + ray * 24 * heat, Color(1.0, 0.76, 0.3, heat), 2, true)
	elif _break_time < BREAK_DURATION:
		var heat := sin(PI * (_break_time - 0.52) / (BREAK_DURATION - 0.52))
		_glow(Vector2(0, -12), Vector2(220, 48), heat * 0.7)


func _stone(side: int, points: PackedVector2Array, pivot: Vector2, landing: Vector2,
		roll: float, progress: float, tint: Color) -> void:
	var tex := PackedVector2Array()
	var t := clampf(progress, 0.0, 1.0)
	var from := GATE_ORIGIN + pivot * 0.5
	if side > 0:
		from.x = -from.x
	for i in points.size():
		var pixel := points[i]
		if side > 0:
			pixel.x = 600.0 - pixel.x
		tex.append(pixel / Vector2(600, 680))
		points[i] = GATE_ORIGIN + pixel * 0.5 - from
	var center := Vector2(lerpf(from.x, landing.x, t), lerpf(from.y, landing.y, t * t))
	center.y -= 31.0 * sin(t * PI)
	draw_set_transform(center, side * roll * t, Vector2.ONE * lerpf(1.0, 0.77, t))
	draw_polygon(points, PackedColorArray([tint]), tex, GATE)
	draw_set_transform_matrix(Transform2D.IDENTITY)

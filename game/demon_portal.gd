extends Node2D
## Room-local draw calls, driven by arena time (including pause and hit stop).

const GATE := preload("res://actors/demon/art/gate.png")
const VORTEX := preload("res://actors/demon/art/vortex.png")
const AURA := preload("res://actors/demon/art/aura.png")
const CENTRE := Vector2(0, -140)
const FLASH_SECONDS := 0.38

var _time := 0.0
var _flash := 0.0
var _spawn := Vector2.ZERO


func reset() -> void:
	_time = 0.0
	_flash = 0.0
	queue_redraw()


func burst(world_point: Vector2) -> void:
	_spawn = to_local(world_point)
	_flash = FLASH_SECONDS
	queue_redraw()


func advance(delta: float) -> void:
	_time += delta
	_flash = maxf(0.0, _flash - delta)
	queue_redraw()


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(3.2 * _time + 0.4 * sin(5.5 * _time))
	var flash := _flash / FLASH_SECONDS
	# Two different projections of the same light on the masonry and on the floor.
	_glow(CENTRE, Vector2(242, 276), 0.40 + 0.13 * pulse + 0.46 * flash)
	_glow(Vector2(0, -9), Vector2(282, 66), 0.39 + 0.16 * pulse + 0.35 * flash)
	_draw_vortex(-_time * 1.64, 1.0, 1.0)
	_draw_vortex(_time * 0.83, 0.92 + 0.045 * pulse, 0.32)
	_draw_sparks()
	draw_texture_rect(GATE, Rect2(CENTRE - Vector2(150, 182), Vector2(300, 340)), false)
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
	for i in 11:
		var life := fposmod(_time * 0.72 + i * 0.618, 1.0)
		var radius := 76.0 - life * 57.0
		var ray := Vector2.from_angle(i * 2.7 - life * 3.8)
		var p := CENTRE + ray * Vector2(1, 1.28) * radius
		var light := sin(PI * life)
		_glow(p, Vector2(10, 10), light * 0.70)
		draw_line(p, p + ray.orthogonal() * light * 5.0, Color(1, 0.93, 0.55, light), 1.3, true)


func _draw_embers() -> void:
	# Deterministic lifetimes bound both draw count and memory in an endless fight.
	for i in 36:
		var life := fposmod(_time * (0.42 + 0.13 * (i % 5)) + i * 0.618, 1.0)
		var x := sin(i * 5.81) * 116.0 + sin(i + life * 7.0) * 8.0
		var y := -21.0 - life * (205.0 + 32.0 * (i % 5))
		var heat := sin(PI * life)
		var point := Vector2(x, y)
		draw_line(point, point + Vector2(1, 2 + i % 4), Color(1, 0.32 + heat * 0.50, 0.21, heat), 1.5, true)
		if i % 3 == 0:
			_glow(point, Vector2(10, 13), heat * 0.56)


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
	for i in 17:
		var dir := Vector2.from_angle(i * TAU / 17.0) * Vector2(1.0, 1.29)
		var p := sweep + dir * (24 + 72 * life + (i % 3) * 8)
		draw_line(p, p + dir * 22.0 * remaining, Color(1, 0.91, 0.58, remaining), 2.0, true)

extends Node2D
## One charged bolt per long gun. The flash and wake follow the exact
## collision segment even when its shooter moves during the afterglow.

const LIFE := 0.24
const BLUE := Color("2672ff")
const CYAN := Color("43dfff")
const ICE := Color("c6fbff")
const WHITE := Color.WHITE
const ORBIT := 12
const RAYS := 10

static var _glow: GradientTexture2D
var _muzzle := Vector2.ZERO
var _direction := Vector2.RIGHT
var _power := 0.0
var _clock := 0.0
var _age := LIFE
var _origin := Vector2.ZERO
var _angle := 0.0
var _length := 0.0
var _impacts := PackedVector2Array()
var _sparks := PackedVector2Array()
var _rays := PackedVector2Array()


func _init() -> void:
	_rays.resize(2 * RAYS)
	_sparks.resize(2 * ORBIT)
	if _glow == null:
		_glow = GradientTexture2D.new()
		_glow.width = 96
		_glow.height = 96
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5)
		_glow.fill_to = Vector2(1.0, 0.5)
		var profile := Gradient.new()
		profile.offsets = PackedFloat32Array([0.0, 0.24, 0.58, 1.0])
		profile.colors = PackedColorArray([WHITE, Color(WHITE, 0.72), Color(WHITE, 0.19), Color(WHITE, 0.0)])
		_glow.gradient = profile


func charge(origin: Vector2, direction: Vector2, amount: float) -> void:
	if _power <= 0.0 and amount <= 0.0:
		return
	if _power <= 0.0:
		_clock = 0.0
		_sparks.resize(2 * ORBIT)
	_muzzle = origin
	_direction = direction
	_power = clampf(amount, 0.0, 1.0)
	queue_redraw()


func fire(start: Vector2, end: Vector2, impacts: PackedVector2Array) -> void:
	_power = 0.0
	_origin = start
	_angle = (end - start).angle()
	_length = start.distance_to(end)
	_impacts = impacts
	_age = 0.0
	_sparks.resize(2 * clampi(ceili(_length / 16.0), ORBIT, 72))
	queue_redraw()


func advance(delta: float) -> void:
	if _age >= LIFE and _power <= 0.0:
		return
	_clock += delta
	_age += delta
	queue_redraw()


func clear() -> void:
	_age = LIFE
	_power = 0.0
	_impacts.clear()
	queue_redraw()


func _draw() -> void:
	var local := global_transform.affine_inverse()
	if _age < LIFE:
		var phase := _age / LIFE
		draw_set_transform_matrix(local * Transform2D(_angle, _origin))
		_draw_shot(phase)
		_burst(phase, 1.3)
		for i in _impacts.size():
			draw_set_transform_matrix(local * Transform2D(_angle + 0.9 * i, _impacts[i]))
			_burst(phase, 0.9)
	if _power > 0.0:
		draw_set_transform_matrix(local * Transform2D(_direction.angle(), _muzzle))
		_draw_charge()


func _halo(radius: float, tint: Color) -> void:
	var extent := Vector2.ONE * radius
	draw_texture_rect(_glow, Rect2(-extent, extent * 2.0), false, tint)


func _draw_charge() -> void:
	# Inward-flying flecks tighten around the muzzle. A complete white
	# ring and a horizontal flare mark a shot that can now be released.
	var intensity := sqrt(_power)
	var ready_to_fire := _power >= 1.0
	var pulse := 1.0 + 0.1 * sin(30.0 * _clock)
	var radius := (1.0 + intensity * 6.0) * pulse
	_halo(radius * 5.6, Color(BLUE, 0.82 * intensity))
	_halo(radius * 3.2, Color(CYAN, intensity))
	for i in ORBIT:
		var t := fposmod(i * 0.392 + _clock * (2.2 + 0.18 * (i % 4)), 1.0)
		var axis := Vector2.from_angle(2.4 * i + 1.7 * _clock)
		var tip := axis * (radius + (1.0 - t) * 34.0)
		_sparks[i * 2] = tip
		_sparks[i * 2 + 1] = tip + axis * (0.25 + 7.5 * t * intensity)
	draw_multiline(_sparks, Color(CYAN, intensity), 1.7, true)
	draw_arc(Vector2.ZERO, 14.0, -PI * 0.5, TAU * _power - PI * 0.5, 34,
			WHITE if ready_to_fire else CYAN, 1.7, true)
	draw_circle(Vector2.ZERO, radius, WHITE, true, -1.0, true)
	if ready_to_fire:
		draw_line(Vector2(-17, 0), Vector2(31, 0) * pulse, ICE, 2.0, true)


func _draw_shot(t: float) -> void:
	if _length < 1.0:
		return
	var fade := 1.0 - smoothstep(0.12, 0.9, t)
	var tip := Vector2(_length, 0)
	var tail := tip * smoothstep(0.35, 1.0, t)
	var width := 1.0 + 11.0 * fade
	draw_line(tail, tip, Color(BLUE, 0.16 * fade), width * 4.0, true)
	draw_line(tail, tip, Color(BLUE, 0.53 * fade), width * 2.3, true)
	draw_line(tail, tip, Color(CYAN, fade), width * 1.55, true)
	draw_line(tail, tip, Color(WHITE, fade), width, true)
	if tail.x > 0.0:
		draw_circle(tail, width * 0.5, Color(WHITE, fade), true, -1.0, true)

	# A pair of broken rail trails shear away from the core. Clamp their
	# forward travel to the same endpoint as the beam.
	var spread := 1.0 - (1.0 - t) * (1.0 - t)
	for i in _sparks.size() >> 1:
		var phase := 0.5 + 0.5 * sin(1.9 * i * i + 1.12)
		var x := fposmod(i * 0.38197 + 0.03, 1.0) * _length
		var side := 1.0 if i % 2 else -1.0
		var y := (7.0 + phase * 8.0 + spread * (5.0 + 30.0 * phase)) * side
		var front := Vector2(minf(x + spread * (12 + i % 7 * 6), _length), y)
		var streak := (16.0 + 13.0 * cos(i * 4.32)) * (1.0 - t)
		_sparks[2 * i] = front
		_sparks[2 * i + 1] = front - Vector2(minf(front.x, streak), 6.0 * side * phase * (1.0 - t))
	draw_multiline(_sparks, Color(BLUE, 0.72 * (1.0 - t)), 4.0, true)
	draw_multiline(_sparks, Color(CYAN, 1.0 - t), 1.8, true)


func _burst(t: float, size: float) -> void:
	var glow := 1.0 - smoothstep(0.0, 0.78, t)
	if glow > 0.01:
		_halo(58.0 * size, Color(BLUE, glow))
		_halo(31.0 * size, Color(CYAN, glow))
		draw_circle(Vector2.ZERO, 10.0 * glow * size, WHITE, true, -1.0, true)
	for i in RAYS:
		var axis := Vector2.from_angle(i * 2.4 + 0.31 + sin(i * 7.0) * 0.33)
		var tip := axis * (7.0 + t * (37.0 + 25.0 * cos(1.41 * i))) * size
		_rays[2 * i] = tip
		_rays[2 * i + 1] = tip + axis * (1.0 - t) * (6 + i % 3 * 10)
	draw_multiline(_rays, Color(BLUE, 1.0 - t), 5.0, true)
	draw_multiline(_rays, Color(ICE, 1.0 - t), 2.0, true)

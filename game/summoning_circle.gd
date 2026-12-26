extends Node2D
## Ground seal anchored to an incoming demon's feet. The caster's clock drives
## the entire effect, including the spark that traces the five strokes.

const PLANE := Vector2(1.0, 0.42)
const RIM := 89.0
const STAR := 67.0
const SIGILS := [
	[Vector2(-5, -5), Vector2(0, 1), Vector2(5, -5), Vector2(0, 1), Vector2(0, 6)],
	[Vector2(-5, 5), Vector2(-2, -6), Vector2(5, 0), Vector2(0, 2)],
	[Vector2(5, -4), Vector2(-4, -4), Vector2(2, 5), Vector2(2, -6)],
	[Vector2(-4, -6), Vector2(-4, 5), Vector2(5, -5), Vector2(5, 6)],
	[Vector2(0, -6), Vector2(-4, 1), Vector2(0, 5), Vector2(4, 1), Vector2(0, -6)],
]

var _halo := GradientTexture2D.new()
var _ring := PackedVector2Array()
var _star := PackedVector2Array()
var _inscription := PackedVector2Array()
var _charge := 0.0
var _arrival := 0.0


func _init() -> void:
	_halo.width = 64
	_halo.height = 64
	_halo.fill = GradientTexture2D.FILL_RADIAL
	_halo.fill_from = Vector2(0.5, 0.5)
	_halo.fill_to = Vector2(1, 0.5)
	_halo.gradient = Gradient.new()
	_halo.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	for i in 65:
		_ring.append(Vector2.from_angle(i * TAU / 64.0) * PLANE * RIM)
	for i in 6:
		_star.append(Vector2.UP.rotated(i * TAU * 2 / 5) * PLANE * STAR)
	# Keep glyphs in circular space so they turn with the outer seal.
	for i in 20:
		var ray := Vector2.UP.rotated(i * TAU / 20.0)
		var basis := Transform2D(ray.orthogonal(), -ray, ray * 78)
		var glyph: Array = SIGILS[i % SIGILS.size()]
		for j in range(1, glyph.size()):
			_inscription.append(basis * glyph[j - 1])
			_inscription.append(basis * glyph[j])


func show_ritual(progress: float) -> void:
	_charge = clampf(progress, 0.0, 1.0)
	_arrival = 0.0
	modulate.a = smoothstep(0.0, 0.18, _charge)
	show()
	queue_redraw()


func show_arrival(progress: float) -> void:
	_charge = 1.0
	_arrival = clampf(progress, 0.0, 1.0)
	modulate.a = 1.0 - smoothstep(0.12, 1.0, _arrival)
	visible = _arrival < 1.0
	queue_redraw()


func _glow(p: Vector2, radius: Vector2, tint: Color) -> void:
	draw_texture_rect(_halo, Rect2(p - radius, radius * 2), false, tint)


func _draw() -> void:
	var bloom := smoothstep(0.0, 0.18, _charge)
	var clock := _charge + _arrival * 0.34
	var rise := smoothstep(0.64, 1.0, _charge)
	var pulse := 0.5 + 0.5 * cos(clock * TAU * 3)
	var ink := Color("ee67ff").lerp(Color("ffcd87"), rise)
	var size := 0.6 + 0.4 * bloom

	# Project the geometry before stroking so the far edge stays legible.
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * size)
	_glow(Vector2.ZERO, PLANE * 143.0, Color(0.57, 0, 0.97, 0.65 + pulse * 0.2))
	draw_set_transform(Vector2.ZERO, 0, PLANE * size)
	draw_circle(Vector2.ZERO, RIM, Color(0.11, 0.01, 0.17, 0.73))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * size)
	_glow(Vector2.ZERO, PLANE * 86.0, Color(0.78, 0, 0.6, 0.45 + rise * 0.41))
	draw_polyline(_ring, Color(0.6, 0.06, 1.0, 0.30), 10 + 4 * pulse, true)
	draw_polyline(_ring, Color("fb61f3"), 2.0, true)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * size * (STAR / RIM))
	draw_polyline(_ring, Color("cc66ff"), 2.2, true)
	draw_set_transform_matrix(Transform2D(0.0, PLANE * size, 0.0, Vector2.ZERO)
		* Transform2D(clock * 1.45, Vector2.ZERO))
	draw_multiline(_inscription, ink, 2.1, true)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * size)
	draw_polyline(_star, Color("76288d"), 2.0, true)
	var stroke := smoothstep(0.06, 0.57, _charge) * 5
	var segment := mini(4, int(stroke))
	var trace := _star.slice(0, segment + 1)
	trace.append(_star[segment].lerp(_star[segment + 1], stroke - segment))
	draw_polyline(trace, Color(1, 0.06, 0.66, 0.39), 8 + 2 * pulse, true)
	draw_polyline(trace, ink, 3.6, true)
	draw_polyline(trace, Color("fff6c8"), 1.6, true)
	for p in trace:
		_glow(p, Vector2(15, 12), Color("ff44bc"))
	for p in trace:
		draw_circle(p, 3, Color("fff9b7"), true, -1, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)

	# Each mote spirals up from the seal, then flies out on materialization.
	var motes := PackedVector2Array()
	var colors := PackedColorArray()
	for i in 24:
		var age := fposmod(i * 0.618 + clock * (1.3 + i % 3 * 0.32), 1.0)
		var light := sin(age * PI)
		var ray := Vector2.from_angle(i * 2.4 + clock * 1.6)
		var p := ray * PLANE * (78.0 * size - age * 25 + _arrival * 84)
		p.y -= age * (26 + _charge * 54 + _arrival * 106)
		motes.append(p)
		motes.append(p + (Vector2.UP + ray * _arrival) * light * (4 + _arrival * 12))
		colors.append(Color(ink if i % 2 == 0 else Color("fff3a3"), light))
	draw_multiline_colors(motes, colors, 1.8, true)
	if rise > 0:
		_flare(rise)


func _flare(rise: float) -> void:
	var flash := rise * (1.0 - smoothstep(0.0, 0.72, _arrival))
	if flash <= 0:
		return
	_glow(Vector2(0, -39), Vector2(112, 139), Color(0.95, 0.1, 0.88, flash * 0.76))
	_glow(Vector2(0, -5), Vector2(96, 53), Color(1, 0.28, 0.18, flash))
	var height := 180.0 * flash * flash
	var colors := PackedColorArray([Color(1, 0.64, 1, 0.87 * flash),
		Color(1, 0.12, 0.88, 0), Color(1, 0.78, 0.93, 0)])
	for i in 9:
		var side := (i - 4.0) / 4.0
		var foot := Vector2(side * 57.0, 2.0)
		var tip := Vector2(side * 75.0, -height * (1 - absf(side) * 0.46) * (1 - (i * 7 % 4) * 0.09))
		for wing in [Vector2.LEFT, Vector2.RIGHT]:
			draw_primitive(PackedVector2Array([foot, foot + wing * 13, tip]), colors, PackedVector2Array())
	_glow(Vector2.ZERO, Vector2(75, 23), Color(1, 0.61, 0.16, flash))
	_glow(Vector2.ZERO, Vector2(50, 14), Color(1, 0.96, 0.7, flash))

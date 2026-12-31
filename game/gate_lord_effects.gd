extends Node2D
## Encounter-driven paint. World marks, sockets, particles and charge-up cues
## all use the simulation clock, including during hit-stop and replay.

const Jet := preload("res://game/fire_jet.gd")
const PLANE := Vector2(1.0, 0.42)
const INK := Color("1e0c14")
const GOLD := Color("ffbd54")
const LIGHT := Color("fff7c3")
const BLOOD := Color("e40c38")
const ROSE := Color("ff8590")
const FIRE := Color("ff6711")
const COIL := Color("67ebff")
const COLD := Color("9954ec")
const FLAME := [Color("be2810"), Color("ff6c0e"), Color("ffdf5d")]
const IDENTITY := Transform2D.IDENTITY
static var _link := PackedVector2Array([Vector2(-7, 0), Vector2(-6, -3), Vector2(-4, -4),
	Vector2(4, -4), Vector2(6, -3), Vector2(7, 0), Vector2(6, 3),
	Vector2(4, 4), Vector2(-4, 4), Vector2(-6, 3), Vector2(-7, 0)])

var _rig: EmberGuard
var _state: Dictionary
var _feet: Vector2
var _clock: float
var _t: float
var _action: StringName
var _facing: float
var _floor := Node2D.new()
var _hum := AudioStreamPlayer.new()
static var _halo: GradientTexture2D
static var _motor: AudioStreamWAV


func _init() -> void:
	z_index = 2
	# The zero-height child sorts under all feet but above the street.
	_floor.z_as_relative = false
	_floor.draw.connect(_draw_floor)
	add_child(_floor)
	_hum.bus = &"SFX"
	add_child(_hum)
	if _halo == null:
		_halo = GradientTexture2D.new()
		_halo.width = 96
		_halo.height = 96
		_halo.fill = GradientTexture2D.FILL_RADIAL
		_halo.fill_from = Vector2(0.5, 0.5)
		_halo.fill_to = Vector2(1, 0.5)
		_halo.gradient = Gradient.new()
		_halo.gradient.offsets = PackedFloat32Array([0, 0.35, 0.69, 1])
		_halo.gradient.colors = PackedColorArray([Color.WHITE, Color(Color.WHITE, 0.65),
			Color(Color.WHITE, 0.15), Color(Color.WHITE, 0)])
	hide()


static func _paint(rig: EmberGuard, part: StringName, pixel: Vector2) -> Vector2:
	var layer := rig.get_part(part)
	return layer.to_global(layer.offset + pixel)


# Measure the final, mirrored paint after IK. Collision code shares these points.
static func socket(rig: EmberGuard, where: StringName) -> Vector2:
	match where:
		&"eye":
			return _paint(rig, &"head", Vector2(284, 150))
		&"hand":
			return rig.get_grip_point(&"near").global_position
		&"furnace":
			return _paint(rig, &"torso", Vector2(392, 258))
		&"sword":
			var blade := rig.weapon_segment(&"far")
			if blade.size() == 2:
				return blade[1]
	return rig.global_position


func clear() -> void:
	stop_audio()
	_rig = null
	_state = {}
	hide()


func stop_audio() -> void:
	_hum.stop()


func present(rig: EmberGuard, state: Dictionary) -> void:
	_rig = rig
	_state = state
	_feet = rig.global_position
	_clock = state.clock
	_t = clampf(state.t, 0.0, 1.0)
	_action = state.action
	_facing = state.get(&"facing", signf(rig.global_transform.x.x))
	self_modulate.a = 1.0 - smoothstep(0.79, 1, _t) if _action == &"death" else 1.0
	visible = not _action.is_empty() or state.rage or state.hot > 0 or state.blink > 0.0 \
		or not state.objects.is_empty() or not state.trails.is_empty()
	if _action == &"magnet" and is_inside_tree() and get_parent().get(&"effects_enabled") != false:
		if not _hum.playing:
			if _motor == null:
				_motor = _coil_sound()
			_hum.stream = _motor
			_hum.play()
		_hum.volume_db = -19 + _t * 12
		_hum.pitch_scale = 0.77 + 0.38 * _t + 0.3 * _t * _t
	elif _hum.playing:
		stop_audio()
	if visible:
		_floor.queue_redraw()
		queue_redraw()


# A seamless 250 ms induction buzz. Integral cycles keep the loop click-free.
static func _coil_sound() -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 16000
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	clip.loop_end = 4000
	var bytes := PackedByteArray()
	bytes.resize(clip.loop_end * 2)
	for i in clip.loop_end:
		var phase := TAU * i / clip.loop_end
		var rotor := 0.48 * sin(20 * phase) + 0.25 * sin(40 * phase + 0.85 * sin(4 * phase))
		var buzz := 0.14 * sin(61 * phase) + 0.1 * sin(100 * phase)
		bytes.encode_s16(i * 2, roundi(31000 * (rotor + buzz) * (0.85 + 0.15 * cos(phase))))
	clip.data = bytes
	return clip


func _glow(at: Vector2, extent: Vector2, color: Color) -> void:
	draw_texture_rect(_halo, Rect2(at - extent, extent * 2), false, color)


func _star(at: Vector2, r: float, color: Color) -> void:
	if r < 0.1:
		return
	draw_colored_polygon(PackedVector2Array([
		at + Vector2.LEFT * r * 2, at + Vector2(-0.13, -0.13) * r,
		at + Vector2.UP * r, at + Vector2(0.13, -0.13) * r,
		at + Vector2.RIGHT * r * 2, at + Vector2(0.13, 0.13) * r,
		at + Vector2.DOWN * r, at + Vector2(-0.13, 0.13) * r]), color)


func _draw_floor() -> void:
	if not visible or _state.is_empty():
		return
	match _action:
		&"magnet", &"blast", &"overheat", &"eruption":
			var charging := _action == &"magnet" or _action == &"overheat"
			var r := 440.0 if _action == &"overheat" or _action == &"eruption" else 240.0
			var alpha := 1.0 if charging else 1.0 - _t
			_floor.draw_set_transform(_feet, 0, PLANE)
			_floor.draw_circle(Vector2.ZERO, r, Color(BLOOD, (0.11 + 0.14 * _t) * alpha))
			_floor.draw_arc(Vector2.ZERO, r, 0, TAU, 80, Color(INK, 0.72 * alpha), 7, true)
			_floor.draw_arc(Vector2.ZERO, r, 0, TAU, 80, Color(FIRE, alpha), 3, true)
			_floor.draw_arc(Vector2.ZERO, r * _t, 0, TAU, 80, Color(LIGHT, alpha), 3, true)
			for i in 24:
				var angle := TAU * i / 24 + _clock * 0.22
				_floor.draw_arc(Vector2.ZERO, r - 8, angle, angle + 0.13, 5, Color(GOLD, alpha), 2, true)
			if _action == &"magnet":
				for i in 4:
					var f := fposmod(i * 0.25 + _clock * 0.58, 1.0)
					_floor.draw_arc(Vector2.ZERO, 690 * (1.0 - f), 0, TAU, 84, Color(COIL, 0.64 * sin(PI * f)), 3, true)
		&"shackle":
			_floor.draw_set_transform(_state.aim, 0, PLANE)
			_floor.draw_circle(Vector2.ZERO, 43, Color(INK, 0.68))
			_floor.draw_arc(Vector2.ZERO, 42, 0, TAU, 36, GOLD, 3, true)
			_floor.draw_arc(Vector2.ZERO, 4 + 36 * _t, 0, TAU, 36, LIGHT, 2, true)
	_floor.draw_set_transform_matrix(IDENTITY)
	for trail: Dictionary in _state.trails:
		_floor.draw_line(trail.a, trail.b, Color(INK, 0.82 * trail.life), 21, true)
		_floor.draw_line(trail.a, trail.b, Color(FIRE, trail.life), 13, true)
		_floor.draw_line(trail.a, trail.b, Color(LIGHT, trail.life), 4, true)


func _draw() -> void:
	if not is_instance_valid(_rig) or _state.is_empty():
		return
	if _action == &"death":
		_death()
		return
	for obj: Dictionary in _state.objects:
		if obj.kind == &"ring":
			_shackle(obj)
		else:
			_crystal(obj)
	if _state.blink > 0:
		_wisps(_state.from, _state.blink)
		_wisps(_feet, _state.blink)
	match _state.skin:
		&"kragmol": _cyclops()
		&"velzar": _vampire()
		&"gornox": _forge()


# Alternate open oval links and edge-on links so the tether reads in motion.
func _chain(a: Vector2, b: Vector2, sag := 0.0) -> void:
	if a.distance_squared_to(b) < 12:
		return
	var count := clampi(roundi(a.distance_to(b) / 19.0), 1, 46)
	var p := a
	for i in count:
		var u := float(i + 1) / count
		var q := a.lerp(b, u) + Vector2.DOWN * sin(PI * u) * sag
		draw_set_transform(p.lerp(q, 0.5), (q - p).angle())
		var half := p.distance_to(q) * 0.5
		draw_polyline(_link, INK, 6, true)
		draw_polyline(_link, Color("996245"), 3.5, true)
		draw_polyline(_link.slice(1, 5), Color("ffdaa0"), 1.4, true)
		var edge := Vector2(4, 0)
		var span := Vector2(half * 2 - 4, 0)
		draw_line(edge, span, INK, 5, true)
		draw_line(edge, span, Color("b4754d"), 3, true)
		draw_line(edge - Vector2.DOWN, span - Vector2.DOWN, LIGHT, 1, true)
		p = q
	draw_set_transform_matrix(IDENTITY)


func _hook(at: Vector2, angle: float) -> void:
	draw_set_transform(at, angle)
	var shape := PackedVector2Array([Vector2(-33, -4), Vector2(-5, -6), Vector2(6, -3), Vector2(12, 5),
		Vector2(13, 16), Vector2(6, 25), Vector2(-5, 28), Vector2(-16, 24), Vector2(-24, 12),
		Vector2(-10, 13), Vector2(-14, 16), Vector2(-7, 21), Vector2(1, 20), Vector2(5, 15),
		Vector2(4, 8), Vector2(-2, 5), Vector2(-33, 4)])
	draw_colored_polygon(shape, Color("7c5444"))
	shape.append(shape[0])
	draw_polyline(shape, INK, 3.2, true)
	draw_polyline(PackedVector2Array([Vector2(-31,-2), Vector2(-5,-3), Vector2(4,0),
		Vector2(9,7), Vector2(10,15), Vector2(6,21), Vector2(-2,24)]), Color("eec9ad"), 3, true)
	draw_line(Vector2(-21, 14), Vector2(-14, 21), LIGHT, 2.1, true)
	draw_arc(Vector2(-33,0), 6, 0, TAU, 16, INK, 6, true)
	draw_arc(Vector2(-33,0), 6, 0, TAU, 16, GOLD, 3, true)
	for x in [-28, -23]:
		draw_line(Vector2(x,-6), Vector2(x,6), INK, 5, true)
		draw_line(Vector2(x,-6), Vector2(x,5), GOLD, 2.5, true)
	draw_set_transform_matrix(IDENTITY)


func _shackle(obj: Dictionary) -> void:
	var at: Vector2 = obj.pos - Vector2(0, 22)
	_glow(obj.pos, Vector2(64, 19), Color(FIRE, 0.8))
	for side in [-1, 1]:
		_chain(at + Vector2(side * 13, 2), obj.target + Vector2(side * 21, 0))
	draw_arc(at, 18, 0, TAU, 28, INK, 14, true)
	draw_arc(at, 18, 0, TAU, 28, Color("75412b"), 9, true)
	draw_arc(at, 20, PI * 0.94, PI * 1.93, 18, Color("ffca86"), 3, true)
	draw_arc(at, 16, 0, PI, 16, Color("db905b"), 2, true)
	draw_arc(at, 28, -PI * 0.5, TAU * obj.hp - PI * 0.5, 30, GOLD, 2, true)
	for dx in [-18, 0, 18]:
		var bolt := at + Vector2(dx, 16)
		draw_circle(bolt, 6.8, INK)
		draw_circle(bolt, 4.8, Color("c87636"))
		draw_circle(bolt - Vector2(1, 2), 2.1, LIGHT)


func _cyclops() -> void:
	var hand := socket(_rig, &"hand")
	var eye := socket(_rig, &"eye")
	var aim: Vector2 = _state.aim
	if _state.rage:
		_glow(eye, Vector2(52, 33), BLOOD)
		_star(eye, 14.0 + 2 * sin(_clock * 20), GOLD)
		_sparks(_feet, 70, 190, 14, BLOOD)
	match _action:
		&"twirl":
			var theta := TAU * (_t * 2.0 + _t * _t) * _facing + (PI if _facing < 0 else 0.0)
			var radius := Vector2(141, 31) * smoothstep(0, 0.24, _t)
			var orbit := Vector2.from_angle(theta) * radius
			var hook := hand + orbit
			var line := PackedVector2Array()
			var colors := PackedColorArray()
			for j in 24:
				var u := j / 23.0
				line.append(hand + Vector2.from_angle(theta - (1 - u) * 2.7 * _facing) * radius)
				colors.append(Color(GOLD, 0.8 * u))
			draw_polyline_colors(line, colors, 3, true)
			_chain(hand, hook - orbit.normalized() * minf(31.0, orbit.length()))
			_hook(hook, orbit.angle())
		&"hook", &"pull":
			var axis := hand.direction_to(aim)
			_chain(hand, aim - axis * minf(31, hand.distance_to(aim)), 6)
			_hook(aim, axis.angle())
		&"cleave_windup", &"cleave":
			_blade_edge(GOLD)
		&"rush", &"lift", &"throw", &"shackle":
			_glow(hand, Vector2.ONE * 43, Color(GOLD, 0.6))
			_sparks(hand + Vector2.DOWN * 10, 12, 41, 7, LIGHT)
		&"gaze", &"beam":
			var locked := _action == &"beam" or _t >= 0.75
			var heat := 1.0 if locked else _t / 0.75
			var axis := eye.direction_to(aim)
			if _action == &"beam":
				for i in 4:
					draw_line(eye, aim, [Color(BLOOD, 0.24), BLOOD, FIRE, LIGHT][i],
						[65, 44, 33, 17][i], true)
				for i in 20:
					var u := fposmod(i * 0.343 + _t * 2, 1)
					var p := eye.lerp(aim, u) + axis.orthogonal() * (25 + 5 * sin(_clock * 32 + i)) * (-1 if i % 2 else 1)
					draw_line(p, p + axis * 24, Color(GOLD, 1.0 - u), 2.4, true)
			else:
				draw_line(eye, aim, Color(BLOOD, 0.24), 11.0 + heat * 13, true)
				draw_line(eye, aim, LIGHT if locked else Color("ff5631"), 3.1 if locked else 1.65, true)
				for i in 13:
					var p := eye + Vector2.from_angle(i * 2.4 + _clock * 2.8) * (50 - heat * 33)
					draw_circle(p, 2, GOLD)
			_glow(eye, Vector2.ONE * (22 + heat * 52), Color(FIRE, 0.9))
			_star(eye, heat * 23, LIGHT)
			draw_circle(eye + axis * 3, 3 + 6 * heat, LIGHT)


func _blade_edge(color: Color) -> void:
	var sword := _rig.weapon_segment(&"far")
	if sword.size() < 2:
		return
	var base := sword[0].lerp(sword[1], 0.2)
	var tip := sword[1]
	draw_line(base, tip, Color(color, 0.19), 37, true)
	_glow(tip, Vector2.ONE * 45, Color(color, 0.76))
	_star(tip, 8.0 + 2 * sin(_clock * 16), LIGHT)
	for i in 11:
		var u := fposmod(0.383 * i + _clock * 1.5, 1.0)
		var p := base.lerp(tip, u) + Vector2.UP * (11 + 8 * sin(i * 1.85))
		draw_line(p, p + Vector2(5, -9), Color(color, 1.0 - u), 2.4, true)


func _crystal(obj: Dictionary) -> void:
	var foot: Vector2 = obj.pos
	var center := foot - Vector2(0, 48)
	var gem := center + Vector2(0, 3 * sin(_clock * 4 + foot.x))
	_glow(foot, Vector2(53, 14), Color(BLOOD, 0.84))
	_glow(center, Vector2(58, 88), Color(BLOOD, 0.75))
	var core := _paint(_rig, &"torso", Vector2(245, 120))
	_siphon(gem, core, true)
	draw_set_transform(gem)
	var a := Vector2(0, -44)
	var b := Vector2(25, -13)
	var c := Vector2(18, 18)
	var d := Vector2(0, 40)
	var e := Vector2(-22, 12)
	var f := Vector2(-25, -12)
	var cut := PackedVector2Array([a,b,c,d,e,f,a])
	draw_colored_polygon(cut, Color("930a39"))
	draw_polyline(cut, INK, 6, true)
	draw_polyline(cut, GOLD, 2, true)
	var m := Vector2(-6, -8)
	draw_colored_polygon(PackedVector2Array([a,b,m]), Color("e80b32"))
	draw_colored_polygon(PackedVector2Array([f,m,a]), ROSE)
	draw_colored_polygon(PackedVector2Array([f,e,m]), Color("ff2648"))
	draw_colored_polygon(PackedVector2Array([m,c,d]), Color("cd0024"))
	draw_colored_polygon(PackedVector2Array([e,m,d]), Color("ff193a"))
	draw_polyline(PackedVector2Array([a,m,e,f,m,b]), Color("ffe099"), 1.5, true)
	_star(m, 9 + 3 * sin(_clock * 6), LIGHT)
	draw_set_transform_matrix(IDENTITY)
	draw_rect(Rect2(foot - Vector2(23, 111), Vector2(46, 6)), INK)
	draw_rect(Rect2(foot - Vector2(22, 110), Vector2(44 * obj.hp, 4)), BLOOD)


func _siphon(start: Vector2, finish: Vector2, small := false) -> void:
	var spine := PackedVector2Array()
	var normal := start.direction_to(finish).orthogonal()
	for i in 25:
		var u := i / 24.0
		var spin := 0.0 if small else sin(u * TAU * 2 - _clock * 13) * 8
		var p := start.lerp(finish, u) + (Vector2.UP * 27 + normal * spin) * sin(PI * u)
		spine.append(p)
	draw_polyline(spine, Color(BLOOD, 0.43), 7 if small else 15, true)
	draw_polyline(spine, Color("ff2046"), 2 if small else 5, true)
	draw_polyline(spine, ROSE, 1 if small else 2, true)
	for i in (4 if small else 9):
		var t := 24 * fposmod(_clock * 0.85 + i * 0.38, 1.0)
		var index := mini(23, int(t))
		var p := spine[index].lerp(spine[index + 1], t - index)
		var radius := (3.5 if small else 6.5) + sin(3 * i + _clock * 14)
		_glow(p, Vector2.ONE * radius * 3, Color(BLOOD, 0.73))
		draw_circle(p, radius, Color("9e0826"), true, -1, true)
		draw_circle(p + Vector2.UP * radius * 0.36, radius * 0.6, Color("ff2841"))
		draw_circle(p + Vector2(-0.22, -0.5) * radius, radius * 0.32, LIGHT)


func _wisps(at: Vector2, fade: float) -> void:
	_glow(at + Vector2.UP * 93, Vector2(88, 143), Color(COLD, 0.49 * fade))
	for i in 12:
		var u := fposmod(i * 0.618 + _clock * 0.85, 1.0)
		var low := at + Vector2(51 * sin(i * 2.41 + u * 2), -129 * u)
		var length := 127 + 56 * sin(i)
		var a := sin(PI * u) * fade
		var shape := PackedVector2Array()
		shape.resize(16)
		for j in 8:
			var f := j / 7.0
			var bend := sin(f * 5.9 - u * 6 + i) * 17.0
			var point := low + Vector2(bend, -f * length)
			var width := Vector2.RIGHT * (1 + 13 * sin(PI * f))
			shape[j] = point - width
			shape[15 - j] = point + width
		_glow(low, Vector2(34, 64), Color(INK, 0.8 * a))
		draw_colored_polygon(shape, Color(INK, a * 0.76))
		draw_polyline(shape.slice(2, 8), Color(ROSE if i % 3 == 0 else COLD, a), 1.5, true)


func _vampire() -> void:
	var at := _paint(_rig, &"head", Vector2(338, 213))
	if _state.rage:
		_glow(at, Vector2(33, 19), BLOOD)
		_star(at, 8, ROSE)
		_wisps(_feet, 0.43)
	match _action:
		&"drain":
			var hand := socket(_rig, &"hand")
			_glow(_state.aim, Vector2(60, 84), Color(BLOOD, 0.59))
			_siphon(_state.aim, hand)
			_glow(hand, Vector2.ONE * (39 + 6 * sin(_clock * 15)), BLOOD)
			_star(hand, 12, LIGHT)
		&"mirrors":
			for side in [-1, 1]:
				_wisps(_feet + Vector2(side * (45 + 92 * _t), 0), _t)
		&"dance":
			_blade_edge(BLOOD)
			_wisps(_feet, 1 - _t)
		&"statue":
			_star(at, 8, ROSE)
			_sparks(_feet, 70, 180, 16, BLOOD)
			_glow(_paint(_rig, &"torso", Vector2(245, 120)), Vector2.ONE * 57, Color(BLOOD, 0.82))


func _sparks(at: Vector2, width: float, height: float, count: int, tint: Color) -> void:
	if height < 6:
		return
	var lines := PackedVector2Array()
	var colors := PackedColorArray()
	for i in count:
		var u := fposmod(i * 0.57 + _clock * (0.96 + 0.18 * sin(i)), 1.0)
		var p := at + Vector2(width * sin(2.4 * i + 0.72 * u), -u * height)
		lines.append(p)
		lines.append(p + Vector2(3 * sin(i), -7 - 3 * sin(_clock + i)))
		colors.append(Color(tint, sin(PI * u)))
	draw_multiline_colors(lines, colors, 2, true)


func _flame(at: Vector2, height: float, shift: float) -> void:
	if height < 2:
		return
	_glow(at - Vector2(0, height * 0.38), Vector2(height * 0.65, height), Color(FIRE, 0.56))
	for layer in 3:
		var shape := PackedVector2Array()
		shape.resize(11)
		for j in 6:
			var u := j / 5.0
			var curl := sin(_clock * 10 + shift - 3 * u) * u * 0.23
			var p := at + Vector2(curl, -u) * height * (1.0 - layer * 0.22)
			var span := Vector2.RIGHT * (height * 0.28 * (1.0 - layer * 0.24) * (1.0 - u * u))
			shape[j] = p - span
			shape[10 - j] = p + span
		draw_colored_polygon(shape, FLAME[layer])


func _smoke(strength: float) -> void:
	for tip: Vector2 in [Vector2(95,159), Vector2(222,48)]:
		var pipe := _paint(_rig, &"near_pauldron", tip)
		for i in 8:
			var u := fposmod(i * 0.125 + _clock * 0.97, 1.0)
			var p := pipe + Vector2(sin(u * 5 + _clock * 6) * 16 * u, -u * 136)
			_glow(p, Vector2.ONE * (15 + 23 * u), Color("372731", (1.0 - u) * strength))
			_glow(p - Vector2(5,6), Vector2.ONE * (9 + 17 * u), Color("be977e", sin(u * PI) * strength * 0.52))
		if _action != &"death" or _t < 0.63:
			_sparks(pipe, 9, 72 * strength, 6, GOLD)


func _grate(open: float, heat: float) -> void:
	# The aperture follows the painted arch, even through Gornox's final fall.
	var torso := _rig.get_part(&"torso")
	draw_set_transform_matrix(torso.global_transform * Transform2D(0, torso.offset))
	var arch := PackedVector2Array([Vector2(319,237), Vector2(339,223), Vector2(369,216),
		Vector2(403,214), Vector2(435,219), Vector2(460,235), Vector2(460,291), Vector2(319,295)])
	draw_colored_polygon(arch, Color("240d0d").lerp(Color("ff9326"), heat))
	_glow(Vector2(391,259), Vector2(87,60), Color(LIGHT, heat))
	arch.append(arch[0])
	draw_polyline(arch, Color("682a0f"), 5, true)
	# Brass bars retract into the hood above the opening.
	for x in [351, 389, 427, 449]:
		var top := Vector2(x, 216 + pow((x - 392.0) / 58.0, 2) * 16)
		var end := top.lerp(Vector2(x + 3, 294), 1 - open * 0.9)
		draw_line(top, end, INK, 12)
		draw_line(top, end, Color("402625").lerp(Color("964626"), heat), 8)
		draw_line(top - Vector2(3, 0), end - Vector2(3, 0), Color("734330").lerp(GOLD, heat), 2)
	draw_set_transform_matrix(IDENTITY)


func _magnet(at: Vector2) -> void:
	for i in 17:
		var u := fposmod(_clock * 0.92 + i * 0.37, 1.0)
		var angle := i * 2.4 + _clock * 0.81
		var p := at + Vector2.from_angle(angle) * PLANE * (540 * (1 - u))
		var tint := Color(COIL, sin(u * PI))
		draw_line(p, p + p.direction_to(at) * 31, tint, 2, true)
		draw_line(p, p + Vector2.from_angle(angle + _clock * 9) * 6, tint, 5, true)
	_glow(at, Vector2.ONE * 69, Color(COIL, 0.81))
	_star(at, 19, LIGHT)


func _blast(radius: float) -> void:
	var wave := smoothstep(0, 0.8, _t)
	var fade := 1.0 - _t
	_glow(_feet + Vector2.UP * 93, Vector2(radius, 260), Color(FIRE, fade))
	_glow(_feet + Vector2.UP * 75, Vector2(147, 128), Color(LIGHT, fade * fade))
	for i in 25:
		var ray := Vector2.from_angle(TAU * i / 25) * PLANE
		var foot := _feet + ray * (wave * radius * (0.9 + 0.1 * sin(i * 27)))
		_flame(foot, (87 + 42 * sin(3.9 * i)) * fade, float(i))
		draw_line(foot - ray * 17, foot + ray * 18, Color(LIGHT, fade), 3, true)


# Three continuous waves keep a burning strip to three flame meshes,
# even when all three sword cuts are still active.
func _strip(trail: Dictionary) -> void:
	var width: float = trail.a.distance_to(trail.b)
	if width < 4:
		return
	var lifetime := minf(1, 5 * trail.life)
	var n := clampi(ceili(width * 0.46), 8, 120)
	var edge := PackedVector2Array()
	edge.resize(n + 3)
	edge[0] = trail.a
	edge[n + 2] = trail.b
	_glow(trail.a.lerp(trail.b, 0.5) - Vector2(0, 10), Vector2(0.71 * width, 61), Color(FIRE, 0.75 * lifetime))
	for layer in 3:
		for i in n + 1:
			var u := float(i) / n
			var p: Vector2 = trail.a.lerp(trail.b, u)
			var phase := 0.35 * p.x - _clock * 7.2 + layer * 0.5
			var curl := sin(phase + sin(p.x * 0.19 + _clock * 5)) + 0.52 * sin(phase * 2.6)
			var height := 28.0 + curl * 12 + sin(0.089 * p.x + _clock * 8) * 7
			edge[i + 1] = p - Vector2(0, (height + 1) * lifetime * (1.0 - 0.31 * layer))
		draw_colored_polygon(edge, Color(FLAME[layer], lifetime))


func _forge() -> void:
	var at := socket(_rig, &"furnace")
	for trail: Dictionary in _state.trails:
		_strip(trail)
	if _state.hot > 0 or _action == &"heat":
		_blade_edge(FIRE)
	match _action:
		&"magnet":
			_magnet(at)
		&"furnace_windup", &"furnace":
			var windup := _action == &"furnace_windup"
			var pressure := _t if windup else 1 - smoothstep(0.86, 1, _t)
			_grate(pressure, 0.5 + 0.5 * pressure)
			_glow(at, Vector2.ONE * 52, Color(FIRE, pressure))
			if windup:
				draw_line(at, _state.aim, Color(FIRE, 0.6), 3, true)
				_sparks(at, 16, 39, 11, GOLD)
			else:
				var reach: float = maxf(1.0, absf(_state.aim.x - at.x))
				draw_set_transform(at, 0, Vector2(_facing, 1))
				Jet.draw(self, reach, reach, _clock, func(_f: float): return 0.0, 14.0)
				draw_set_transform_matrix(IDENTITY)
		&"heat":
			var weight := smoothstep(0.12, 0.39, _t) * (1 - smoothstep(0.65, 0.89, _t))
			_flame(at, 58 * weight, 0)
			_sparks(at + Vector2.DOWN * 20, 26, weight * 71, 19, GOLD)
		&"overheat":
			_smoke(0.52 + 0.48 * _t)
			_sparks(_feet, 72, 230, 20, FIRE)
			_glow(at, Vector2.ONE * (36 + _t * 68), Color(FIRE, _t))
			for seam: Vector2 in [Vector2(111,224), Vector2(272,172), Vector2(448,161), Vector2(201,324)]:
				_flame(_paint(_rig, &"torso", seam), 49 * _t, seam.x)
		&"blast", &"eruption":
			_blast(440 if _action == &"eruption" else 240)
		&"kneel":
			_grate(1.0 - smoothstep(0.9, 1, _t), 1)
			_smoke(0.68 - 0.47 * _t)
			_glow(at, Vector2.ONE * 42, Color(GOLD, 0.8))
			_star(at, 16 + 5 * sin(_clock * 11), LIGHT)


func _death() -> void:
	var fade := 1.0 - smoothstep(0.76, 1, _t)
	match _state.skin:
		&"kragmol":
			var eye := socket(_rig, &"eye")
			var flash := smoothstep(0.09, 0.32, _t) * (1.0 - smoothstep(0.32, 0.63, _t))
			_glow(eye, Vector2.ONE * 47, Color(BLOOD, flash))
			for i in 7:
				var ray := Vector2.from_angle(i * TAU / 7)
				var mid := eye + ray * 12
				draw_polyline(PackedVector2Array([eye, mid, mid + ray.orthogonal() * 6,
					eye + ray * (30 + 32 * flash)]), Color(LIGHT, flash), 2, true)
			var clip := _paint(_rig, &"torso", Vector2(151, 88))
			var fall := smoothstep(0.25, 0.64, _t)
			var hook := clip.lerp(_feet + Vector2(-72 * _facing, 0), fall)
			if fall > 0:
				_chain(clip, hook, 10)
				_hook(hook, -PI * 0.5 * _t)
		&"velzar":
			var fold := smoothstep(0.5, 0.94, _t)
			_wisps(_feet, fade)
			for i in 39:
				var a := TAU * i / 39 + _t * 9
				var u := fposmod(i * 0.38 + _t, 1.0)
				var at := _feet + Vector2((82 + 25 * sin(u * TAU)) * cos(a), -310 * u) * (1.0 - 0.85 * fold)
				_glow(at, Vector2.ONE * 18, Color(BLOOD, 0.76 * fade))
				draw_circle(at, 3, Color(ROSE, fade))
		&"gornox":
			var at := socket(_rig, &"furnace")
			var fire := 1.0 - smoothstep(0.25, 0.72, _t)
			_grate(0.5 + 0.5 * fire, fire)
			_smoke(fade)
			_flame(at, 68 * fire * (0.66 + 0.34 * sin(_t * 47)), 1.0)
			_sparks(at, 27, fire * 143, 16, GOLD)

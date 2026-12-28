extends Node2D
## All phases are sampled from the encounter clock, including slow motion.
## Parent-space coordinates keep the floor mark stationary when the mage blinks.

const Cast := preload("res://actors/ember_guard/guard_cast.gd")
const Circle := preload("res://game/summoning_circle.gd")
const Witchfire := preload("res://game/summoning_fire.gd")
const SOUL_FLIGHT := 0.68
const BLINK_COOLDOWN := 3.0
const BLINK_DURATION := 0.42
const WARD_DURATION := 1.5
const WARD_COOLDOWN := 5.0
const FIRE := preload("res://actors/demon/art/aura.png")
const PILLAR_RADIUS := Vector2(60, 32)
const LILAC := Color("cd84ff")
const ICE := Color("fff4ff")
const GOLD := Color("fff6a8")
const FLAME := [Color("d6350e"), Color("ff8016"), Color("ffea78")]

# Each summoner owns one staff, its ground seal and its spell sequence.
var circle := Circle.new()
var fire := Witchfire.new()
var cast: StringName
var released := false
var pillar_next := false
var retreat_side := 0
var casts_before_flee := 0
var pillar_base: Vector2
var _blink_delay := 0.0
var _ward_delay := 0.0
var _halo := GradientTexture2D.new()
var _center := Vector2.ZERO
var _tip := Vector2.ZERO
var _clock := 0.0
var _ward := 0.0
var _pillar := -1.0
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _blink := -1.0
var _souls: Array[Dictionary] = []


func _init() -> void:
	circle.add_child(fire)
	circle.hide()
	z_as_relative = false
	z_index = 1
	hide()
	_halo.width = 64
	_halo.height = 64
	_halo.fill = GradientTexture2D.FILL_RADIAL
	_halo.fill_from = Vector2(0.5, 0.5)
	_halo.fill_to = Vector2(1, 0.5)
	_halo.gradient = Gradient.new()
	_halo.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])


func cancel_ritual() -> void:
	circle.hide()
	if cast == &"pillar":
		cancel_pillar()
	cast = &""


func cancel() -> void:
	cancel_ritual()
	pillar_next = false
	released = false
	retreat_side = 0
	casts_before_flee = 0
	_souls.clear()
	_clock = 0.0
	_ward = 0.0
	_ward_delay = 0.0
	_blink_delay = 0.0
	_blink = -1.0
	_pillar = -1.0
	hide()


func ward_active() -> bool:
	return _ward > 0.0


func raise_ward() -> bool:
	if _ward_delay > 0.0:
		return false
	_ward = WARD_DURATION
	_ward_delay = WARD_COOLDOWN
	return true


func blink_ready() -> bool:
	return _blink_delay <= 0.0


func blink(origin: Vector2, destination: Vector2) -> void:
	_from = origin
	_to = destination
	_blink_delay = BLINK_COOLDOWN
	_blink = 0.0


func mark_pillar(spot: Vector2) -> void:
	pillar_base = spot
	_pillar = 0.0


func update_pillar(time: float) -> void:
	_pillar = time / Cast.SUMMON_RELEASE
	if time >= Cast.SUMMON_RELEASE:
		_pillar = 1.0 + inverse_lerp(Cast.SUMMON_RELEASE, Cast.SUMMON_DURATION, time)


func cancel_pillar() -> void:
	_pillar = -1.0


func harvest(point: Vector2) -> void:
	_souls.append({&"origin": to_local(point), &"phase": 0.0})


# Return only the souls arriving at the crystal on this tick.
func advance(delta: float) -> int:
	_clock += delta
	_ward_delay = maxf(0.0, _ward_delay - delta)
	_ward = maxf(0.0, _ward - delta)
	_blink_delay = maxf(0.0, _blink_delay - delta)
	if _blink >= 0:
		_blink += delta / BLINK_DURATION
		if _blink >= 1.0:
			_blink = -1.0
	var received := 0
	for i in range(_souls.size() - 1, -1, -1):
		_souls[i].phase += delta / SOUL_FLIGHT
		if _souls[i].phase >= 1.0:
			_souls.remove_at(i)
			received += 1
	return received


func present(rig: EmberGuard) -> void:
	visible = ward_active() or _pillar >= 0 or _blink >= 0 or not _souls.is_empty()
	if visible:
		_center = rig.position + Vector2.UP * 95
		_tip = to_local(rig.ritual_origin())
		queue_redraw()


func _draw() -> void:
	if _pillar >= 0.0:
		_draw_pillar()
	if _blink >= 0.0:
		_wisps(_from, _blink, false)
		_wisps(_to, _blink, true)
	if _ward > 0.0:
		_barrier()
	if _tip.is_finite():
		for soul: Dictionary in _souls:
			_soul(soul.origin, soul.phase)


func _glow(at: Vector2, size: Vector2, tint: Color, texture: Texture2D = _halo) -> void:
	draw_texture_rect(texture, Rect2(at - size, size * 2.0), false, tint)


func _draw_pillar() -> void:
	var t := maxf(0.0, _pillar - 1.0)
	var fade := 1.0 - smoothstep(0.42, 1.0, t)
	var heat := smoothstep(0.1, 1.0, _pillar)
	var pulse := 0.5 + 0.5 * sin(_clock * 18.0)
	var r := PILLAR_RADIUS.x
	# Only the inner ring expands. The outline matches the damage ellipse
	# from the first warning frame until release.
	_glow(pillar_base, PILLAR_RADIUS * (1.52 + 0.17 * pulse), Color(Color.WHITE, 0.45 * fade), FIRE)
	draw_set_transform(pillar_base, 0, PILLAR_RADIUS / r)
	draw_circle(Vector2.ZERO, r, Color(0.22, 0.025, 0.02, 0.42 * fade))
	draw_arc(Vector2.ZERO, r, 0, TAU, 48, Color(0.33, 0.03, 0, fade), 8, true)
	draw_arc(Vector2.ZERO, r, 0, TAU, 48, Color(1, 0.32 + 0.25 * heat, 0.07, fade), 4, true)
	if _pillar < 1.0:
		var charge := lerpf(7, r, _pillar)
		draw_circle(Vector2.ZERO, charge, Color(1, 0.18, 0.02, 0.10 + heat * 0.19))
		draw_arc(Vector2.ZERO, charge, 0, TAU, 48, GOLD, 3.2, true)
		for i in 8:
			var ray := Vector2.from_angle(i * TAU / 8.0 + _clock * 0.42)
			var wing := ray.orthogonal() * 4
			draw_polyline(PackedVector2Array([ray * 57 - wing, ray * (47 - pulse * 3), ray * 57 + wing]),
				GOLD, 2.5, true)
	else:
		draw_circle(Vector2.ZERO, 53 * fade, Color("ff8c19", fade))
		draw_circle(Vector2.ZERO, 38 * fade, Color(GOLD, fade))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if _pillar < 1.0:
		_glow(pillar_base, Vector2(25, 16) * (1.0 + heat), Color(1, 0.9, 0.45, 0.27 + pulse * 0.32), FIRE)
	else:
		_erupt(t, fade)
	# Flecks begin to rise during the warning, then accelerate in the updraft.
	var sparks := PackedVector2Array()
	var colors := PackedColorArray()
	for i in 19:
		var age := fposmod(0.618 * i + 1.8 * _pillar + 1.25 * t, 1.0)
		var root := Vector2.from_angle(i * 1.97) * PILLAR_RADIUS * 0.85
		var p := pillar_base + root * (1.0 + age * 0.45) - Vector2(0, age * (33 + 198 * smoothstep(0, 0.16, t)))
		sparks.append(p)
		sparks.append(p + Vector2(root.x * 0.06, -3 - 11 * t))
		colors.append(Color(GOLD if i % 3 else Color("ff8121"), sin(PI * age) * fade))
	draw_multiline_colors(sparks, colors, 2.1, true)


func _erupt(t: float, fade: float) -> void:
	var power := (0.54 + 0.46 * smoothstep(0, 0.17, t)) * (1.0 - smoothstep(0.28, 1.0, t))
	if power < 0.01:
		return
	_glow(pillar_base - Vector2(0, 81 * power), Vector2(125, 185) * power, Color.WHITE, FIRE)
	# Each tongue curls around a common updraft. Paint the outer silhouettes
	# together first so the five cores merge into a single column at the foot.
	var flame := PackedVector2Array()
	flame.resize(17)
	for layer in FLAME.size():
		for side in range(-2, 3):
			var foot := pillar_base + Vector2((17 - layer) * side, 15 - 2 * side * side)
			var height := (205 - 37 * absi(side) + 18 * sin(t * 17 + side * 3.5)) * power
			for j in 9:
				var u := j / 8.0
				var rise := u * (1.0 - 0.22 * layer)
				var curl := sin(t * 13 + side * 1.9 - rise * TAU) * (2 + 8 * rise)
				var point := foot + Vector2((curl + rise * side * 4) * power, -height * rise)
				var span := Vector2.RIGHT * ((20 - layer * 5) * power * (1.0 - u * u))
				flame[j] = point - span
				flame[16 - j] = point + span
			draw_colored_polygon(flame, Color(FLAME[layer], fade))
	_glow(pillar_base - Vector2(0, 27), Vector2(58, 62) * power, Color(GOLD, fade))


func _barrier() -> void:
	var strength := smoothstep(0, 0.23, _ward)
	var pulse := 0.5 + 0.5 * sin(7.5 * _clock)
	draw_set_transform(_center + Vector2(0, 10), 0, Vector2(0.82, 1.0))
	# Concentrate light at the rim so the pose and the chest emblem stay readable.
	var r := 100.0 + pulse * 2.0
	draw_circle(Vector2.ZERO, r, Color(0.55, 0.26, 1, 0.085 * strength))
	draw_arc(Vector2.ZERO, r - 4, 0, TAU, 80, Color(0.58, 0.17, 1, 0.22 * strength), 14, true)
	draw_arc(Vector2.ZERO, r, 0, TAU, 80, Color(LILAC, strength), 2.6, true)
	for i in 6:
		var angle := i * TAU / 6 + _clock * 0.52
		var node := Vector2.from_angle(angle) * r
		draw_arc(Vector2.ZERO, r - 7, angle + 0.10, angle + 0.74, 15, Color(ICE, 0.82 * strength), 1.6, true)
		_glow(node, Vector2.ONE * (15 + pulse * 5), Color(LILAC, 0.8 * strength))
		draw_colored_polygon(PackedVector2Array([node + Vector2(0, -8), node + Vector2(4, 0),
			node + Vector2(0, 8), node - Vector2(4, 0)]), Color(ICE, strength))
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _wisps(feet: Vector2, t: float, arriving: bool) -> void:
	var fade := 1.0 - smoothstep(0.36, 1.0, t)
	var size := t if arriving else 1.0 - t
	var color := LILAC if arriving else Color("ed63ff")
	_glow(feet + Vector2(0, -76), Vector2(24 + 50 * size, 112), Color(color, 0.51 * fade))
	_glow(feet, Vector2(76, 22), Color(ICE, fade))
	for i in 7:
		var arc := PackedVector2Array()
		var colors := PackedColorArray()
		for j in 8:
			var u := j / 7.0
			var height := 34 * (i % 3) + 95 * (t + 0.36 * u)
			var wave := sin(i * 2.4 + t * TAU + u * 1.3)
			arc.append(feet + Vector2(wave * (14 + 43 * size), -height))
			colors.append(Color(color.lerp(ICE, u), u * fade))
		draw_polyline_colors(arc, colors, 2.2, true)
		draw_circle(arc[-1], 2.4, Color(ICE, fade), true, -1, true)


func _soul(origin: Vector2, phase: float) -> void:
	var intensity := smoothstep(0.0, 0.09, phase) * (1.0 - smoothstep(0.89, 1.0, phase))
	if intensity <= 0.0:
		return
	var lift := clampf(origin.distance_to(_tip) * 0.21, 34.0, 95.0)
	var trail := PackedVector2Array()
	var colors := PackedColorArray()
	for i in 10:
		var u := i / 9.0
		var t := phase - (1.0 - u) * minf(phase, 0.17)
		var bend := Vector2(11 * sin(t * TAU + origin.x), -lift) * sin(PI * t)
		trail.append(origin.lerp(_tip, t * t * (2.0 - t)) + bend)
		colors.append(Color(LILAC, u * intensity))
	draw_polyline_colors(trail, colors, 3.4, true)
	var mote := trail[-1]
	_glow(mote, Vector2.ONE * 19, Color("a93aff", intensity))
	draw_circle(mote, 4.1, Color(ICE, intensity), true, -1, true)
	for wing: int in [-1, 1]:
		var offset := Vector2.from_angle(_clock * 16) * 10 * wing
		draw_circle(mote + offset, 1.8, Color(LILAC, intensity), true, -1, true)

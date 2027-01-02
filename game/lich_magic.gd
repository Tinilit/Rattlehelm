extends Node2D
## One cast and at most one flying bolt per staff. The aim freezes before
## release, giving the target a chance to sidestep.

const Sweep := preload("res://game/blade_sweep.gd")
const Combat := preload("res://game/combat_contact.gd")
const Props := preload("res://game/arena_props.gd")
const HexFire := preload("res://game/hex_fire.gd")
const HALO := preload("res://actors/demon/art/aura.png")
const CAST_RANGE := 540.0
const LOCK := 0.6
const RELEASE := 0.9
const RECHARGE := 2.5
const BURST_TIME := 0.32
const RADIUS := 9.0
const SPEED := 435.0
const GREEN := Color("8cf153")
const CORE := Color("fffebe")

var elapsed := 0.0
var flying := false
var point: Vector2
var direction: Vector2
var _gem: Vector2
var _goal: Vector2
var _lane: float
var _aim_lane: float
var _flight := 0.0
var _duration := 0.0
var _burst := 0.0


func _init() -> void:
	z_index = 1
	hide()


func clear() -> void:
	elapsed = 0.0
	flying = false
	_burst = 0.0
	hide()


func charge(rig: EmberGuard, target: EmberGuard, delta: float) -> bool:
	if elapsed < LOCK:
		var chest := target.get_part(&"torso")
		_goal = chest.to_global(chest.get_rect().get_center())
		_aim_lane = target.global_position.y
	elapsed += delta
	rig.undead.cast_weight = smoothstep(0.0, LOCK, elapsed)
	_gem = rig.undead.spell_origin()
	show()
	queue_redraw()
	if elapsed + 0.00001 < RELEASE:
		return false
	elapsed = 0.0
	flying = true
	_lane = rig.global_position.y
	point = _gem
	direction = _gem.direction_to(_goal)
	_flight = 0.0
	_duration = maxf(0.1, _gem.distance_to(_goal) / SPEED)
	return true


func interrupt(rig: EmberGuard) -> void:
	rig.undead.cast_weight = 0.0
	if elapsed > 0.0:
		elapsed = 0.0
		hide()


# Sweep both the visible trajectory and its floor lane, so the attack can
# cross a pit or a different lane without hitting actors below the bolt.
func advance(delta: float, heroes: Array, props: Props, fire: HexFire, arena) -> void:
	if _burst > 0.0:
		_burst = maxf(0.0, _burst - delta)
		visible = _burst > 0.0
		queue_redraw()
	if not flying:
		return
	var start := point
	var height := lerpf(_lane, _aim_lane, _flight / _duration) - start.y
	_flight = minf(_duration, _flight + delta)
	point = _gem.lerp(_goal, _flight / _duration)
	var end_height := lerpf(_lane, _aim_lane, _flight / _duration) - point.y
	var first := INF
	var prop := -1
	if props != null:
		var cover := props.contact(height, start, point, RADIUS, end_height)
		first = cover.fraction
		prop = -1 - cover.target
	for hero in heroes:
		if hero.health <= 0 or hero.motion.descent.active:
			continue
		var fraction := Sweep.spell_fraction(hero.rig, start, point, RADIUS, (height + end_height) * 0.5, Combat.LANE_REACH)
		if fraction < first:
			first = fraction
			prop = -1
	if first < INF or _flight >= _duration:
		var fraction := minf(first, 1.0)
		point = start.lerp(point, fraction)
		var feet := point + Vector2.DOWN * lerpf(height, end_height, fraction)
		flying = false
		_burst = BURST_TIME
		if prop >= 0:
			props.break_object(prop, direction)
		fire.ignite(arena, point, feet)
	queue_redraw()


func _glow(at: Vector2, radius: float, strength: float) -> void:
	var half := Vector2.ONE * radius
	draw_texture_rect(HALO, Rect2(at - half, half * 2.0), false, Color(GREEN, strength))


# Two tapered strands curl around the same bright core. Limit the trail
# to the actual distance travelled so it never extends behind the staff.
func _trail(at: Vector2, length: float, side: float, color: Color) -> void:
	var edge := PackedVector2Array()
	var normal := direction.orthogonal()
	for i in 11:
		var t := i * 0.1
		var offset := (3.0 + sin(t * 6.5 - _flight * 23.0) * (2.0 + 5.0 * t)) * side
		var p := at - direction * length * t + normal * offset
		var half := normal * (1.0 - t) * 5.0
		edge.append(p + half)
		if i < 10:
			edge.insert(0, p - half)
	draw_colored_polygon(edge, color)


func _draw() -> void:
	if elapsed > 0.0:
		var power := minf(elapsed / LOCK, 1.0)
		var at := to_local(_gem)
		_glow(at, 16.0 + power * 28.0, 0.8)
		for i in 5:
			var ray := Vector2.from_angle(elapsed * 6 + i * TAU / 5)
			draw_circle(at + ray * (27 - power * 15), 1.8, GREEN, true, -1, true)
		draw_circle(at, 3.0 + power * 4.0, CORE, true, -1, true)
		if elapsed >= LOCK:
			var line := at.direction_to(to_local(_goal))
			draw_line(at, at + line * 56, Color(GREEN, 0.85), 2.0, true)
		return
	var at := to_local(point)
	if flying:
		var length := minf(49.0, _gem.distance_to(point))
		if length > 1.0:
			_trail(at, length, 1.0, Color("99f649df"))
			_trail(at, length * 0.76, -1.0, Color("55eaa4d6"))
			draw_colored_polygon(PackedVector2Array([at + direction.orthogonal() * 5.0,
				at - direction * length * 0.68, at - direction.orthogonal() * 5.0]), CORE)
		_glow(at, 35.0, 0.9)
		draw_circle(at, RADIUS, GREEN, true, -1, true)
		draw_circle(at, RADIUS * 0.68, CORE, true, -1, true)
	elif _burst > 0.0:
		var fade := _burst / BURST_TIME
		var spread := 1.0 - fade * fade
		_glow(at, 60.0 + spread * 90.0, fade)
		draw_circle(at, 21.0 * fade, Color(CORE, fade), true, -1, true)
		for i in 16:
			var ray := Vector2.from_angle(i * 2.4)
			var tip := at + ray * (16.0 + spread * (40 + (i % 5) * 14))
			tip.y += 50.0 * (1.0 - fade) * (1.0 - fade)
			var tail := tip - ray * minf(at.distance_to(tip), (45.0 - 6.0 * (i % 4)) * fade)
			var edge := ray.orthogonal() * (5.0 + i % 4) * fade
			var base := tail.lerp(tip, 0.25)
			draw_colored_polygon(PackedVector2Array([tail, base + edge, tip, base - edge]), Color(GREEN, fade))
			draw_line(tail, base.lerp(tip, 0.65), Color(CORE, fade), 2.4 * fade, true)

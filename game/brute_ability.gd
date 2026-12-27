extends Node2D
## Brute and Sovereign specials share one clock and movement controller.
const DemonSkin := preload("res://actors/demon/demon_skin.gd")
const AURA := preload("res://actors/demon/art/aura.png")
const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const Charge := preload("res://game/brute_charge_pose.gd")
const Spin := preload("res://game/sovereign_whirlwind.gd")
const SPIN := &"whirlwind"
const RUSH := &"charge"
const BACKSTEP := &"breath_leap"
const FIRE := &"fire_breath"
const BRACE := 0.36
const SPRINT := 0.94
const INHALE := 0.54
# Start gathering heat on descent. Freeze the aim at touchdown, leaving
# the last part of the inhale for a dodge before any flame can connect.
const LOCK_TIME := 0.30
const EXHALE := 0.88
const RECOVERY := 0.26
const RANGE := 310.0
const SOVEREIGN_RANGE := 430.0
const CHARGE_SPEED := 2.55
const FLAME := [Color("9c2c14"), Color("ed4c0f"), Color("ff9311"), Color("ffe248"), Color("fff6bb")]

var kind: StringName
var elapsed := 0.0
var direction := 1
var axis := Vector2.RIGHT
var return_pass := false
var _can_return := false
var _reach := RANGE
var _shoulder_reach := 96.0
var dealt_damage := false
var _launch_position := Vector2.ZERO
var _support := &""
var _dust_at := Vector2.ZERO
var _dust_time := -1.0
var _spin_delay := 0.0
var _double_spin := false
var _spin_step := 0.0
var _recovery_facing := 1
var _blade := Vector2.ZERO
var _rush_delay := 0.0
var _fire_delay := 0.0
var _mouth := Vector2.ZERO
var _floor := Vector2.ZERO
var _length := 0.0
var _aim := Vector2.INF


func _init() -> void:
	z_index = 2
	hide()


func reset(rig: EmberGuard) -> void:
	cancel(rig)
	_spin_delay = 2.5
	_rush_delay = 0.0
	_fire_delay = 0.0


func cancel(rig: EmberGuard) -> void:
	if kind == SPIN:
		_spin_delay = Spin.COOLDOWN
		_double_spin = false
	if kind == FIRE:
		DemonSkin.breathe(rig, false)
	kind = &""
	return_pass = false
	_can_return = false
	_length = 0.0
	hide()


# Phase zero is a street Brute. The Sovereign adds breath and moving
# whirlwind passes at phase two, then a second shoulder rush at phase three.
func advance(rig: EmberGuard, motion: Motion, delta: float, offset: Vector2, ready: bool, phase := 0) -> void:
	_spin_delay = maxf(0.0, _spin_delay - delta)
	_rush_delay = maxf(0.0, _rush_delay - delta)
	_fire_delay = maxf(0.0, _fire_delay - delta)
	var dx := absf(offset.x)
	if not kind.is_empty():
		elapsed += delta
		if kind == SPIN:
			_spin_step = delta
			if spin_time() >= Spin.PASS_TIME:
				if _double_spin and not return_pass:
					# Commit to the second lane once, even on a successful
					# first hit. Carry the fractional tick into the pivot.
					var remainder := maxf(0.0, elapsed - Spin.WINDUP - Spin.PASS_TIME)
					_begin(SPIN, offset, true)
					elapsed = remainder
				elif spin_time() >= Spin.PASS_TIME + Spin.REST:
					cancel(rig)
				elif spin_time() - Spin.PASS_TIME < delta and dx > 20:
					_recovery_facing = int(signf(offset.x))
			return
		if kind == BACKSTEP:
			if not motion.is_jumping():
				_begin(FIRE, offset)
				elapsed = INHALE - LOCK_TIME
				_aim = rig.position + offset
			return
		var end := BRACE + SPRINT if kind == RUSH else INHALE + EXHALE
		if elapsed >= end + RECOVERY:
			# A miss can pivot once, after planting both feet. Lock the
			# new lane here so a second sidestep can always beat it.
			if _can_return and not dealt_damage and dx >= 120 and dx <= 615:
				_begin(RUSH, offset, true)
			else:
				cancel(rig)
		return
	if not ready:
		return
	var boss := phase > 0
	_reach = SOVEREIGN_RANGE if boss else RANGE
	_shoulder_reach = 106.0 if boss else 96.0
	var rush_min := 235 if not boss else (150 if phase == 3 else 190)
	var charge := dx >= rush_min and dx <= (550 if boss else 495) and absf(offset.y) <= 21
	var breath := phase != 1 and (boss or dx >= 110) and dx <= _reach + 12 and absf(offset.y) <= 29
	var spin_range := 155 if phase == 1 else 245
	if boss and _spin_delay <= 0 and dx <= spin_range and absf(offset.y) <= 32 \
			and not (breath and _fire_delay <= 0):
		_double_spin = phase >= 2
		_begin(SPIN, offset)
	elif charge and _rush_delay <= 0 and not (phase == 2 and breath and _fire_delay <= 0):
		_begin(RUSH, offset)
		_can_return = phase == 3
		_rush_delay = 3.6 if boss else 4.6
	elif breath and _fire_delay <= 0:
		if boss:
			# Open space at point blank without stepping beyond the jet's
			# reach against a distant target. Walls clip the actual landing.
			var retreat := clampf(415.0 - dx, 42.0, 200.0)
			var facing := int(signf(offset.x)) if dx > 0.0 else motion.facing()
			if not motion.request_backstep(facing, retreat):
				return
			_begin(BACKSTEP, Vector2(facing, 0))
			# Count the bound and exhale in this cooldown. Leave a window
			# to close the gap and trade axe blows before the next retreat.
			_fire_delay = 6.5
		else:
			_begin(FIRE, offset)
			_fire_delay = 5.3


func _begin(move: StringName, offset: Vector2, returning := false) -> void:
	kind = move
	_aim = Vector2.INF
	elapsed = 0.0
	dealt_damage = false
	_can_return = false
	return_pass = returning
	if offset.x != 0:
		direction = int(signf(offset.x))
	_recovery_facing = direction
	axis = Vector2(direction, 0)
	if returning or _double_spin:
		var lane := (offset / GuardWalkableArea.GROUND_PROJECTION).normalized()
		var depth := clampf(lane.y, -0.55, 0.55)
		axis = Vector2(direction * sqrt(1 - depth * depth), depth)
	show()


func _inhale_time() -> float:
	if kind == BACKSTEP:
		return (INHALE - LOCK_TIME) * smoothstep(0.22, 0.58, elapsed)
	return elapsed


# Signed time relative to blade release. Keep the boundary on tick 30
# even when accumulated 1/60 steps fall a few ulps short of 0.5.
func spin_time() -> float:
	return elapsed - (Spin.PIVOT if return_pass else Spin.WINDUP) + Motion.EPSILON


func spinning() -> bool:
	return kind == SPIN and spin_time() >= 0 and spin_time() < Spin.PASS_TIME


func spin_recovering() -> bool:
	return kind == SPIN and spin_time() >= Spin.PASS_TIME


func spin_charge() -> bool:
	return _double_spin and spinning()


func facing() -> int:
	if spin_recovering():
		return _recovery_facing
	return -direction if spinning() and cos(Spin.yaw(spin_time())) < 0 else direction


func rushing() -> bool:
	return kind == RUSH and elapsed >= BRACE and elapsed < BRACE + SPRINT


# Modify the live two-handed pose before IK. Running feet still follow the
# actual distance travelled by the rig, even if it runs into a prop.
func pose(base: Dictionary, rig: EmberGuard) -> Dictionary:
	if kind == SPIN:
		Spin.pose(base, spin_time(), return_pass, spin_charge())
	elif kind == RUSH:
		if elapsed < BRACE:
			_launch_position = rig.position
			_support = &""
			_dust_time = -1.0
		var offset := (rig.position - _launch_position) * Vector2(direction, 1) / rig.transform.x.length()
		var brake := clampf((elapsed - BRACE - SPRINT) / RECOVERY, 0.0, 1.0)
		if brake > 0.0:
			base = rig.motion_base_pose()
		Charge.apply(base, offset, elapsed / BRACE, brake)
		# Puff at the actual boot strike. The dust remains on the street as
		# the charging actor moves through it.
		if rushing() and _support != base.support:
			_support = base.support
			if _support in [&"near", &"far"]:
				_dust_at = to_local(rig.to_global(base[_support + "_sole"]))
				_dust_time = elapsed
	else:
		var time := _inhale_time()
		var inhale := smoothstep(0, INHALE * 0.73, time)
		var blow := smoothstep(INHALE - 0.15, INHALE + 0.06, time)
		var weight := inhale * (1.0 - smoothstep(INHALE + EXHALE, INHALE + EXHALE + RECOVERY, time))
		var pulse := sin(22 * elapsed) * blow
		base.pelvis += Vector2(lerpf(-5, 6, blow), 2 + 4 * blow) * weight
		base.torso_deg = lerpf(base.torso_deg, lerpf(-11, 24, blow) + pulse, weight)
		base.head_deg = lerpf(base.head_deg, lerpf(-25, 16, blow) + pulse * 2, weight)
		base.two_hand_hilt = base.two_hand_hilt.lerp(Vector2(27 + 9 * blow, 6), weight)
		base.two_hand_deg = lerpf(base.two_hand_deg, 16, weight)
	return base


# Resolve the rush after the walkable area has clipped the actual stride.
# One damage opportunity per pass. Going through a dash cannot hit twice.
func contact(rig: EmberGuard, start: Vector2, target: Vector2, height: float) -> bool:
	_floor = rig.position
	queue_redraw()
	if kind == SPIN:
		var axe := rig.get_part(&"near_item")
		_blade = to_local(axe.to_global(axe.offset + Vector2(1250, 270)))
		return spinning() and not dealt_damage and height < 96 and Spin.contact(
			start, _floor, target, spin_time(), _spin_step, direction)
	if kind == RUSH:
		if not rushing():
			return false
		var offset := target - _floor
		var distance := offset.x * direction
		var touched := distance >= -5 and distance <= _shoulder_reach and absf(offset.y) <= 24 and height < 73
		var blocked := absf(_floor.x - start.x) < 0.01
		if blocked:
			_can_return = false
		if touched or blocked:
			elapsed = BRACE + SPRINT
		return touched
	var time := _inhale_time() - INHALE
	var open := time > -0.12 and time < EXHALE + 0.04
	DemonSkin.breathe(rig, open)
	_mouth = to_local(DemonSkin.mouth(rig))
	_length = _reach * smoothstep(0.0, 0.20, time) * (1.0 - smoothstep(EXHALE - 0.16, EXHALE, time))
	if dealt_damage or _length <= 0:
		return false
	var forward := (target.x - _mouth.x) * direction
	var spread := clampf(forward / _reach, 0.0, 1.0)
	if forward < -14 or forward > _length or absf(target.y - lane_y(target.x)) > 20 + 25 * spread * _reach / RANGE:
		return false
	var y := _mouth.y + _drop(spread)
	if target.y - height < y - 10 - 30 * spread or target.y - height - 155 > y + 12 + 30 * spread:
		return false
	return true


# Ground projection shared by the telegraph, flame, damage and evasion.
func lane_y(x: float) -> float:
	if kind in [RUSH, SPIN]:
		return _floor.y + (x - _floor.x) * axis.y * GuardWalkableArea.GROUND_PROJECTION.y / axis.x
	if kind != FIRE or not _aim.is_finite():
		return _floor.y
	var distance := maxf(112.0, (_aim.x - _mouth.x) * direction)
	var depth := clampf(_aim.y - _floor.y, -105.0, 105.0)
	return _floor.y + depth * clampf((x - _mouth.x) * direction / distance, 0.0, 1.0)


func _drop(fraction: float) -> float:
	var depth := lane_y(_mouth.x + direction * fraction * _reach) - _floor.y
	return (1.0 - pow(1.0 - fraction, 2)) * (_floor.y - 78 - _mouth.y) + depth


func _draw() -> void:
	if kind == SPIN:
		Spin.draw(self, _floor, spin_time(), direction, axis, return_pass, _double_spin, _blade)
		return
	if kind == RUSH:
		var lane := axis * GuardWalkableArea.GROUND_PROJECTION
		draw_set_transform(_floor, lane.angle(), Vector2(1, direction))
		if elapsed < BRACE:
			for i in 3:
				var x := 56 + i * 46.0 + elapsed * 44
				draw_polyline(PackedVector2Array([Vector2(x, -9), Vector2(x + 28, 0), Vector2(x, 9)]),
					Color(1.0, 0.57, 0.14, 0.8 - 0.18 * i), 3.0, true)
		elif rushing() and elapsed - _dust_time < 0.16:
			var t := (elapsed - _dust_time) / 0.16
			draw_set_transform(_dust_at, lane.angle(), Vector2(1, direction))
			for i in 7:
				var p := Vector2(-6 - t * (12 + 9 * i), -3 - sin(t * PI) * (4 + 5 * (i % 4)))
				draw_circle(p, 2.0 + t * (6 + i), Color(0.91, 0.65, 0.40, (1.0 - t) * 0.5))
		return
	draw_set_transform(_mouth, 0, Vector2(direction, 1))
	if kind == BACKSTEP or elapsed <= INHALE:
		var heat := smoothstep(0.16, INHALE, _inhale_time())
		if kind == FIRE and _aim.is_finite():
			var lane := PackedVector2Array()
			for i in 17:
				var x := _reach * i / 16.0
				lane.append(Vector2(x, lane_y(_mouth.x + direction * x) - _mouth.y))
			draw_polyline(lane, Color(0.91, 0.17, 0.02, 0.28 * heat), 13, true)
			draw_polyline(lane, Color(1, 0.67, 0.11, 0.85 * heat), 2, true)
		draw_texture_rect(AURA, Rect2(-38, -38, 76, 76), false, Color(1, 0.33, 0.06, heat))
		for i in 12:
			var p := Vector2.from_angle(i * 2.4) * (9 + 38 * (1 - heat))
			draw_circle(p, 2.0, Color(1, 0.8, 0.26, heat))
	elif _length > 0:
		_draw_fire()


func _draw_fire() -> void:
	var t := elapsed - INHALE
	for i in 5:
		var u := (i + 0.5) / 5.0
		var p := Vector2(_length * u, _drop(_length * u / _reach))
		var size := Vector2(90, 55 + 72 * u)
		draw_texture_rect(AURA, Rect2(p - size, size * 2), false, Color(1, 0.27, 0.04, 0.7))
	# Each band is monotone along the jet. The curling tips travel outward.
	for layer in FLAME.size():
		var edge := PackedVector2Array()
		var length := _length * (1.0 - 0.065 * layer)
		for side: int in [-1, 1]:
			for i in 33:
				var u := (i if side < 0 else 32 - i) / 32.0
				var x := length * u
				var a := x * 0.072 - t * 25 + side * 2.3 + layer * 0.4
				var r := (7 + 42 * x / RANGE) * (1.0 - 0.16 * layer)
				r *= (1.0 + 0.14 * sin(a) + 0.11 * sin(a * 2.1)) * (1.0 - smoothstep(0.74, 1.0, u))
				var curl := sin(x * 0.05 - t * 17) * 8 * u - (26 + 14 * sin(t * 17 + layer)) * pow(u, 5)
				edge.append(Vector2(x, _drop(x / _reach) + curl + side * (r + 0.5)))
		draw_colored_polygon(edge, FLAME[layer])
		# Ragged tongues peel away from the core and curl up as they cool.
		if layer < 4:
			for i in 3:
				var u := fposmod(1.65 * t + i * 0.32 + layer * 0.04, 1.0)
				var x := length * u
				var side := 1 if i == 1 else -1
				var scale := (0.2 + u) * sin(u * PI) * _length / _reach
				var origin := Vector2(x, _drop(x / _reach) + side * scale * (27 - layer * 4))
				var tip := origin + Vector2(68 + 16 * sin(t * 19 + i), 24 * side - 12) * scale
				var wave := Vector2(0, side * 9 * scale)
				if scale > 0.02:
					draw_colored_polygon(PackedVector2Array([
						origin - wave, origin + wave, origin.lerp(tip, 0.42) + wave * 0.8,
						tip, origin.lerp(tip, 0.58) - wave, origin.lerp(tip, 0.32) - wave * 1.8,
					]), FLAME[layer + 1])
	for i in 23:
		var u := fposmod(i * 0.482 + t * 1.67, 1)
		var x := u * _length
		var y := _drop(x / _reach) - u * (28 + 13 * (i % 5)) + 7 * sin(8 * u + i)
		draw_line(Vector2(x, y), Vector2(x + 4, y - 3), FLAME[2 + i % 3], 2.5, true)

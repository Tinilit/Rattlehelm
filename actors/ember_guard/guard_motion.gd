extends RefCounted
## Shared live and review playback for Ember Guard's posed Skeleton2D.

signal attack_started(attack: StringName, side: StringName, serial: int)
signal strike_started(attack: StringName, side: StringName, serial: int)
signal strike_sampled(side: StringName, serial: int, previous: PackedVector2Array, current: PackedVector2Array)

const LOCOMOTION := preload("res://actors/ember_guard/guard_locomotion.gd")
const ATTACKS := preload("res://actors/ember_guard/guard_attack_poses.gd")
const COMBO := [&"horizontal", &"reverse", &"overhead"]
const SIDES := [&"near", &"far"]
const STEP := 1.0 / 120.0
const EPSILON := 0.0000001
const MOVEMENT_BLEND := 0.10
const ATTACK_BLEND := 0.048
const FOOT_SETTLE := 0.100
const GAIT_ENTRY := 0.24
const SWING_BLEND := 0.063
const ACCELERATION := 1550.0

var _rig: EmberGuard
var _state := &"idle"
var _facing := 1
var _speed := 0.0
var _phase := 0.0
var _pose: Dictionary
var _blend_from: Dictionary = {}
var _blend_time := 0.0
var _blend_duration := 0.0
var _foot_locks: Dictionary[StringName, float] = {}
var _foot_releases: Dictionary[StringName, Vector2] = {}
var _settle_from: Dictionary = {}
var _settle_time := 0.0
var _in_place := false

var _attack := &""
var _attack_side := &""
var _attack_item := &""
var _weapon_profile := &""
var _profile: Dictionary = {}
var _attack_time := 0.0
var _serial := 0
var _strike_emitted := false
var _queued_attack := &""
var _queued_side := &""
var _next_hand := &"near"
var _hitstop := 0.0
var _tick_remaining := STEP


func _init(rig: EmberGuard) -> void:
	_rig = rig
	_facing = -1 if _rig.transform.x.x < 0.0 else 1
	_pose = _rig.motion_base_pose()


func advance(delta: float, move_axis: float, running: bool, bounds: Vector2 = Vector2(-INF, INF)) -> void:
	_advance(delta, move_axis, running, bounds, false)


func advance_in_place(delta: float, running: bool = true) -> void:
	_advance(delta, float(_facing), running, Vector2(-INF, INF), true)


func request_attack(attack: StringName = &"", side: StringName = &"") -> bool:
	if _state == &"attack" and (not _queued_attack.is_empty() or _attack_time > _profile.combo.y + EPSILON):
		return false
	if attack.is_empty():
		var previous := COMBO.find(_attack)
		attack = COMBO[(previous + 1) % COMBO.size()]
	if side.is_empty():
		side = _automatic_hand(attack)
	if _attack_profile(attack, side).is_empty():
		return false
	if _state == &"attack":
		_queued_attack = attack
		_queued_side = side
		return true
	return _start_attack(attack, side)


func hitstop(seconds: float) -> void:
	if is_finite(seconds) and seconds > 0.0:
		_hitstop = maxf(_hitstop, seconds)


func snapshot() -> Dictionary:
	var attacking := _state == &"attack"
	return {
		&"state": _state, &"phase": _attack_time / float(_profile.duration) if attacking else _phase,
		&"attack": _attack, &"attack_side": _attack_side, &"attack_id": _serial,
		&"time": _attack_time, &"active": attacking and _inside(_profile.active),
		&"trail": attacking and _inside(_profile.trail), &"profile": _profile.duplicate(true),
		&"queued_attack": _queued_attack, &"queued_side": _queued_side,
		&"facing": _facing, &"hitstop": _hitstop,
	}


func _advance(delta: float, move_axis: float, running: bool, bounds: Vector2, in_place: bool) -> void:
	if not is_finite(delta) or delta <= 0.0 or not is_finite(move_axis):
		return
	if _in_place != in_place:
		_in_place = in_place
		_clear_foot_locks()
	var axis := clampf(move_axis, -1.0, 1.0)
	var remaining := delta
	while remaining > EPSILON:
		if _hitstop > EPSILON:
			var frozen := minf(remaining, _hitstop)
			_hitstop -= frozen
			remaining -= frozen
			continue
		_resolve_attack(axis)
		var step := minf(remaining, _tick_remaining)
		if _state == &"attack":
			step = _attack_step(step)
			_step_attack(step)
		else:
			_step_movement(step, axis, running, bounds)
		remaining -= step
		_tick_remaining -= step
		if _tick_remaining <= EPSILON:
			_tick_remaining = STEP
	if _hitstop <= EPSILON:
		_resolve_attack(axis)


func _automatic_hand(attack: StringName) -> StringName:
	if not _attack_profile(attack, _next_hand).is_empty():
		return _next_hand
	return &"far" if _next_hand == &"near" else &"near"


func _attack_profile(attack: StringName, side: StringName) -> Dictionary:
	if side not in SIDES or _rig.held_item(side).is_empty():
		return {}
	var weapon := _rig.held_profile(side)
	if weapon == &"none":
		return {}
	var timing := ATTACKS.profile(attack, side, weapon)
	return timing if attack != &"thrust" or timing.get(&"supports_thrust", true) else {}


func _start_attack(attack: StringName, side: StringName) -> bool:
	var timing := _attack_profile(attack, side)
	if timing.is_empty():
		return false
	_change_state(&"attack", ATTACK_BLEND)
	_clear_foot_locks()
	_attack = attack
	_attack_side = side
	_attack_item = _rig.held_item(side)
	_weapon_profile = _rig.held_profile(side)
	_profile = timing
	_attack_time = 0.0
	_serial += 1
	_strike_emitted = false
	_next_hand = &"far" if side == &"near" else &"near"
	_speed = 0.0
	_apply_pose(ATTACKS.sample(_attack, _attack_side, 0.0, _rig.motion_base_pose(), _weapon_profile), 0.0)
	attack_started.emit(_attack, _attack_side, _serial)
	return true


func _resolve_attack(axis: float) -> void:
	if _state != &"attack":
		return
	if _rig.held_item(_attack_side) != _attack_item or _rig.held_profile(_attack_side) != _weapon_profile:
		_finish_attack()
		return
	var chain_at := maxf(_profile.chain_at, _profile.combo.x)
	if not _queued_attack.is_empty() and _attack_time >= chain_at - EPSILON:
		var attack := _queued_attack
		var side := _queued_side
		_queued_attack = &""
		_queued_side = &""
		if _start_attack(attack, side):
			return
	var may_move := not is_zero_approx(axis) and _attack_time >= maxf(_profile.release, _profile.active.y) - EPSILON
	if _attack_time >= float(_profile.duration) - EPSILON or (_queued_attack.is_empty() and may_move):
		_finish_attack()


func _finish_attack() -> void:
	_change_state(&"idle", MOVEMENT_BLEND)
	_phase = 0.0
	_attack = &""
	_attack_side = &""
	_attack_item = &""
	_weapon_profile = &""
	_profile = {}
	_attack_time = 0.0
	_queued_attack = &""
	_queued_side = &""


func _attack_step(step: float) -> float:
	var active: Vector2 = _profile.active
	var nearest := float(_profile.duration)
	for boundary: float in [active.x, active.y, float(_profile.release), maxf(_profile.combo.x, _profile.chain_at)]:
		if boundary > _attack_time + EPSILON:
			nearest = minf(nearest, boundary)
	return minf(step, nearest - _attack_time)


func _step_attack(step: float) -> void:
	var active: Vector2 = _profile.active
	var in_strike := _strike_emitted and _attack_time < active.y - EPSILON
	var previous := _rig.weapon_segment(_attack_side) if in_strike else PackedVector2Array()
	_attack_time += step
	var target: Dictionary = ATTACKS.sample(_attack, _attack_side, _attack_time, _rig.motion_base_pose(), _weapon_profile)
	_apply_pose(target, step)
	if not _strike_emitted and _attack_time >= active.x - EPSILON:
		_strike_emitted = true
		strike_started.emit(_attack, _attack_side, _serial)
		var contact := _rig.weapon_segment(_attack_side)
		if contact.size() == 2:
			strike_sampled.emit(_attack_side, _serial, contact, contact)
	elif in_strike and previous.size() == 2:
		var current := _rig.weapon_segment(_attack_side)
		if current.size() == 2:
			strike_sampled.emit(_attack_side, _serial, previous, current)


func _inside(window: Vector2) -> bool:
	return _attack_time >= window.x - EPSILON and _attack_time <= window.y + EPSILON


func _step_movement(step: float, axis: float, running: bool, bounds: Vector2) -> void:
	var base := _rig.motion_base_pose()
	if is_zero_approx(axis):
		_stop_movement(base, step)
		return
	var facing := 1 if axis > 0.0 else -1
	if facing != _facing:
		_facing = facing
		_rig.set_facing(facing)
		_phase = GAIT_ENTRY
		_clear_foot_locks()
	var speed := LOCOMOTION.speed(running)
	_speed = move_toward(_speed, speed * absf(axis), ACCELERATION * step)
	var old_x := _rig.position.x
	var scale_x := maxf(absf(_rig.transform.x.x), EPSILON)
	var travel := _speed * step
	if not _in_place:
		_rig.position.x = clampf(old_x + travel * float(_facing) * scale_x, bounds.x, bounds.y)
		travel = absf(_rig.position.x - old_x) / scale_x
	if travel <= EPSILON:
		_stop_movement(base, step)
		return
	var next := &"run" if running else &"walk"
	if _state != next:
		if _state == &"idle":
			_phase = GAIT_ENTRY
		_change_state(next, MOVEMENT_BLEND)
	_phase = fposmod(_phase + travel / (speed * LOCOMOTION.duration(running)), 1.0)
	var gait := LOCOMOTION.sample(_phase, running,
		not _rig.held_item(&"near").is_empty(), not _rig.held_item(&"far").is_empty(),
		_rig.held_profile(&"near"), _rig.held_profile(&"far"))
	var pose := _mixed_pose(base.merged(gait, true), step)
	if not _in_place:
		_lock_gait_contacts(pose, step, scale_x)
	_set_pose(pose)


func _stop_movement(base: Dictionary, step: float) -> void:
	if _state != &"idle":
		_change_state(&"idle", MOVEMENT_BLEND)
		_clear_foot_locks()
	_speed = 0.0
	_phase = 0.0
	_apply_pose(base, step)


func _change_state(state: StringName, duration: float) -> void:
	if _state in [&"walk", &"run"] and state in [&"idle", &"attack"]:
		_settle_from = _pose
		_settle_time = 0.0
	elif state in [&"walk", &"run"]:
		_settle_from = {}
	_state = state
	_blend_from = _pose
	_blend_time = 0.0
	_blend_duration = duration


func _apply_pose(target: Dictionary, step: float) -> void:
	var pose := _mixed_pose(target, step)
	if not _settle_from.is_empty():
		_settle_time += step
		if _settle_time < FOOT_SETTLE:
			pose = pose.duplicate()
			_settle_feet(pose, target)
		else:
			_settle_from = {}
	_set_pose(pose)


func _set_pose(pose: Dictionary) -> void:
	_pose = pose
	_rig.apply_motion_pose(pose)


func _mixed_pose(target: Dictionary, step: float) -> Dictionary:
	if _blend_time >= _blend_duration:
		return target
	_blend_time = minf(_blend_time + step, _blend_duration)
	var fraction := _blend_time / _blend_duration
	var weight := smoothstep(0.0, 1.0, fraction)
	if weight >= 1.0:
		_blend_from = {}
		return target
	var result := _blend_from.merged(target, true)
	for key: StringName in result:
		var from: Variant = _blend_from.get(key, 0.0 if str(key).ends_with("_deg") else target.get(key))
		var to: Variant = target.get(key, 0.0 if str(key).ends_with("_deg") else from)
		if from is Vector2 and to is Vector2:
			result[key] = from.lerp(to, weight)
		elif (from is float or from is int) and (to is float or to is int) and str(key).ends_with("_deg"):
			result[key] = rad_to_deg(lerp_angle(deg_to_rad(float(from)), deg_to_rad(float(to)), weight))
		elif weight < 0.5:
			result[key] = from
		elif not target.has(key):
			result.erase(key)
	return result


func _settle_feet(pose: Dictionary, target: Dictionary) -> void:
	var first := &"far" if _settle_from.get(&"support") == &"near" else &"near"
	var fraction := _settle_time / FOOT_SETTLE
	for side: StringName in SIDES:
		var sole_key := _side_key(side, "sole")
		var planted_key := _side_key(side, "planted")
		var foot_angle_key := _side_key(side, "foot_deg")
		var source: Vector2 = _settle_from[sole_key]
		var destination: Vector2 = target[sole_key]
		var from_planted: bool = _settle_from.get(planted_key, true)
		var to_planted: bool = target.get(planted_key, true)
		if source.distance_to(destination) < 0.4 and from_planted == to_planted:
			continue
		var t := smoothstep(0.0, 0.5, fraction) if side == first else smoothstep(0.5, 1.0, fraction)
		var sole := source.lerp(destination, t)
		if from_planted and to_planted:
			var lift := minf(4.6, absf(destination.x - source.x) * 0.3)
			sole.y -= 4.0 * t * (1.0 - t) * lift
		pose[sole_key] = sole
		pose[planted_key] = (t <= EPSILON and from_planted) or (t >= 1.0 - EPSILON and to_planted)
		pose[foot_angle_key] = lerpf(_settle_from.get(foot_angle_key, 0.0), target.get(foot_angle_key, 0.0), t)
	pose[&"fit_standing_knees"] = false


func _lock_gait_contacts(pose: Dictionary, step: float, scale_x: float) -> void:
	var horizontal_scale := scale_x * float(_facing)
	var root_x := _rig.position.x
	for side: StringName in SIDES:
		var sole_key := _side_key(side, "sole")
		var sole: Vector2 = pose[sole_key]
		var nominal_x := root_x + sole.x * horizontal_scale
		var planted: bool = pose.get(_side_key(side, "planted"), true)
		if planted:
			_foot_releases.erase(side)
			if not _foot_locks.has(side):
				_foot_locks[side] = nominal_x
			sole.x = (_foot_locks[side] - root_x) / horizontal_scale
			sole.y = pose.get(_side_key(side, "floor_y"), 0.0 if side == &"near" else -2.2)
			pose[_side_key(side, "foot_deg")] = 0.0
		elif _foot_locks.has(side):
			_foot_releases[side] = Vector2((_foot_locks[side] - nominal_x) / horizontal_scale, SWING_BLEND)
			_foot_locks.erase(side)
		if _foot_releases.has(side):
			var release: Vector2 = _foot_releases[side]
			sole.x += release.x * smoothstep(0.0, SWING_BLEND, release.y)
			release.y -= step
			if release.y > EPSILON:
				_foot_releases[side] = release
			else:
				_foot_releases.erase(side)
		pose[sole_key] = sole


func _clear_foot_locks() -> void:
	_foot_locks.clear()
	_foot_releases.clear()


func _side_key(side: StringName, field: String) -> StringName:
	return StringName(str(side) + "_" + field)

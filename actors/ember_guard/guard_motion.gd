extends RefCounted
## Shared live and review playback for Ember Guard's posed Skeleton2D.

signal attack_started(attack: StringName, side: StringName, serial: int)
signal strike_started(attack: StringName, side: StringName, serial: int)
signal strike_sampled(side: StringName, serial: int, previous: PackedVector2Array, current: PackedVector2Array)
signal reaction_started(state: StringName, direction: Vector2, fatal: bool)
signal ground_impact(world_position: Vector2, fatal: bool)

const LOCOMOTION := preload("res://actors/ember_guard/guard_locomotion.gd")
const RELAXED_POSES := preload("res://actors/ember_guard/guard_relaxed_poses.gd")
const WALKABLE_AREA := preload("res://actors/ember_guard/guard_walkable_area.gd")
const ATTACKS := preload("res://actors/ember_guard/guard_attack_poses.gd")
const REACTIONS := preload("res://actors/ember_guard/guard_reaction_poses.gd")
const COMBO := [&"horizontal", &"reverse", &"overhead"]
const SIDES := [&"near", &"far"]
## Depth is foreshortened on screen, while gait speed remains in ground-plane units.
const GROUND_PROJECTION := Vector2(1.0, 0.58)
const STEP := 1.0 / 120.0
const EPSILON := 0.0000001
const MOVEMENT_BLEND := 0.10
const STANCE_BLEND := 0.18
const ATTACK_BLEND := 0.048
const READYING_ATTACK_BLEND := 0.09
const FOOT_SETTLE := 0.100
const GAIT_ENTRY := 0.24
const GAIT_STEER_TIME := 0.048
const DEPTH_SUPPORT_RAMP := 0.14
const DEPTH_REACH_MARGIN := 2.5
const SWING_BLEND := 0.063
const ACCELERATION := 1550.0
const REACTION_BLEND := 0.044
const LIFT_POSE_PHASE := 0.16
const TUCK_POSE_PHASE := 0.43
const FATAL_IMPACT_PHASE := 0.70
const COMBAT_STANCE := &"combat"
const RELAXED_STANCE := &"relaxed"
const DEFAULT_GRIP_AXIS := -81.8

var _rig: EmberGuard
var _state := &"idle"
var _facing := 1
var _speed := 0.0
var _phase := 0.0
var _plane_velocity := Vector2.ZERO
var _gait_direction := Vector2.ZERO
var _stance := COMBAT_STANCE
var _relaxed_clock := 0.0
var _stance_transition := false
var _pose: Dictionary
var _blend_from: Dictionary = {}
var _blend_time := 0.0
var _blend_duration := 0.0
var _foot_locks: Dictionary[StringName, Vector2] = {}
var _foot_releases: Dictionary[StringName, Vector3] = {}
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

var _damage: GuardDamageProfile
var _state_time := 0.0
var _reaction_time := 0.0
var _impulse_direction := Vector2.ZERO
var _knockback := Vector2.ZERO
var _visual_height := 0.0
var _takeoff_time := 0.0
var _flight_time := 0.0
var _launch_height := 0.0
var _launch_speed := 0.0
var _flight_pose_start := LIFT_POSE_PHASE
var _impact_sent := false
var _fatal := false


func _init(rig: EmberGuard, initial_stance: StringName = COMBAT_STANCE) -> void:
	_rig = rig
	_facing = -1 if _rig.transform.x.x < 0.0 else 1
	_pose = _rig.motion_base_pose()
	if initial_stance == RELAXED_STANCE:
		_stance = RELAXED_STANCE
		_set_pose(_idle_pose(_pose))


func get_stance() -> StringName:
	return _stance


func set_stance(stance: StringName) -> bool:
	if not _can_switch_stance() or stance not in [COMBAT_STANCE, RELAXED_STANCE]:
		return false
	if stance == _stance:
		return true
	_stance = stance
	_change_state(_state, STANCE_BLEND)
	_stance_transition = true
	if _state == &"idle":
		_settle_from = _pose
		_settle_time = 0.0
	return true


func toggle_stance() -> bool:
	return set_stance(RELAXED_STANCE if _stance == COMBAT_STANCE else COMBAT_STANCE)


func _can_switch_stance() -> bool:
	return _state in [&"idle", &"walk", &"run"] and _damage == null and _hitstop <= EPSILON


func _is_stance_transitioning() -> bool:
	return _stance_transition and _blend_time < _blend_duration - EPSILON


func _attack_entry_blend(startup: float) -> float:
	var readying := _stance == RELAXED_STANCE or _is_stance_transitioning()
	return minf(startup, READYING_ATTACK_BLEND if readying else ATTACK_BLEND)


func advance(delta: float, move_axis: float, running: bool, bounds: Vector2 = Vector2(-INF, INF)) -> void:
	_advance(delta, Vector2(move_axis, 0.0), running, bounds, null, false)


func advance_2d(delta: float, move_axis: Vector2, running: bool, area: WALKABLE_AREA) -> void:
	_advance(delta, move_axis, running, Vector2(-INF, INF), area, false)


func advance_in_place(delta: float, running: bool = true) -> void:
	_advance(delta, Vector2(float(_facing), 0.0), running, Vector2(-INF, INF), null, true)


func request_attack(attack: StringName = &"", side: StringName = &"", move_axis: float = 0.0) -> bool:
	if _damage != null:
		return false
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
	if is_finite(move_axis) and not is_zero_approx(move_axis):
		_face(1 if move_axis > 0.0 else -1)
	return _start_attack(attack, side)


func hitstop(seconds: float) -> void:
	if _state != &"dead" and is_finite(seconds) and seconds > 0.0:
		_hitstop = maxf(_hitstop, seconds)


func receive_hit(profile: GuardDamageProfile, impulse_direction: Vector2, fatal: bool = false) -> bool:
	if _state in [&"dying", &"dead"] or profile == null or not profile.is_valid() or not impulse_direction.is_finite():
		return false
	if not fatal and not _can_take_hit(profile):
		return false
	var down := _state in [&"knockdown", &"grounded"] \
		or (_state == &"airborne_knockback" and _impact_sent and _damage.causes_knockdown) \
		or (_state == &"get_up" and _state_time < _damage.recovery_duration * 0.35)
	var inherited_height := _visual_height
	var inherited_speed := _vertical_speed()
	var inherited_phase := _airborne_phase() if inherited_height > EPSILON else LIFT_POSE_PHASE
	var readying := _stance == RELAXED_STANCE or _is_stance_transitioning()
	_stance = COMBAT_STANCE
	_clear_attack()
	_next_hand = &"near"
	_clear_foot_locks()
	_settle_from = {}
	_damage = profile.duplicate() as GuardDamageProfile
	_fatal = fatal
	_impulse_direction = impulse_direction.normalized()
	_reaction_time = 0.0
	_state_time = 0.0
	_speed = 0.0
	_phase = 0.0
	_impact_sent = down and fatal
	var force := _damage.knockback_velocity
	if fatal:
		force = maxf(force, 156.0) if not down else 0.0
	_knockback = force * _impulse_direction * _body_scale()
	var next := _damage.reaction
	if fatal:
		next = &"dying"
		if down:
			_set_launch(0.0, 0.0, 0.0)
		elif inherited_height > EPSILON:
			_set_launch(inherited_height, inherited_speed, 0.0)
			_flight_pose_start = inherited_phase
		else:
			_set_launch(0.0, maxf(_damage.vertical_impulse, 137.0), _damage.launch_delay)
	elif next in [&"airborne_knockback", &"knockdown"]:
		next = &"airborne_knockback"
		_set_launch(0.0, _damage.vertical_impulse, _damage.launch_delay)
	else:
		_set_launch(0.0, 0.0, 0.0)
	_hitstop = 0.0
	hitstop(_damage.hitstop_duration)
	_enter_reaction(next, REACTION_BLEND)
	_stance_transition = readying
	reaction_started.emit(next, _impulse_direction, fatal)
	return true


func request_get_up() -> bool:
	if _state != &"grounded":
		return false
	_enter_reaction(&"get_up", 0.0)
	return true


func reset(facing: int = 0) -> void:
	_clear_attack()
	_clear_reaction()
	_clear_foot_locks()
	_state = &"idle"
	_state_time = 0.0
	_speed = 0.0
	_plane_velocity = Vector2.ZERO
	_gait_direction = Vector2.ZERO
	_hitstop = 0.0
	_tick_remaining = STEP
	_next_hand = &"near"
	_blend_from = {}
	_blend_time = 0.0
	_blend_duration = 0.0
	_stance_transition = false
	_relaxed_clock = 0.0
	_settle_from = {}
	if facing != 0:
		_face(signi(facing))
	_phase = 0.0
	_set_pose(_idle_pose(_rig.motion_base_pose()))


func snapshot() -> Dictionary:
	var attacking := _state == &"attack"
	var reacting := _damage != null
	var duration := _reaction_duration() if reacting else 0.0
	var phase := _phase
	if attacking:
		phase = _attack_time / float(_profile.duration)
	elif reacting:
		phase = clampf(_state_time / duration, 0.0, 1.0) if duration > EPSILON else 1.0
	return {
		&"state": _state, &"phase": phase,
		&"stance": _stance, &"stance_transitioning": _is_stance_transitioning(),
		&"can_switch_stance": _can_switch_stance(),
		&"attack": _attack, &"attack_side": _attack_side, &"attack_id": _serial,
		&"attack_item": _attack_item,
		&"time": _attack_time, &"active": attacking and _inside(_profile.active),
		&"trail": attacking and _inside(_profile.trail), &"profile": _profile.duplicate(true),
		&"queued_attack": _queued_attack, &"queued_side": _queued_side,
		&"facing": _facing, &"hitstop": _hitstop,
		&"reaction": _damage.reaction if reacting else &"", &"reaction_time": _reaction_time,
		&"state_time": _attack_time if attacking else _state_time,
		&"state_duration": float(_profile.duration) if attacking else duration, &"visual_height": _visual_height,
		&"knockback_velocity": _knockback.x, &"plane_knockback_velocity": _knockback,
		&"impulse_direction": _impulse_direction, &"ground_position": _rig.position, &"plane_velocity": _plane_velocity,
		&"fatal": _fatal, &"can_control": not reacting,
	}


func _advance(delta: float, move_axis: Vector2, running: bool, bounds: Vector2,
		area: WALKABLE_AREA, in_place: bool) -> void:
	if not is_finite(delta) or delta <= 0.0 or not move_axis.is_finite():
		return
	if _in_place != in_place:
		_in_place = in_place
		_clear_foot_locks()
	var axis := move_axis.limit_length()
	var remaining := delta
	while remaining > EPSILON:
		if _state == &"dead":
			_plane_velocity = Vector2.ZERO
			return
		if _hitstop > EPSILON:
			_plane_velocity = Vector2.ZERO
			var frozen := minf(remaining, _hitstop)
			_hitstop -= frozen
			remaining -= frozen
			continue
		_resolve_state(axis)
		if _state == &"dead":
			_plane_velocity = Vector2.ZERO
			return
		var previous_position := _rig.position
		var step := minf(remaining, _tick_remaining)
		if _damage != null:
			step = _reaction_step(step)
			_step_reaction(step, bounds, area)
		elif _state == &"attack":
			step = _attack_step(step)
			_step_attack(step)
		else:
			if _stance == RELAXED_STANCE:
				_relaxed_clock += step
			_step_movement(step, axis, running, bounds, area)
		_plane_velocity = (_rig.position - previous_position) / step if step > EPSILON else Vector2.ZERO
		remaining -= step
		_tick_remaining -= step
		if _tick_remaining <= EPSILON:
			_tick_remaining = STEP
	if _hitstop <= EPSILON:
		_resolve_state(axis)


func _resolve_state(axis: Vector2) -> void:
	if _damage != null:
		_resolve_reaction()
	else:
		_resolve_attack(axis.x, not axis.is_zero_approx())


func _automatic_hand(attack: StringName) -> StringName:
	var preferred := _next_hand if _state == &"attack" else &"near"
	if not _attack_profile(attack, preferred).is_empty():
		return preferred
	return &"far" if preferred == &"near" else &"near"


func _attack_profile(attack: StringName, side: StringName) -> Dictionary:
	if side not in SIDES or _rig.held_item(side).is_empty():
		return {}
	var weapon := _rig.held_profile(side)
	if weapon == &"none":
		return {}
	var timing := ATTACKS.profile(attack, side, weapon, _rig.held_tempo(side))
	return timing if attack != &"thrust" or timing.get(&"supports_thrust", true) else {}


func _start_attack(attack: StringName, side: StringName) -> bool:
	var timing := _attack_profile(attack, side)
	if timing.is_empty():
		return false
	_change_state(&"attack", _attack_entry_blend(timing.startup))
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
	_apply_pose(_attack_pose(), 0.0)
	attack_started.emit(_attack, _attack_side, _serial)
	return true


func _resolve_attack(axis: float, moving: bool = false) -> void:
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
	var may_move := (moving or not is_zero_approx(axis)) \
		and _attack_time >= maxf(_profile.release, _profile.active.y) - EPSILON
	if _attack_time >= float(_profile.duration) - EPSILON or (_queued_attack.is_empty() and may_move):
		_finish_attack()


func _finish_attack() -> void:
	_change_state(&"idle", MOVEMENT_BLEND)
	_phase = 0.0
	_clear_attack()


func _clear_attack() -> void:
	_attack = &""
	_attack_side = &""
	_attack_item = &""
	_weapon_profile = &""
	_profile = {}
	_attack_time = 0.0
	_strike_emitted = false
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
	_apply_pose(_attack_pose(), step)
	if not _strike_emitted and _attack_time >= active.x - EPSILON:
		var serial := _serial
		_strike_emitted = true
		strike_started.emit(_attack, _attack_side, _serial)
		if _state != &"attack" or _serial != serial:
			return
		var contact := _rig.weapon_segment(_attack_side)
		if contact.size() == 2:
			strike_sampled.emit(_attack_side, _serial, contact, contact)
	elif in_strike and previous.size() == 2:
		var current := _rig.weapon_segment(_attack_side)
		if current.size() == 2:
			strike_sampled.emit(_attack_side, _serial, previous, current)


func _attack_pose() -> Dictionary:
	return ATTACKS.sample(_attack, _attack_side, _attack_time, _rig.motion_base_pose(),
		_weapon_profile, _rig.held_tempo(_attack_side))


func _inside(window: Vector2) -> bool:
	return _attack_time >= window.x - EPSILON and _attack_time <= window.y + EPSILON


func _can_take_hit(profile: GuardDamageProfile) -> bool:
	if _state == &"attack":
		return profile.interrupts_attack
	if _damage == null:
		return true
	return _state in [&"hit_reaction", &"stagger", &"ground_knockback"] \
		and profile.interrupt_priority > _damage.interrupt_priority


func _enter_reaction(state: StringName, blend: float) -> void:
	_change_state(state, blend)
	_state_time = 0.0
	_apply_reaction(0.0)


func _reaction_duration() -> float:
	match _state:
		&"airborne_knockback":
			return _takeoff_time + _flight_time + (0.0 if _damage.causes_knockdown else _damage.landing_duration)
		&"knockdown":
			return _damage.landing_duration
		&"grounded":
			return _damage.grounded_duration
		&"get_up":
			return _damage.recovery_duration
		&"dying":
			return _takeoff_time + _flight_time + maxf(_damage.landing_duration, 0.22)
		&"dead":
			return 0.0
	return _damage.hitstun


func _resolve_reaction() -> void:
	if _state_time < _reaction_duration() - EPSILON:
		return
	match _state:
		&"ground_knockback":
			if _damage.causes_knockdown:
				_set_launch(0.0, _damage.vertical_impulse, 0.0)
				# A recoil without launch can still tip into a fall along the floor.
				_flight_time = maxf(_flight_time, 0.22)
				_enter_reaction(&"airborne_knockback", REACTION_BLEND)
			else:
				_finish_reaction()
		&"airborne_knockback":
			if _damage.causes_knockdown:
				_enter_reaction(&"knockdown", 0.0)
			else:
				_finish_reaction()
		&"knockdown":
			_knockback = Vector2.ZERO
			_enter_reaction(&"grounded" if _damage.grounded_duration > EPSILON else &"get_up", 0.0)
		&"grounded":
			request_get_up()
		&"dying":
			_knockback = Vector2.ZERO
			_enter_reaction(&"dead", 0.0)
		&"dead":
			pass
		_:
			_finish_reaction()


func _reaction_step(step: float) -> float:
	var boundary := _reaction_duration()
	if _state in [&"airborne_knockback", &"dying"]:
		for event_time: float in [_takeoff_time, _takeoff_time + _flight_time]:
			if _state_time < event_time - EPSILON:
				boundary = minf(boundary, event_time)
	return minf(step, boundary - _state_time)


func _step_reaction(step: float, bounds: Vector2, area: WALKABLE_AREA) -> void:
	_reaction_time += step
	_state_time += step
	_move_knockback(step, bounds, area)
	var falling := _state in [&"airborne_knockback", &"dying"]
	var landed := falling and _state_time >= _takeoff_time + _flight_time - EPSILON
	_visual_height = 0.0
	if falling and not landed:
		var age := maxf(0.0, _state_time - _takeoff_time)
		_visual_height = maxf(0.0, _launch_height + _launch_speed * age - 0.5 * _damage.gravity * age * age)
	_apply_reaction(step)
	if landed and not _impact_sent:
		_impact_sent = true
		_knockback *= 0.23
		ground_impact.emit(_rig.ground_impact_position(), _fatal)


func _move_knockback(step: float, bounds: Vector2, area: WALKABLE_AREA) -> void:
	if _knockback.is_zero_approx():
		return
	var drag := _damage.drag
	if _impact_sent:
		drag += 12.0
	var deceleration := exp(-drag * step)
	var travel := _knockback * (1.0 - deceleration) / drag if drag > EPSILON else _knockback * step
	_knockback *= deceleration
	if not _in_place:
		var intended := _rig.position + travel
		_move_on_plane(travel, bounds, area)
		if not is_equal_approx(_rig.position.x, intended.x):
			_knockback.x = 0.0
		if not is_equal_approx(_rig.position.y, intended.y):
			_knockback.y = 0.0


func _set_launch(height: float, speed: float, delay: float) -> void:
	_launch_height = height
	_launch_speed = speed
	_takeoff_time = delay
	_flight_time = (speed + sqrt(speed * speed + 2.0 * _damage.gravity * height)) / _damage.gravity
	_flight_pose_start = LIFT_POSE_PHASE
	_visual_height = height


func _vertical_speed() -> float:
	if _damage == null or _visual_height <= EPSILON:
		return 0.0
	return _launch_speed - _damage.gravity * maxf(0.0, _state_time - _takeoff_time)


func _airborne_phase() -> float:
	if _state_time < _takeoff_time:
		return LIFT_POSE_PHASE * _state_time / _takeoff_time
	var flight_progress := clampf((_state_time - _takeoff_time) / maxf(_flight_time, EPSILON), 0.0, 1.0)
	return lerpf(_flight_pose_start, 1.0, flight_progress)


func _apply_reaction(step: float) -> void:
	var duration := _reaction_duration()
	var phase := clampf(_state_time / duration, 0.0, 1.0) if duration > EPSILON else 1.0
	var clip := _state
	if _state == &"airborne_knockback":
		if _damage.causes_knockdown:
			phase = _airborne_phase()
		else:
			var apex := _takeoff_time + _launch_speed / _damage.gravity
			if _state_time < apex:
				phase = TUCK_POSE_PHASE * _state_time / maxf(apex, EPSILON)
			else:
				clip = &"airborne_landing"
				phase = clampf((_state_time - apex) / maxf(duration - apex, EPSILON), 0.0, 1.0)
	elif _state == &"dying":
		var contact_time := _takeoff_time + _flight_time
		if contact_time <= EPSILON:
			phase = lerpf(0.90, 1.0, phase)
		elif _state_time < contact_time:
			phase = FATAL_IMPACT_PHASE * _airborne_phase()
		else:
			phase = lerpf(FATAL_IMPACT_PHASE, 1.0, (_state_time - contact_time) / (duration - contact_time))
	var local_direction := signf(_impulse_direction.x) * float(_facing)
	if is_zero_approx(local_direction):
		local_direction = -1.0
	var base := _rig.motion_base_pose()
	var pose := _mixed_pose(REACTIONS.sample(clip, phase, base, local_direction, _damage.intensity), step)
	pose[&"visual_lift"] = _visual_height
	_set_pose(pose)


func _finish_reaction() -> void:
	_clear_reaction()
	_change_state(&"idle", MOVEMENT_BLEND)


func _clear_reaction() -> void:
	_damage = null
	_state_time = 0.0
	_reaction_time = 0.0
	_visual_height = 0.0
	_knockback = Vector2.ZERO
	_impulse_direction = Vector2.ZERO
	_takeoff_time = 0.0
	_flight_time = 0.0
	_launch_height = 0.0
	_launch_speed = 0.0
	_flight_pose_start = LIFT_POSE_PHASE
	_impact_sent = false
	_fatal = false


func _step_movement(step: float, axis: Vector2, running: bool, bounds: Vector2, area: WALKABLE_AREA) -> void:
	var base := _rig.motion_base_pose()
	if axis.is_zero_approx():
		_stop_movement(base, step)
		return
	var old_facing := _facing
	if not is_zero_approx(axis.x):
		_face(1 if axis.x > 0.0 else -1)
	var speed := LOCOMOTION.speed(running)
	_speed = move_toward(_speed, speed * axis.length(), ACCELERATION * step)
	var scale_factor := _body_scale()
	var displacement := axis.normalized() * (_speed * step * scale_factor)
	if not _in_place:
		var previous := _rig.position
		_move_on_plane(displacement * GROUND_PROJECTION, bounds, area)
		displacement = (_rig.position - previous) / GROUND_PROJECTION
	var travel := displacement.length() / scale_factor
	if travel <= EPSILON:
		_stop_movement(base, step)
		return
	var next := &"run" if running else &"walk"
	if _state != next or old_facing != _facing:
		if _state == &"idle":
			_phase = GAIT_ENTRY
		elif _state != next:
			_match_gait_phase(running)
		_change_state(next, MOVEMENT_BLEND)
	_phase = fposmod(_phase + travel / (speed * LOCOMOTION.duration(running)), 1.0)
	var gait := LOCOMOTION.sample(_phase, running,
		not _rig.held_item(&"near").is_empty(), not _rig.held_item(&"far").is_empty(),
		_rig.held_profile(&"near"), _rig.held_profile(&"far"))
	if _stance == RELAXED_STANCE:
		gait = RELAXED_POSES.locomotion(gait, _phase, running, _rig.held_item(&"near"), _rig.held_item(&"far"))
	_project_gait(gait, displacement.normalized(), running, step)
	var pose := _mixed_pose(base.merged(gait, true), step)
	if not _in_place:
		_lock_gait_contacts(pose, step, scale_factor)
	_set_pose(pose)


func _move_on_plane(displacement: Vector2, bounds: Vector2, area: WALKABLE_AREA) -> void:
	if area == null:
		_rig.position.x = clampf(_rig.position.x + displacement.x, bounds.x, bounds.y)
	else:
		_rig.position = area.move(_rig.position, displacement)


func _body_scale() -> float:
	return maxf(absf(_rig.transform.x.x), EPSILON)


func _match_gait_phase(running: bool) -> void:
	var old_contact := LOCOMOTION.WALK_STANCE if running else LOCOMOTION.RUN_STANCE
	var new_contact := LOCOMOTION.RUN_STANCE if running else LOCOMOTION.WALK_STANCE
	var lead := 0.0 if _phase < 0.5 else 0.5
	var progress := _phase - lead
	if progress < old_contact:
		_phase = lead + minf(progress * new_contact / old_contact, 0.5 - EPSILON)


func _project_gait(gait: Dictionary, direction: Vector2, running: bool, step: float) -> void:
	if _gait_direction.is_zero_approx():
		_gait_direction = direction
	else:
		_gait_direction = _gait_direction.lerp(direction, minf(step / GAIT_STEER_TIME, 1.0))
	if absf(_gait_direction.y) <= EPSILON:
		return
	# Keep the side-facing art and project the stride on the traveled ground direction.
	var contact_time := LOCOMOTION.RUN_STANCE if running else LOCOMOTION.WALK_STANCE
	# Running toward the camera brings the receding ankle closer to the hip.
	# Project the swing lift and pitch together so that the chain never reverses at its shortest reach.
	var swing_scale := 1.0 - 0.38 * maxf(_gait_direction.y, 0.0) if running else 1.0
	var hip_depth := 0.0
	for side: StringName in SIDES:
		var sole_key := _side_key(side, "sole")
		var floor_key := _side_key(side, "floor_y")
		var center := LOCOMOTION.foot_center(side, running)
		var sole: Vector2 = gait[sole_key]
		if swing_scale < 1.0:
			var foot_angle_key := _side_key(side, "foot_deg")
			sole.y = lerpf(gait[floor_key], sole.y, swing_scale)
			gait[foot_angle_key] *= swing_scale
		var stride := sole.x - center
		var depth := stride * _gait_direction.y * GROUND_PROJECTION.y
		sole.x = center + stride * absf(_gait_direction.x)
		sole.y += depth
		gait[sole_key] = sole
		gait[floor_key] += depth
		var foot_phase := fposmod(_phase - (0.0 if side == &"near" else 0.5), 1.0)
		# Bring the pelvis toward the incoming foot before its solver has to extend for contact.
		var departing := 1.0 - smoothstep(contact_time, contact_time + DEPTH_SUPPORT_RAMP, foot_phase)
		var approaching := smoothstep(1.0 - DEPTH_SUPPORT_RAMP, 1.0, foot_phase)
		var weight := departing + approaching
		hip_depth = maxf(hip_depth, (depth - DEPTH_REACH_MARGIN) * weight)
	var adjustment := Vector2(0.0, hip_depth)
	gait.pelvis += adjustment
	gait.near_grip += adjustment
	gait.far_grip += adjustment


func _face(direction: int) -> void:
	if direction == _facing:
		return
	_facing = direction
	_rig.set_facing(direction)
	_phase = GAIT_ENTRY
	_gait_direction = Vector2.ZERO
	_clear_foot_locks()


func _stop_movement(base: Dictionary, step: float) -> void:
	if _state != &"idle":
		_change_state(&"idle", MOVEMENT_BLEND)
		_clear_foot_locks()
	_speed = 0.0
	_phase = 0.0
	_gait_direction = Vector2.ZERO
	_apply_pose(_idle_pose(base), step)


func _idle_pose(base: Dictionary) -> Dictionary:
	if _stance == RELAXED_STANCE:
		return RELAXED_POSES.idle(base, _relaxed_clock, _rig.held_item(&"near"), _rig.held_item(&"far"))
	return base


func _change_state(state: StringName, duration: float) -> void:
	var stance_change := _is_stance_transitioning()
	if state == &"attack":
		stance_change = stance_change or _stance == RELAXED_STANCE
		_stance = COMBAT_STANCE
	elif state in [&"idle", &"walk", &"run"]:
		if stance_change:
			duration = maxf(duration, _blend_duration - _blend_time)
	else:
		stance_change = false
	if _state in [&"walk", &"run"] and state in [&"idle", &"attack"]:
		_settle_from = _pose
		_settle_time = 0.0
	elif state in [&"walk", &"run"]:
		_settle_from = {}
	_state = state
	_stance_transition = stance_change
	_blend_from = _pose
	_blend_time = 0.0
	_blend_duration = duration


func _apply_pose(target: Dictionary, step: float) -> void:
	var pose := _mixed_pose(target, step)
	if not _settle_from.is_empty():
		var settle_duration := maxf(FOOT_SETTLE, _blend_duration) if _stance_transition and _state == &"idle" else FOOT_SETTLE
		_settle_time += step
		if _settle_time < settle_duration:
			pose = pose.duplicate()
			_settle_feet(pose, target, settle_duration)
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
	for key: Variant in result.keys():
		var field := str(key)
		var angle_default := DEFAULT_GRIP_AXIS if field.ends_with("_grip_axis_deg") else 0.0
		var from: Variant = _blend_from.get(key, angle_default if field.ends_with("_deg") else target.get(key))
		var to: Variant = target.get(key, angle_default if field.ends_with("_deg") else from)
		if field.ends_with("_held_style"):
			result[key] = _blend_from.get(key, &"") if weight < 0.5 else target.get(key, &"")
		elif field.ends_with("_planted"):
			result[key] = bool(_blend_from.get(key, true)) and bool(target.get(key, true))
		elif field.ends_with("_floor_y"):
			var base_floor := 0.0 if field.begins_with("near_") else -2.2
			result[key] = lerpf(_blend_from.get(key, base_floor), target.get(key, base_floor), weight)
		elif from is Vector2 and to is Vector2:
			result[key] = from.lerp(to, weight)
		elif (from is float or from is int) and (to is float or to is int) and field.ends_with("_deg"):
			result[key] = rad_to_deg(lerp_angle(deg_to_rad(float(from)), deg_to_rad(float(to)), weight))
		elif weight < 0.5:
			result[key] = from
		elif not target.has(key):
			result.erase(key)
	_blend_grip_axes(result, target, weight)
	return result


func _blend_grip_axes(pose: Dictionary, target: Dictionary, weight: float) -> void:
	for side: StringName in SIDES:
		if _rig.held_item(side).is_empty():
			continue
		var grip := _side_key(side, "grip_axis_deg")
		var initial_axis: float = _blend_from.get(grip, DEFAULT_GRIP_AXIS)
		var target_axis: float = target.get(grip, DEFAULT_GRIP_AXIS)
		if is_equal_approx(initial_axis, target_axis):
			continue
		var weapon := _side_key(side, "weapon_deg")
		var initial_weapon: float = _blend_from.get(weapon, _blend_from.weapon_deg)
		var target_weapon: float = target.get(weapon, target.weapon_deg)
		var hand := rad_to_deg(lerp_angle(deg_to_rad(initial_weapon - initial_axis),
			deg_to_rad(target_weapon - target_axis), weight))
		if _stance_transition and _state in [&"idle", &"walk", &"run"] and side == &"near":
			# Lift the near blade from the outside so it clears the legs.
			var blade := rad_to_deg(lerp_angle(deg_to_rad(initial_weapon), deg_to_rad(target_weapon), weight))
			pose[grip] = blade - hand
		pose[_side_key(side, "hand_deg")] = hand
		pose[weapon] = hand + float(pose[grip])


func _settle_feet(pose: Dictionary, target: Dictionary, duration: float) -> void:
	var first := &"far" if _settle_from.get(&"support") == &"near" else &"near"
	var fraction := _settle_time / duration
	for side: StringName in SIDES:
		var sole_key := _side_key(side, "sole")
		var planted_key := _side_key(side, "planted")
		var foot_angle_key := _side_key(side, "foot_deg")
		var floor_key := _side_key(side, "floor_y")
		var source: Vector2 = _settle_from[sole_key]
		var destination: Vector2 = target[sole_key]
		var from_planted: bool = _settle_from.get(planted_key, true)
		var to_planted: bool = target.get(planted_key, true)
		if source.distance_to(destination) < 0.4 and from_planted == to_planted:
			if from_planted:
				pose[floor_key] = (pose[sole_key] as Vector2).y
			continue
		var t := smoothstep(0.0, 0.5, fraction) if side == first else smoothstep(0.5, 1.0, fraction)
		var sole := source.lerp(destination, t)
		if from_planted and to_planted:
			var lift := minf(4.6, source.distance_to(destination) * 0.3)
			sole.y -= 4.0 * t * (1.0 - t) * lift
		pose[sole_key] = sole
		pose[planted_key] = (t <= EPSILON and from_planted) or (t >= 1.0 - EPSILON and to_planted)
		if pose[planted_key]:
			pose[floor_key] = sole.y
		pose[foot_angle_key] = lerpf(_settle_from.get(foot_angle_key, 0.0), target.get(foot_angle_key, 0.0), t)
	pose[&"fit_standing_knees"] = false


func _lock_gait_contacts(pose: Dictionary, step: float, scale_factor: float) -> void:
	var axes := Vector2(scale_factor * float(_facing), scale_factor)
	var root := _rig.position
	for side: StringName in SIDES:
		var sole_key := _side_key(side, "sole")
		var floor_key := _side_key(side, "floor_y")
		var sole: Vector2 = pose[sole_key]
		var planted: bool = pose.get(_side_key(side, "planted"), true)
		if planted:
			_foot_releases.erase(side)
			sole.y = pose.get(floor_key, 0.0 if side == &"near" else -2.2)
			if not _foot_locks.has(side):
				_foot_locks[side] = root + sole * axes
			sole = (_foot_locks[side] - root) / axes
			pose[floor_key] = sole.y
			pose[_side_key(side, "foot_deg")] = 0.0
		elif _foot_locks.has(side):
			var offset := (_foot_locks[side] - root) / axes - sole
			_foot_releases[side] = Vector3(offset.x, offset.y, SWING_BLEND)
			_foot_locks.erase(side)
		if _foot_releases.has(side):
			var release := _foot_releases[side]
			sole += Vector2(release.x, release.y) * smoothstep(0.0, SWING_BLEND, release.z)
			release.z -= step
			if release.z > EPSILON:
				_foot_releases[side] = release
			else:
				_foot_releases.erase(side)
		pose[sole_key] = sole


func _clear_foot_locks() -> void:
	_foot_locks.clear()
	_foot_releases.clear()


func _side_key(side: StringName, field: String) -> StringName:
	return StringName(str(side) + "_" + field)

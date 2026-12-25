extends SceneTree

const GUARD := preload("res://actors/ember_guard/EmberGuard.tscn")
const MOTION := preload("res://actors/ember_guard/guard_motion.gd")
const ATTACKS := preload("res://actors/ember_guard/guard_attack_poses.gd")
const AREA := preload("res://actors/ember_guard/guard_walkable_area.gd")
const DAMAGE := preload("res://actors/ember_guard/guard_damage_profile.gd")
const TICK := 1.0 / 120.0
const SPACE_EPSILON := 0.05
const TIME_EPSILON := 0.0001
const SLASHES: Array[StringName] = [&"horizontal", &"reverse", &"overhead", &"thrust"]
const LEGS: Array[StringName] = [&"pelvis", &"near_thigh", &"near_shin", &"near_foot",
	&"far_thigh", &"far_shin", &"far_foot"]
const TOUCHDOWN := MOTION.JUMP_PREPARATION + 2.0 * MOTION.JUMP_IMPULSE / MOTION.JUMP_GRAVITY

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for kit: Array in [[&"falchion", &"dagger"], [&"dagger", &"falchion"]]:
		for side: StringName in [&"near", &"far"]:
			for attack: StringName in SLASHES:
				for facing: int in [1, -1]:
					_check_airborne_clip(attack, side, facing, kit[0], kit[1])
	_check_landing_combo()
	_check_second_launch()
	_check_hitstop()
	_check_interrupt(&"hit_reaction", false)
	_check_interrupt(&"knockdown", true)
	print("Ember Guard airborne attack checks: %d passed, %d failed." % [_checks - _failures, _failures])
	quit(1 if _failures else 0)


func _check_airborne_clip(attack: StringName, side: StringName, facing: int, near: StringName, far: StringName) -> void:
	var fighter := _actor(near, far, facing)
	var control := _actor(near, far, facing)
	var rig: EmberGuard = fighter.rig
	var motion: MOTION = fighter.motion
	var reference: MOTION = control.motion
	var area: AREA = fighter.area
	var axis := Vector2(float(facing), -0.31).normalized()
	motion.request_jump(axis, true)
	reference.request_jump(axis, true)
	motion.advance_2d(0.205, axis, true, area)
	reference.advance_2d(0.205, axis, true, area)
	var strikes: Array[Dictionary] = []
	var samples := {&"count": 0, &"valid": true}
	var strike_listener := _observe_strikes(motion, strikes)
	var sweep_listener := func(hand: StringName, serial: int, previous: PackedVector2Array, current: PackedVector2Array) -> void:
		var timing := motion.snapshot()
		var match_rig := _same_segment(current, rig.weapon_segment(hand))
		samples.count += 1
		samples.valid = samples.valid and timing.active and hand == side and serial == timing.attack_id \
			and previous.size() == 2 and match_rig
	motion.strike_sampled.connect(sweep_listener)
	var accepted := motion.request_attack(attack, side, -facing)
	var first := motion.snapshot()
	var path_equal := true
	var saw_action := false
	var max_root_error := 0.0
	var max_leg_error := 0.0
	var pose_changes := false
	for tick in 170:
		var aim := Vector2(float(facing), 0.28).normalized() if tick > 17 else axis
		if reference.is_jumping():
			reference.advance_2d(TICK, aim, true, area)
		motion.advance_2d(TICK, aim, true, area)
		var action := motion.snapshot()
		if reference.is_jumping() and motion.is_jumping():
			var passive := reference.snapshot()
			var animated := rig.diagnostics()
			var unarmed: Dictionary = control.rig.diagnostics()
			max_root_error = maxf(max_root_error, (action.ground_position as Vector2).distance_to(passive.ground_position))
			for bone: StringName in LEGS:
				var point: Vector2 = animated.joints[bone]
				max_leg_error = maxf(max_leg_error, point.distance_to(unarmed.joints[bone]))
			path_equal = path_equal and action.jump_phase == passive.jump_phase and action.facing == facing \
				and absf(action.visual_height - passive.visual_height) < SPACE_EPSILON \
				and _same_contacts(animated.contacts, unarmed.contacts)
			if action.active:
				var weapon_hand: Vector2 = animated.hands[side].grip
				pose_changes = pose_changes or weapon_hand.distance_to(unarmed.hands[side].grip) > 3.0
		if action.attacking:
			saw_action = true
		elif saw_action and not motion.is_jumping():
			break
	var valid_events: bool = strikes.size() == 1 and strikes[0].side == side and strikes[0].serial == first.attack_id \
		and absf(strikes[0].time - float(first.profile.active.x)) < TIME_EPSILON
	_expect(accepted and first.attacking and first.airborne_attack and first.jump_phase == &"rise" and first.facing == facing
		and not motion.snapshot().attacking and saw_action and valid_events and samples.valid and samples.count >= 2
		and path_equal and max_root_error < SPACE_EPSILON and max_leg_error < SPACE_EPSILON and pose_changes,
		"%s from the %s hand keeps airborne movement, fitted sweeps and attack timing (%s, %s facing %d)" % [
			attack, side, near, far, facing], [valid_events, samples, path_equal, max_root_error, max_leg_error, pose_changes])
	motion.strike_started.disconnect(strike_listener)
	motion.strike_sampled.disconnect(sweep_listener)
	rig.free()
	control.rig.free()


func _check_second_launch() -> void:
	var fighter := _actor()
	var rig: EmberGuard = fighter.rig
	var motion: MOTION = fighter.motion
	var area: AREA = fighter.area
	rig.equip_hand(&"near", &"greatsword")
	motion.reset(-1)
	var strikes: Array[Dictionary] = []
	var strike_listener := _observe_strikes(motion, strikes)
	motion.request_jump(Vector2.LEFT, true)
	motion.advance_2d(0.18, Vector2.LEFT, true, area)
	var started := motion.request_attack()
	if started:
		motion.advance_2d(motion.snapshot().profile.active.x + TICK, Vector2.LEFT, true, area)
	var before := motion.snapshot()
	var accepted := motion.request_jump(Vector2.RIGHT, true)
	var after := motion.snapshot()
	var fitted := true
	for tick in 124:
		motion.advance_2d(TICK, Vector2.ZERO, false, area)
		for side in EmberGuard.SIDES:
			var grip := rig.get_grip_point(side).global_position
			fitted = fitted and grip.distance_to(rig.two_hand_socket(side)) < SPACE_EPSILON
	_expect(started and accepted and before.active and after.active and after.attack == &"heavy"
		and before.attack_id == after.attack_id and before.time == after.time and after.facing == -1
		and strikes.size() == 1 and fitted and not motion.is_jumping() and not motion.snapshot().attacking,
		"Second jump redirects an active two-hand heavy strike without changing its grips, timing, or strike ID")
	motion.strike_started.disconnect(strike_listener)
	rig.free()


func _check_landing_combo() -> void:
	var fighter := _actor()
	var rig: EmberGuard = fighter.rig
	var motion: MOTION = fighter.motion
	var area: AREA = fighter.area
	var axis := Vector2.RIGHT
	var profile := ATTACKS.profile(&"horizontal", &"near", rig.held_profile(&"near"), rig.held_tempo(&"near"))
	var active: Vector2 = profile.active
	motion.request_jump(axis, true)
	motion.advance_2d(TOUCHDOWN - (active.x + active.y) * 0.5, axis, true, area)
	var strikes: Array[Dictionary] = []
	var landings := {&"count": 0, &"serial": -1, &"active": false, &"soles": false}
	var observed := {&"fall": false, &"landing": false}
	var strike_listener := _observe_strikes(motion, strikes)
	var landing_listener := func(_point: Vector2) -> void:
		var state := motion.snapshot()
		landings.count += 1
		landings.serial = state.attack_id
		landings.active = state.active and state.attacking and state.locomotion_state == &"landing"
		landings.soles = _planted(rig.diagnostics().contacts)
	var sweep_listener := func(_side: StringName, serial: int, _previous: PackedVector2Array, _current: PackedVector2Array) -> void:
		var state := motion.snapshot()
		if serial == 1 and observed.has(state.jump_phase):
			observed[state.jump_phase] = true
	motion.jump_landed.connect(landing_listener)
	motion.strike_sampled.connect(sweep_listener)
	var accepted := motion.request_attack(&"horizontal", &"near") and motion.request_attack(&"reverse")
	var buffered_side: StringName = motion.snapshot().queued_side
	motion.advance_2d(1.52, axis, true, area)
	var end := motion.snapshot()
	var alternated: bool = strikes.size() == 2 and strikes[0].side == &"near" and strikes[1].side == &"far" \
		and strikes[0].serial == 1 and strikes[1].serial == 2
	_expect(accepted and buffered_side == &"far" and alternated and observed.fall and observed.landing
		and landings.count == 1 and landings.serial == 1 and landings.active and landings.soles
		and end.state == &"run" and end.attack.is_empty() and end.visual_height == 0.0,
		"One active hitbox crosses a planted landing intact, then dual wield chains to the other hand", [landings, observed, strikes, end.state])
	motion.strike_started.disconnect(strike_listener)
	motion.jump_landed.disconnect(landing_listener)
	motion.strike_sampled.disconnect(sweep_listener)
	rig.free()


func _check_hitstop() -> void:
	var fighter := _actor()
	var control := _actor()
	var rig: EmberGuard = fighter.rig
	var motion: MOTION = fighter.motion
	var reference: MOTION = control.motion
	var area: AREA = fighter.area
	var axis := Vector2(1.0, 0.33).normalized()
	motion.request_jump(axis, true)
	reference.request_jump(axis, true)
	motion.advance_2d(0.16, axis, true, area)
	reference.advance_2d(0.16, axis, true, area)
	motion.request_attack(&"horizontal", &"near")
	var first := motion.snapshot()
	var hit_event := func(_attack: StringName, _side: StringName, _serial: int) -> void: motion.hitstop(0.072)
	motion.strike_started.connect(hit_event)
	motion.advance_2d(first.profile.active.x, axis, true, area)
	reference.advance_2d(first.profile.active.x, axis, true, area)
	var paused := motion.snapshot()
	motion.advance_2d(0.044, axis, true, area)
	reference.advance_2d(0.044, axis, true, area)
	var later := motion.snapshot()
	var passive := reference.snapshot()
	var start: Vector2 = paused.ground_position
	var moved := start.distance_to(later.ground_position) > 3.0
	_expect(paused.hitstop > 0.07 and later.hitstop > 0.0 and later.time == paused.time and moved
		and absf(later.visual_height - paused.visual_height) > 0.2
		and absf(passive.visual_height - later.visual_height) < SPACE_EPSILON
		and rig.position.distance_to(control.rig.position) < SPACE_EPSILON,
		"An airborne hit pauses the action clock while gravity and ground travel keep advancing", [paused.time, later.time, moved])
	motion.strike_started.disconnect(hit_event)
	rig.free()
	control.rig.free()


func _check_interrupt(kind: StringName, fatal: bool) -> void:
	var fighter := _actor()
	var rig: EmberGuard = fighter.rig
	var motion: MOTION = fighter.motion
	var area: AREA = fighter.area
	var axis := Vector2(1.0, 0.48).normalized()
	motion.request_jump(axis, true)
	motion.advance_2d(0.118, axis, true, area)
	motion.request_attack(&"horizontal", &"near")
	motion.request_attack(&"overhead")
	var start := motion.snapshot()
	motion.advance_2d(float(start.profile.active.x) + TICK, axis, true, area)
	var before := motion.snapshot()
	var point := rig.position
	var incoming := DAMAGE.preset(kind)
	var hit := motion.receive_hit(incoming, Vector2.LEFT, fatal)
	var after := motion.snapshot()
	var initial_velocity: Vector2 = before.air_plane_velocity
	var preserved: bool = initial_velocity.distance_to(after.air_plane_velocity) < SPACE_EPSILON \
		and absf(after.visual_height - before.visual_height) < SPACE_EPSILON \
		and absf(after.vertical_speed - before.vertical_speed) < SPACE_EPSILON and rig.position == point
	var stale_sweeps: Array[int] = []
	var listener := func(_side: StringName, serial: int, _previous: PackedVector2Array, _current: PackedVector2Array) -> void:
		stale_sweeps.append(serial)
	motion.strike_sampled.connect(listener)
	motion.advance_2d(0.02, Vector2.ZERO, false, area)
	var response := motion.snapshot()
	_expect(before.active and before.queued_side == &"far" and hit and preserved
		and after.state == (&"dying" if fatal else &"airborne_knockback")
		and not after.active and after.attack.is_empty() and after.queued_attack.is_empty()
		and response.hitstop > 0.0 and absf(response.visual_height - after.visual_height) > 0.05
		and stale_sweeps.is_empty(), "Air interruption preserves altitude and momentum and clears both attack and buffer (%s)" % kind,
		[preserved, before.air_plane_velocity, after.air_plane_velocity, response.visual_height])
	motion.strike_sampled.disconnect(listener)
	rig.free()


func _observe_strikes(motion: MOTION, strikes: Array[Dictionary]) -> Callable:
	var listener := func(attack: StringName, side: StringName, serial: int) -> void:
		var state := motion.snapshot()
		strikes.append({&"attack": attack, &"side": side, &"serial": serial, &"time": state.time})
	motion.strike_started.connect(listener)
	return listener


func _same_segment(a: PackedVector2Array, b: PackedVector2Array) -> bool:
	return a.size() == 2 and b.size() == 2 and a[0].distance_to(b[0]) < SPACE_EPSILON and a[1].distance_to(b[1]) < SPACE_EPSILON


func _same_contacts(first: Array, second: Array) -> bool:
	for index in first.size():
		var a: Dictionary = first[index]
		var b: Dictionary = second[index]
		var contact: Vector2 = a.support_point
		if a.planted != b.planted or contact.distance_to(b.support_point) > SPACE_EPSILON:
			return false
	return first.size() == second.size()


func _planted(contacts: Array) -> bool:
	for entry: Dictionary in contacts:
		var point: Vector2 = entry.support_point
		if not entry.planted or absf(point.y - entry.floor_y) > SPACE_EPSILON:
			return false
	return contacts.size() == 2


func _actor(near: StringName = &"falchion", far: StringName = &"dagger", facing: int = 1) -> Dictionary:
	var rig := GUARD.instantiate() as EmberGuard
	root.add_child(rig)
	rig.position = Vector2(420.0, 380.0)
	rig.equip_hand(&"near", near)
	rig.equip_hand(&"far", far)
	rig.set_facing(facing)
	return {"rig": rig, "motion": MOTION.new(rig, &"relaxed"), "area": AREA.new(Rect2(0, 0, 1024, 880))}


func _expect(condition: bool, label: String, details: Variant = null) -> void:
	_checks += 1
	if condition:
		print("PASS ", label)
	else:
		_failures += 1
		push_error("FAIL %s%s" % [label, " · %s" % str(details) if details != null else ""])

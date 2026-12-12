extends SceneTree

const RIG := preload("res://actors/ember_guard/EmberGuard.tscn")
const MOTION := preload("res://actors/ember_guard/guard_motion.gd")
const DAMAGE := preload("res://actors/ember_guard/guard_damage_profile.gd")
const TICK := 1.0 / 120.0
const TOLERANCE := 0.03
const SIDES: Array[StringName] = [&"near", &"far"]
const GRIP_PAINT: Array[StringName] = [&"hand", &"thumb", &"item", &"fingers"]

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_idle_poses()
	_check_carry_configurations()
	_check_rigid_grips()
	_check_relaxed_arm_layers()
	_check_standing_switch()
	_check_quick_switches()
	_check_gait(false)
	_check_gait(true)
	_check_attacks()
	_check_damage_recovery()
	print("Ember Guard stance checks: %d passed, %d failed." % [_checks - _failures, _failures])
	quit(1 if _failures > 0 else 0)


func _check_idle_poses() -> void:
	var legacy := _actor()
	var relaxed := _actor(&"relaxed")
	var legacy_rig: EmberGuard = legacy.rig
	var relaxed_rig: EmberGuard = relaxed.rig
	var legacy_motion: MOTION = legacy.motion
	var relaxed_motion: MOTION = relaxed.motion
	var guard_blade := legacy_rig.weapon_segment(&"near")
	var carry_blade := relaxed_rig.weapon_segment(&"near")
	_expect(legacy_motion.get_stance() == &"combat" and relaxed_motion.get_stance() == &"relaxed"
		and guard_blade.size() == 2 and carry_blade.size() == 2
		and guard_blade[1].y < guard_blade[0].y and carry_blade[1].y > carry_blade[0].y,
		"Combat stays the default and relaxed idle carries the blade downward", [guard_blade, carry_blade])
	var start_neck: Vector2 = relaxed_rig.diagnostics().joints.neck
	var anchors: Dictionary[StringName, Vector2] = {}
	var breath := 0.0
	var drift := 0.0
	for index in 164:
		relaxed_motion.advance(TICK, 0.0, false)
		var pose := relaxed_rig.diagnostics()
		breath = maxf(breath, start_neck.distance_to(pose.joints.neck))
		for contact: Dictionary in pose.contacts:
			var point := relaxed_rig.to_global(contact.support_point)
			var anchor: Vector2 = anchors.get_or_add(contact.side, point)
			drift = maxf(drift, anchor.distance_to(point))
	_expect(breath > 0.3 and breath < 3.5 and drift <= TOLERANCE,
		"Relaxed breathing moves the upper body gently while soles stay still", [breath, drift])
	relaxed_motion.reset()
	_expect(relaxed_motion.get_stance() == &"relaxed" and not relaxed_motion.snapshot().stance_transitioning,
		"Reset keeps the selected stance without leaving a pending blend")
	legacy_rig.free()
	relaxed_rig.free()


func _check_carry_configurations() -> void:
	for kit: Array in [[&"", &""], [&"falchion", &""], [&"dagger", &""], [&"", &"falchion"], [&"", &"dagger"],
		[&"falchion", &"falchion"], [&"dagger", &"dagger"], [&"falchion", &"dagger"],
		[&"dagger", &"falchion"]]:
		var fixture := _actor(&"relaxed", kit[0], kit[1])
		var rig: EmberGuard = fixture.rig
		var motion: MOTION = fixture.motion
		var carries := true
		var aligned := true
		for index in 106:
			motion.advance(TICK * 4.0, 0.0, false)
			var diagnostics := rig.diagnostics()
			var hands: Dictionary = diagnostics.hands
			var near_grip: Vector2 = hands.near.grip
			carries = carries and near_grip.distance_to(hands.far.grip) > 25.0
			for side: StringName in SIDES:
				var blade := rig.weapon_segment(side)
				if rig.held_item(side).is_empty():
					carries = carries and blade.is_empty()
				else:
					aligned = aligned and _neutral_wrist(diagnostics, side)
					carries = carries and blade.size() == 2 and blade[1].y < -1.0 and blade[1].x > blade[0].x
					if side == &"near" and blade.size() == 2:
						carries = carries and blade[1].y > blade[0].y
		_expect(carries and aligned, "Relaxed kit %s has neutral wrists, separate hands and clear blades" % str(kit),
			[carries, aligned])
		rig.free()


func _check_rigid_grips() -> void:
	for kit: Array in [[&"falchion", &"falchion"], [&"dagger", &"dagger"],
		[&"falchion", &"dagger"], [&"dagger", &"falchion"]]:
		for direction: int in [1, -1]:
			var fixture := _actor(&"combat", kit[0], kit[1])
			var rig: EmberGuard = fixture.rig
			var motion: MOTION = fixture.motion
			motion.reset(direction)
			var mounted := _grip_state(rig)
			var fixed := true
			for travel: Array in [[0.0, false], [float(direction), false], [float(direction), true]]:
				for stance: StringName in [&"relaxed", &"combat"]:
					fixed = motion.set_stance(stance) and fixed
					for index in 25:
						motion.advance(TICK, travel[0], travel[1])
						fixed = _same_grips(mounted, _grip_state(rig)) and fixed
			for side: StringName in SIDES:
				motion.reset(direction)
				fixed = motion.set_stance(&"relaxed") and fixed
				motion.advance(0.24, 0.0, false)
				fixed = motion.request_attack(&"horizontal", side) and fixed
				for index in 69:
					motion.advance(TICK, 0.0, false)
					fixed = _same_grips(mounted, _grip_state(rig)) and fixed
			_expect(fixed, "Both rigid grips retain their paint and socket for %s facing %s" % [str(kit), direction])
			rig.free()


func _check_relaxed_arm_layers() -> void:
	for facing: int in [1, -1]:
		var fixture := _actor(&"relaxed", &"falchion", &"dagger")
		var rig: EmberGuard = fixture.rig
		var motion: MOTION = fixture.motion
		motion.reset(facing)
		var aligned := true
		for travel: Array in [[0.0, false], [float(facing), false], [float(facing), true]]:
			for frame in 38:
				motion.advance(TICK, travel[0], travel[1])
				var torso := rig.get_part(&"torso").get_index()
				var thigh := rig.get_part(&"far_thigh").get_index()
				aligned = aligned and rig.get_part(&"far_upper_arm").get_index() < thigh \
					and rig.get_part(&"far_forearm").get_index() < rig.get_part(&"far_bracer").get_index() \
					and rig.get_part(&"far_bracer").get_index() < rig.get_part(&"far_hand").get_index() \
					and rig.get_part(&"far_hand").get_index() < rig.get_part(&"far_item").get_index() \
					and rig.get_part(&"far_item").get_index() < rig.get_part(&"far_fingers").get_index() \
					and rig.get_part(&"far_fingers").get_index() < rig.get_part(&"far_thumb").get_index() \
					and rig.get_part(&"far_thumb").get_index() < thigh \
					and rig.get_part(&"near_upper_arm").get_index() > torso \
					and rig.get_part(&"near_forearm").get_index() < rig.get_part(&"near_hand").get_index()
		_expect(aligned, "The far arm and its weapon stay behind the thigh while the near arm stays in front facing %s" % facing)
		rig.free()


func _check_standing_switch() -> void:
	var fixture := _actor(&"relaxed")
	var rig: EmberGuard = fixture.rig
	var motion: MOTION = fixture.motion
	for stance: StringName in [&"combat", &"relaxed"]:
		var grip := rig.get_grip_point(&"near")
		var start := grip.global_position
		var origin := rig.position
		var requested := motion.toggle_stance()
		var immediate := motion.snapshot()
		var previous := start
		var previous_angle := grip.global_rotation
		var largest_step := 0.0
		var largest_turn := 0.0
		var minimum_clearance := INF
		var switched_pose := &""
		for index in 24:
			motion.advance(TICK, 0.0, false)
			largest_step = maxf(largest_step, grip.global_position.distance_to(previous))
			largest_turn = maxf(largest_turn, absf(angle_difference(previous_angle, grip.global_rotation)))
			minimum_clearance = minf(minimum_clearance, -rig.weapon_segment(&"near")[1].y)
			previous = grip.global_position
			previous_angle = grip.global_rotation
			if index == 14:
				switched_pose = rig.diagnostics().hands.near.pose
		var end := motion.snapshot()
		_expect(requested and immediate.stance == stance and immediate.stance_transitioning
			and immediate.state == &"idle" and not end.stance_transitioning and end.can_switch_stance
			and origin.is_equal_approx(rig.position) and start.distance_to(previous) > 10.0 and largest_step < 6.5
			and largest_turn < deg_to_rad(18.0) and minimum_clearance > 3.0 and switched_pose == &"weapon_grip",
			"A manual switch to %s follows a continuous wrist path at the same root" % stance,
			[start, previous, largest_step, rad_to_deg(largest_turn), minimum_clearance, switched_pose])
	rig.free()


func _check_quick_switches() -> void:
	var fixture := _actor(&"relaxed", &"falchion", &"dagger")
	var rig: EmberGuard = fixture.rig
	var motion: MOTION = fixture.motion
	var near_grip := rig.get_grip_point(&"near")
	var largest_retarget := 0.0
	var accepted := true
	for interval: int in [5, 3, 13, 7, 9, 24]:
		var before := near_grip.global_transform
		accepted = motion.toggle_stance() and accepted
		accepted = accepted and near_grip.global_transform.is_equal_approx(before)
		for index in interval:
			var angle := near_grip.global_rotation
			motion.advance(TICK, 0.0, false)
			largest_retarget = maxf(largest_retarget, absf(angle_difference(angle, near_grip.global_rotation)))
	_expect(accepted and motion.get_stance() == &"relaxed" and not motion.snapshot().stance_transitioning
		and largest_retarget < deg_to_rad(18.0),
		"Rapid stance requests retarget the current pose without a grip snap", rad_to_deg(largest_retarget))
	rig.free()


func _check_gait(running: bool) -> void:
	var relaxed := _actor(&"relaxed")
	var combat := _actor()
	var relaxed_rig: EmberGuard = relaxed.rig
	var combat_rig: EmberGuard = combat.rig
	var relaxed_motion: MOTION = relaxed.motion
	var combat_motion: MOTION = combat.motion
	var style := &"run" if running else &"walk"
	var maximum_sole_error := 0.0
	var arm_gap := 0.0
	for index in 100:
		relaxed_motion.advance(TICK, 1.0, running)
		combat_motion.advance(TICK, 1.0, running)
		if index < 50:
			continue
		var carried := relaxed_rig.diagnostics()
		var guarded := combat_rig.diagnostics()
		for side in carried.contacts.size():
			var carried_sole: Vector2 = carried.contacts[side].point
			var guarded_sole: Vector2 = guarded.contacts[side].point
			maximum_sole_error = maxf(maximum_sole_error, carried_sole.distance_to(guarded_sole))
		var carried_grip: Vector2 = carried.hands.near.grip
		var guarded_grip: Vector2 = guarded.hands.near.grip
		arm_gap = maxf(arm_gap, absf(carried_grip.y - guarded_grip.y))
	var moving := relaxed_motion.snapshot()
	var guard_snapshot := combat_motion.snapshot()
	var start := relaxed_rig.position
	var switched := relaxed_motion.set_stance(&"combat")
	var selected := relaxed_motion.snapshot()
	_expect(moving.state == style and guard_snapshot.state == style
		and absf(moving.phase - guard_snapshot.phase) <= TOLERANCE and maximum_sole_error <= TOLERANCE
		and arm_gap > 8.0 and switched and selected.phase == moving.phase and relaxed_rig.position == start,
		"Relaxed %s changes upper-body carriage and preserves gait phase and sole paths" % style,
		[maximum_sole_error, arm_gap, moving.phase, selected.phase])
	for stance: StringName in [&"combat", &"relaxed"]:
		var carried_cleanly := relaxed_motion.set_stance(stance)
		var minimum_clearance := INF
		for index in 24:
			relaxed_motion.advance(TICK, 1.0, running)
			combat_motion.advance(TICK, 1.0, running)
			var transition := relaxed_motion.snapshot()
			var reference := combat_motion.snapshot()
			carried_cleanly = carried_cleanly and transition.state == style and transition.phase == reference.phase
			minimum_clearance = minf(minimum_clearance, -relaxed_rig.weapon_segment(&"near")[1].y)
		_expect(carried_cleanly and relaxed_rig.position.distance_to(combat_rig.position) <= TOLERANCE
			and not relaxed_motion.snapshot().stance_transitioning and minimum_clearance > 9.0,
			"Switching to %s during %s keeps moving with the blade clear of the floor" % [stance, style],
			minimum_clearance)
	relaxed_rig.free()
	combat_rig.free()


func _check_attacks() -> void:
	for sample: Array in [[&"thrust", &"near"], [&"horizontal", &"far"]]:
		var attack: StringName = sample[0]
		var side: StringName = sample[1]
		var relaxed := _actor(&"relaxed", &"dagger", &"falchion")
		var combat := _actor(&"combat", &"dagger", &"falchion")
		var relaxed_rig: EmberGuard = relaxed.rig
		var combat_rig: EmberGuard = combat.rig
		var relaxed_motion: MOTION = relaxed.motion
		var combat_motion: MOTION = combat.motion
		var relaxed_hits := []
		var combat_hits := []
		var relaxed_listener := _strike_listener(relaxed_motion, relaxed_rig, relaxed_hits)
		var combat_listener := _strike_listener(combat_motion, combat_rig, combat_hits)
		relaxed_motion.strike_started.connect(relaxed_listener)
		combat_motion.strike_started.connect(combat_listener)
		var accepted := relaxed_motion.request_attack(attack, side) and combat_motion.request_attack(attack, side)
		var ready := relaxed_motion.snapshot()
		var reference := combat_motion.snapshot()
		var toggle_blocked := not relaxed_motion.toggle_stance()
		for index in 75:
			relaxed_motion.advance(TICK, 0.0, false)
			combat_motion.advance(TICK, 0.0, false)
		var first_hit: bool = relaxed_hits.size() == 1 and combat_hits.size() == 1 \
			and absf(relaxed_hits[0].time - float(ready.profile.active.x)) <= 0.0001 \
			and absf(relaxed_hits[0].time - combat_hits[0].time) <= 0.0001 \
			and _same_blade(relaxed_hits[0].blade, combat_hits[0].blade)
		_expect(accepted and ready.state == &"attack" and ready.stance == &"combat" and ready.time == 0.0
			and not ready.can_switch_stance and ready.profile == reference.profile and toggle_blocked and first_hit,
			"%s-hand %s starts immediately from relaxed with the combat contact timing and blade" % [side, attack],
			[ready.state, ready.time, ready.profile, relaxed_hits, combat_hits])
		relaxed_motion.strike_started.disconnect(relaxed_listener)
		combat_motion.strike_started.disconnect(combat_listener)
		relaxed_rig.free()
		combat_rig.free()
	var empty := _actor(&"relaxed", &"", &"")
	var empty_motion: MOTION = empty.motion
	_expect(not empty_motion.request_attack() and empty_motion.get_stance() == &"relaxed",
		"Rejected empty-hand input does not change stance")
	empty.rig.free()


func _check_damage_recovery() -> void:
	var fixture := _actor(&"relaxed")
	var motion: MOTION = fixture.motion
	var accepted := motion.receive_hit(DAMAGE.preset(&"knockdown"), Vector2.RIGHT)
	var immediate := motion.snapshot()
	var guarded := true
	var seen: Dictionary[StringName, bool] = {}
	for index in 340:
		var current := motion.snapshot()
		if current.state == &"idle":
			break
		seen[current.state] = true
		guarded = guarded and not current.can_switch_stance and not motion.toggle_stance()
		motion.advance(TICK, 0.0, false)
	var recovered := motion.snapshot()
	_expect(accepted and immediate.stance == &"combat" and guarded and seen.has(&"grounded")
		and seen.has(&"get_up") and recovered.state == &"idle" and recovered.stance == &"combat"
		and recovered.can_switch_stance and motion.set_stance(&"relaxed"),
		"Damage selects combat and stance controls return after the grounded recovery", [immediate.state, seen, recovered.state])
	fixture.rig.free()


func _actor(stance: StringName = &"", near: StringName = &"falchion", far: StringName = &"") -> Dictionary:
	var rig := RIG.instantiate() as EmberGuard
	root.add_child(rig)
	rig.equip_hand(&"near", near)
	rig.equip_hand(&"far", far)
	var motion := MOTION.new(rig) if stance.is_empty() else MOTION.new(rig, stance)
	return {"rig": rig, "motion": motion}


func _strike_listener(motion: MOTION, rig: EmberGuard, hits: Array) -> Callable:
	return func(_attack: StringName, side: StringName, _serial: int) -> void:
		hits.append({"time": motion.snapshot().time, "blade": rig.weapon_segment(side)})


func _same_blade(first: PackedVector2Array, second: PackedVector2Array) -> bool:
	return first.size() == 2 and second.size() == 2 \
		and first[0].distance_to(second[0]) <= TOLERANCE and first[1].distance_to(second[1]) <= TOLERANCE


func _neutral_wrist(view: Dictionary, side: StringName) -> bool:
	var wrist: Vector2 = view.hands[side].wrist
	var grip: Vector2 = view.hands[side].grip
	var elbow: Vector2 = view.joints[_part_id(side, &"forearm")]
	return absf((wrist - elbow).angle_to(grip - wrist)) < 0.005


func _grip_state(rig: EmberGuard) -> Dictionary:
	var hands: Dictionary = rig.diagnostics().hands
	var result := {}
	for side: StringName in SIDES:
		var marker := rig.get_grip_point(side)
		var hand := marker.get_parent().get_parent() as Bone2D
		var wrist_frame := hand.global_transform.affine_inverse()
		var parts := {}
		for suffix: StringName in GRIP_PAINT:
			var sprite := rig.get_part(_part_id(side, suffix))
			parts[suffix] = [sprite.texture, sprite.offset, wrist_frame * sprite.global_transform]
		result[side] = {"pose": hands[side].pose, "socket": wrist_frame * marker.global_transform, "parts": parts}
	return result


func _same_grips(initial: Dictionary, current: Dictionary) -> bool:
	for side: StringName in SIDES:
		var before: Dictionary = initial[side]
		var after: Dictionary = current[side]
		if after.pose != &"weapon_grip" or not _same_transform(before.socket, after.socket):
			return false
		for suffix: StringName in GRIP_PAINT:
			var first: Array = before.parts[suffix]
			var last: Array = after.parts[suffix]
			if first[0] != last[0] or first[1] != last[1] or not _same_transform(first[2], last[2]):
				return false
	return true


func _same_transform(first: Transform2D, second: Transform2D) -> bool:
	return first.origin.distance_to(second.origin) < 0.005 \
		and first.x.distance_to(second.x) < 0.001 and first.y.distance_to(second.y) < 0.001


func _part_id(side: StringName, suffix: StringName) -> StringName:
	return StringName("%s_%s" % [side, suffix])


func _expect(condition: bool, label: String, details: Variant = null) -> void:
	_checks += 1
	if condition:
		print("PASS ", label)
	else:
		_failures += 1
		push_error("FAIL %s%s" % [label, " · %s" % str(details) if details != null else ""])

extends SceneTree

const RIG := preload("res://actors/ember_guard/EmberGuard.tscn")
const GAIT := preload("res://actors/ember_guard/guard_locomotion.gd")
const LOWER_LEGS := preload("res://tests/ember_guard_lower_leg_checks.gd")
const MOTION_PATH := "res://actors/ember_guard/guard_motion.gd"
const ATTACKS_PATH := "res://actors/ember_guard/guard_attack_poses.gd"
const YARD_PATH := "res://game/Main.tscn"
const TICK := 1.0 / 120.0
const YARD_TICK := 1.0 / 60.0
const EPSILON := 0.025
const SIDES: Array[StringName] = [&"near", &"far"]
const ATTACKS: Array[StringName] = [&"horizontal", &"reverse", &"overhead", &"thrust"]
const JOINT_LINKS := [
	[&"near_upper_arm", &"near_forearm"], [&"near_forearm", &"near_hand"],
	[&"far_upper_arm", &"far_forearm"], [&"far_forearm", &"far_hand"],
	[&"near_thigh", &"near_shin"], [&"near_shin", &"near_foot"],
	[&"far_thigh", &"far_shin"], [&"far_shin", &"far_foot"],
]

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var motion_script := load(MOTION_PATH) as Script
	var attack_script := load(ATTACKS_PATH) as Script
	_expect(motion_script != null and attack_script != null, "The motion driver and attack poses load")
	if motion_script != null and attack_script != null:
		var rig := RIG.instantiate() as EmberGuard
		root.add_child(rig)
		await process_frame
		_check_idle_leg_poses(rig)
		_check_limited_foot_rock(rig)
		var motion: RefCounted = motion_script.new(rig)
		_check_locomotion(rig, motion)
		_check_attack_pacing(attack_script)
		_check_attacks(rig, motion, attack_script)
		_check_dual_attack_clearance(rig, attack_script)
		_check_combo(rig, motion, attack_script)
		_check_motion_transitions(rig, motion, attack_script)
		_check_armed_profiles(rig, motion, attack_script)
		rig.free()
		await _check_training_yard(attack_script)
	print("Ember Guard motion checks: %d passed, %d failed." % [_checks - _failures, _failures])
	quit(1 if _failures > 0 else 0)


func _check_idle_leg_poses(rig: EmberGuard) -> void:
	var base := rig.motion_base_pose()
	var spans := _limb_spans(rig.diagnostics())
	var errors: Array = []
	for offset: float in [-3.0, 0.0, 3.0]:
		var pose := base.duplicate()
		pose.pelvis = (base.pelvis as Vector2) + Vector2(offset, minf(absf(offset), 1.5))
		pose.pelvis_deg = float(base.pelvis_deg) + offset
		rig.apply_motion_pose(pose)
		var view := rig.diagnostics()
		var issues := LOWER_LEGS.pose_issues(rig, view)
		if not issues.is_empty() or _span_error(spans, _limb_spans(view)) > EPSILON:
			errors.append([offset, issues])
	rig.apply_motion_pose(base)
	_expect(errors.is_empty(), "The integrated legs hold their paint and sole contacts across idle weight shifts", errors)


func _check_limited_foot_rock(rig: EmberGuard) -> void:
	var base := rig.motion_base_pose()
	var baseline := _sole_axes(rig.diagnostics())
	var errors: Array = []
	for direction: float in [-1.0, 1.0]:
		var angles := []
		for request: float in [90.0, 170.0]:
			var pose := base.duplicate()
			pose.near_foot_deg = direction * request
			pose.far_foot_deg = -direction * request
			rig.apply_motion_pose(pose)
			var view := rig.diagnostics()
			var issues := LOWER_LEGS.pose_issues(rig, view)
			if not issues.is_empty():
				errors.append([direction, request, issues])
			angles.append(_sole_axes(view))
		for side: StringName in SIDES:
			var rest: Vector2 = baseline[side]
			var applied: Vector2 = angles[0][side]
			var rock := absf(rad_to_deg(rest.angle_to(applied)))
			if rock <= 0.1 or rock > 18.1 or applied.distance_to(angles[1][side]) > EPSILON:
				errors.append([side, rock, "rock does not reach a consistent bounded pose"])
	rig.apply_motion_pose(base)
	_expect(errors.is_empty(), "Extreme ankle inputs produce bounded continuous foot rock on the floor", errors)


func _sole_axes(view: Dictionary) -> Dictionary:
	var axes := {}
	for contact: Dictionary in view.contacts:
		axes[contact.side] = (contact.toe as Vector2) - (contact.heel as Vector2)
	return axes


func _check_locomotion(rig: EmberGuard, motion: RefCounted) -> void:
	var standing := rig.diagnostics()
	var spans := _limb_spans(standing)
	_advance(motion, 60, 1.0)
	var walked: bool = _snapshot(motion).state == &"walk"
	var walk := _measure_gait(rig, motion, false, 120, spans)
	_advance(motion, 60, 1.0, true)
	var ran: bool = _snapshot(motion).state == &"run"
	var run := _measure_gait(rig, motion, true, 150, spans)
	_expect(walked and ran and run.distance > walk.distance * 2.0,
		"Walk and run use distinct settled movement and cadence", [walk.distance, run.distance])
	_expect(walk.airborne == 0 and run.airborne > 0 and run.clear_airborne > 0
		and walk.seen.size() == 2 and run.seen.size() == 2,
		"Both boots support walk and run has frames with two clear airborne soles",
		[walk.seen, walk.airborne, run.seen, run.airborne, run.clear_airborne])
	_expect(walk.contact_error <= EPSILON and run.contact_error <= EPSILON
		and walk.slide <= EPSILON and run.slide <= EPSILON,
		"Planted painted soles stay on their floor rails and hold a fixed world position",
		[walk.contact_error, walk.slide, run.contact_error, run.slide])
	_expect(walk.phase_error <= 0.00001 and run.phase_error <= 0.00001,
		"Walk and run advance their phase in proportion to actual travel", [walk.phase_error, run.phase_error])
	_expect(walk.span_error <= EPSILON and run.span_error <= EPSILON and walk.grips and run.grips,
		"Both gaits keep the limb lengths and mounted grip registration", [walk.span_error, run.span_error])
	_expect(walk.paint_errors.is_empty() and run.paint_errors.is_empty(),
		"Walk contacts, passing poses, run contacts and flight keep continuous lower leg meshes",
		[walk.paint_errors.slice(0, 4), run.paint_errors.slice(0, 4)])

	_advance(motion, 60, 1.0)
	var slowed: bool = _snapshot(motion).state == &"walk"
	_advance(motion, 60, 0.0)
	var walked_to_idle: bool = _snapshot(motion).state == &"idle"
	_advance(motion, 60, 1.0, true)
	_advance(motion, 60, 0.0)
	_expect(slowed and walked_to_idle and _snapshot(motion).state == &"idle",
		"Run can settle to walk or directly to idle")

	var limit := rig.position.x + 29.0
	var bounds := Vector2(-INF, limit)
	_advance(motion, 120, 1.0, true, bounds)
	var blocked := _snapshot(motion)
	_advance(motion, 70, 1.0, true, bounds)
	var held := _snapshot(motion)
	_expect(absf(rig.position.x - limit) <= EPSILON and held.phase == blocked.phase,
		"A blocked run stops at the boundary and stops advancing its stride", [rig.position.x, limit, blocked.phase, held.phase])
	_advance(motion, 40, -1.0, true, bounds)
	_expect(rig.position.x < limit - 5.0 and int(_snapshot(motion).facing) < 0,
		"Running away from the wall resumes travel in the other direction")
	_advance(motion, 40, 1.0)
	_advance(motion, 40, 0.0)


func _measure_gait(rig: EmberGuard, motion: RefCounted, running: bool, ticks: int, spans: PackedFloat32Array) -> Dictionary:
	var result := {"airborne": 0, "clear_airborne": 0, "seen": {}, "contact_error": 0.0,
		"slide": 0.0, "span_error": 0.0, "distance": 0.0, "phase_error": 0.0, "grips": true, "paint_errors": []}
	var anchors := {}
	var start := rig.position.x
	var last_x := start
	var previous_phase: float = _snapshot(motion).phase
	var stride := GAIT.speed(running) * GAIT.duration(running)
	for index in ticks:
		motion.call(&"advance", TICK, 1.0, running)
		var phase: float = _snapshot(motion).phase
		var expected_step := (rig.position.x - last_x) / stride
		result.phase_error = maxf(result.phase_error, absf(fposmod(phase - previous_phase, 1.0) - expected_step))
		last_x = rig.position.x
		previous_phase = phase
		var view := rig.diagnostics()
		if index % 4 == 0:
			var issues := LOWER_LEGS.pose_issues(rig, view)
			if not issues.is_empty():
				result.paint_errors.append([phase, issues])
		result.grips = result.grips and _grip_stays_registered(rig, view, &"near") and _grip_stays_registered(rig, view, &"far")
		var planted := 0
		var lifted := 0
		for contact: Dictionary in view.contacts:
			var side: StringName = contact.side
			var painted: Vector2 = contact.support_point
			if not contact.planted:
				anchors.erase(side)
				if painted.y < float(contact.floor_y) - 0.5:
					lifted += 1
				continue
			planted += 1
			result.seen[side] = true
			result.contact_error = maxf(result.contact_error, absf(painted.y - float(contact.floor_y)))
			var world_x := rig.to_global(painted).x
			var anchor: float = anchors.get_or_add(side, world_x)
			result.slide = maxf(result.slide, absf(world_x - anchor))
		if planted == 0:
			result.airborne += 1
			if lifted == SIDES.size():
				result.clear_airborne += 1
		result.span_error = maxf(result.span_error, _span_error(spans, _limb_spans(view)))
	result.distance = rig.position.x - start
	return result


func _check_attack_pacing(attack_script: Script) -> void:
	var target_durations := {&"horizontal": 0.550, &"reverse": 0.480, &"overhead": 0.650, &"thrust": 0.500}
	var authored: Dictionary = attack_script.get_script_constant_map().TIMING
	var errors: Array = []
	for attack: StringName in ATTACKS:
		var old: Array = authored[attack]
		var old_active: Vector2 = old[1]
		var main: Dictionary = attack_script.call(&"profile", attack, &"near", &"sword")
		var new_active: Vector2 = main.active
		var original_recovery := float(old[0]) - old_active.y
		var new_recovery := float(main.duration) - new_active.y
		var active_duration := new_active.y - new_active.x
		var paced_contact := absf(active_duration - 0.071) < 0.001 if attack == &"thrust" \
			else is_equal_approx(active_duration, old_active.y - old_active.x)
		if (not is_equal_approx(main.duration, target_durations[attack])
				or not paced_contact
				or new_active.x <= old_active.x or new_recovery <= original_recovery):
			errors.append([attack, "base duration or allocation", main])
		if attack == &"thrust":
			var retracted: float = attack_script.call(&"time_at_phase", attack, 0.265, main.duration)
			var extended: float = attack_script.call(&"time_at_phase", attack, 0.400, main.duration)
			if extended - retracted < 1.18 * (0.400 - 0.265) * float(old[0]):
				errors.append([attack, "forward extension needs its own extra time", retracted, extended])
		for side: StringName in SIDES:
			var sword: Dictionary = attack_script.call(&"profile", attack, side, &"sword")
			var dagger: Dictionary = attack_script.call(&"profile", attack, side, &"dagger")
			if dagger.duration >= sword.duration:
				errors.append([attack, side, "dagger should be faster", dagger.duration, sword.duration])
			for timing: Dictionary in [sword, dagger]:
				var marks: Array[float] = [
					timing.active.x, timing.active.y, timing.combo.x, timing.combo.y,
					timing.trail.x, timing.trail.y, timing.release, timing.chain_at,
				]
				var authored_marks: Array[float] = [
					old[1].x, old[1].y, old[2].x, old[2].y, old[3].x, old[3].y, old[4], old[5],
				]
				for index in marks.size():
					var phase: float = attack_script.call(&"authored_phase", attack, marks[index], timing.duration)
					var elapsed: float = attack_script.call(&"time_at_phase", attack, phase, timing.duration)
					if (not is_equal_approx(phase, authored_marks[index] / float(old[0]))
							or not is_equal_approx(elapsed, marks[index])):
						errors.append([attack, side, "marker drift", marks[index], phase, elapsed])
	_expect(errors.is_empty(),
		"The cuts preserve their strike speed while Thrust extends its reach over a longer contact window",
		errors.slice(0, 8))


func _check_attacks(rig: EmberGuard, motion: RefCounted, attack_script: Script) -> void:
	var armed := rig.equip_hand(&"near", &"falchion") and rig.equip_hand(&"far", &"falchion")
	_expect(armed, "Both hands can carry live falchions for the attack checks")
	if not armed:
		return
	var events: Array[Dictionary] = []
	var capture := func(side: StringName, serial: int, previous: PackedVector2Array, current: PackedVector2Array) -> void:
		events.append({"side": side, "serial": serial, "previous": previous, "current": current,
			"view": _snapshot(motion), "matches_paint": _matches_live_segment(rig, side, current)})
	motion.connect(&"strike_sampled", capture)
	var spans := _limb_spans(rig.diagnostics())
	var durations: Array[float] = []
	for attack: StringName in ATTACKS:
		for side: StringName in SIDES:
			var profile: Dictionary = attack_script.call(&"profile", attack, side, &"sword")
			if side == &"near" and not durations.has(profile.duration):
				durations.append(profile.duration)
			events.clear()
			_check_attack(rig, motion, attack, side, profile, spans, events)
	motion.disconnect(&"strike_sampled", capture)
	_expect(durations.size() >= 3, "Attack profiles have distinct timings", durations)


func _check_attack(rig: EmberGuard, motion: RefCounted, attack: StringName, side: StringName,
		profile: Dictionary, spans: PackedFloat32Array, events: Array[Dictionary]) -> void:
	var accepted: bool = motion.call(&"request_attack", attack, side)
	var label := "%s %s" % [side, attack]
	_expect(accepted, "%s starts on demand from guard" % label)
	if not accepted:
		return
	var start := _snapshot(motion)
	var serial: int = start.attack_id
	var active: Vector2 = profile.active
	var trail: Vector2 = profile.trail
	var combo: Vector2 = profile.combo
	var duration: float = profile.duration
	var release: float = profile.release
	var chain: float = profile.chain_at
	var valid_windows := 0.0 < active.x and active.x < active.y and active.y < duration \
		and 0.0 <= trail.x and trail.x < active.y and active.x < trail.y and trail.y <= duration \
		and combo.x <= chain and chain <= combo.y and combo.y <= duration \
		and active.y <= chain and active.y <= release and release <= duration
	var timing_errors: Array = []
	var pose_errors: Array = []
	var lower_leg_errors: Array = []
	var observed_active := false
	var observed_trail := false
	var previous_end := Vector2.INF
	var tip_travel := 0.0
	var palm := rig.get_part(_side_id(side, "hand"))
	var head := rig.get_part(&"head")
	var behind_head := false
	var strikes_in_front := false
	for index in ceili(duration / TICK) + 3:
		var state := _snapshot(motion)
		if state.state != &"attack":
			break
		var time: float = state.time
		if state.attack_side != side or state.attack_id != serial or state.attack != attack \
				or not _matches_window(time, bool(state.active), active) \
				or not _matches_window(time, bool(state.trail), trail):
			timing_errors.append([time, state.active, state.trail])
		observed_active = observed_active or bool(state.active)
		observed_trail = observed_trail or bool(state.trail)
		behind_head = behind_head or ((side == &"near" or time < active.x) and palm.get_index() < head.get_index())
		strikes_in_front = strikes_in_front or (bool(state.active) and palm.get_index() > head.get_index())
		var view := rig.diagnostics()
		if attack == &"thrust":
			var issues := LOWER_LEGS.pose_issues(rig, view)
			if not issues.is_empty():
				lower_leg_errors.append([time, issues])
		if _span_error(spans, _limb_spans(view)) > EPSILON \
				or not _grip_stays_registered(rig, view, &"near") \
				or not _grip_stays_registered(rig, view, &"far"):
			pose_errors.append(time)
		var path := rig.weapon_segment(side)
		if path.size() == 2:
			if previous_end.is_finite() and bool(state.active):
				tip_travel += path[1].distance_to(previous_end)
			previous_end = path[1]
		motion.call(&"advance", TICK, 0.0, false)
	var stray: Array = []
	for event: Dictionary in events:
		var event_time: float = event.view.time
		if event.side != side or event.serial != serial or event.current.size() != 2 \
				or event.previous.size() != 2 or event_time < active.x - 0.001 or event_time > active.y + 0.001 \
				or not event.matches_paint:
			stray.append([event.side, event.serial, event_time])
	_expect(valid_windows and timing_errors.is_empty() and stray.is_empty() and not events.is_empty()
		and observed_active and observed_trail and _snapshot(motion).state == &"idle",
		"%s follows its authored active and trail windows, emits from the correct side and recovers to idle" % label,
		[active, trail, combo, timing_errors.slice(0, 4), stray.slice(0, 4), events.size()])
	_expect(pose_errors.is_empty() and tip_travel > 5.0,
		"%s keeps both grips, rigid limbs and a moving painted blade segment" % label,
		[tip_travel, pose_errors.slice(0, 5)])
	if attack == &"overhead":
		_expect(strikes_in_front and behind_head == (side == &"far"),
			"%s applies the striking hand's intended depth throughout the overhead" % label)
	if attack == &"thrust":
		_expect(lower_leg_errors.is_empty(), "%s keeps paint and sole registration across anticipation, strike and follow-through" % label,
			lower_leg_errors.slice(0, 4))


func _matches_window(time: float, enabled: bool, window: Vector2) -> bool:
	if absf(time - window.x) <= 0.0001 or absf(time - window.y) <= 0.0001:
		return true
	return enabled == (time > window.x and time < window.y)


func _check_dual_attack_clearance(rig: EmberGuard, attack_script: Script) -> void:
	var previous_near := rig.held_item(&"near")
	var previous_far := rig.held_item(&"far")
	var errors := []
	var one_handed := rig.held_item_ids().filter(func(id: StringName) -> bool:
		var info := rig.held_item_info(id)
		return not info.two_handed and not info.firearm and info.profile != &"none")
	for near: StringName in one_handed:
		for far: StringName in one_handed:
			rig.equip_hand(&"near", near)
			rig.equip_hand(&"far", far)
			var base := rig.motion_base_pose()
			for side: StringName in SIDES:
				for attack: StringName in ATTACKS:
					var issue := _dual_attack_issue(rig, attack_script, base, side, attack)
					if not issue.is_empty():
						errors.append([near, far, side, attack, issue])
	rig.set_facing(1)
	rig.equip_hand(&"near", previous_near)
	rig.equip_hand(&"far", previous_far)
	rig.apply_motion_pose(rig.motion_base_pose())
	_expect(errors.is_empty(), "All paired blade loadouts keep both grips and clear the opposing edge during contact",
		errors.slice(0, 4))


func _dual_attack_issue(rig: EmberGuard, attack_script: Script, base: Dictionary,
		side: StringName, attack: StringName) -> Array:
	var family := rig.held_profile(side)
	var tempo := rig.held_tempo(side)
	var timing: Dictionary = attack_script.call(&"profile", attack, side, family, tempo)
	var active: Vector2 = timing.active
	for facing: int in [-1, 1]:
		rig.set_facing(facing)
		for frame in 25:
			var time := lerpf(active.x, active.y, float(frame) / 24.0)
			var pose: Dictionary = attack_script.call(&"sample", attack, side, time, base, family, tempo)
			rig.apply_motion_pose(pose)
			var view := rig.diagnostics()
			if not _grip_stays_registered(rig, view, &"near") or not _grip_stays_registered(rig, view, &"far"):
				return [facing, time, "grip registration"]
			var near := rig.weapon_segment(&"near")
			var far := rig.weapon_segment(&"far")
			if near.size() != 2 or far.size() != 2 \
					or Geometry2D.segment_intersects_segment(near[0], near[1], far[0], far[1]) != null:
				return [facing, time, "blade intersection"]
	return []


func _check_combo(rig: EmberGuard, motion: RefCounted, attack_script: Script) -> void:
	var attacks := [&"horizontal", &"reverse", &"overhead"]
	rig.equip_hand(&"far", &"")
	var one_hand := _play_combo(rig, motion, attack_script)
	_expect(one_hand.attacks == attacks and one_hand.sides == [&"near", &"near", &"near"]
		and one_hand.buffered and one_hand.continuous,
		"One-handed Horizontal, Reverse and Overhead attacks chain without an idle gap", one_hand)
	rig.equip_hand(&"far", &"falchion")
	var dual := _play_combo(rig, motion, attack_script)
	_expect(dual.attacks == attacks and dual.sides == [&"near", &"far", &"near"]
		and dual.buffered and dual.continuous,
		"Dual wield alternates armed hands across the same continuous combo", dual)


func _play_combo(rig: EmberGuard, motion: RefCounted, attack_script: Script) -> Dictionary:
	var result := {"attacks": [], "sides": [], "buffered": true, "continuous": true,
		"maximum_hand_step": 0.0}
	if not motion.call(&"request_attack", &"horizontal", &"near"):
		return result
	var serial := -1
	var previous_hands := {}
	for index in 230:
		var state := _snapshot(motion)
		if state.state != &"attack":
			break
		if state.attack_id != serial:
			serial = state.attack_id
			result.attacks.append(state.attack)
			result.sides.append(state.attack_side)
			if result.attacks.size() < 3:
				var accepted: bool = motion.call(&"request_attack")
				var duplicate: bool = motion.call(&"request_attack")
				result.buffered = result.buffered and accepted and not duplicate
		var hands: Dictionary = rig.diagnostics().hands
		for side: StringName in SIDES:
			var grip: Vector2 = hands[side].grip
			if previous_hands.has(side):
				result.maximum_hand_step = maxf(result.maximum_hand_step, grip.distance_to(previous_hands[side]))
			previous_hands[side] = grip
		motion.call(&"advance", TICK, 0.0, false)
	var landed := _snapshot(motion)
	result.continuous = landed.state == &"idle" and result.maximum_hand_step <= 20.0

	var last_side: StringName = result.sides.back() if not result.sides.is_empty() else &"near"
	var profile: Dictionary = attack_script.call(&"profile", &"horizontal", last_side, &"sword")
	var accepted: bool = motion.call(&"request_attack", &"horizontal", last_side)
	if accepted:
		var window: Vector2 = profile.combo
		_advance(motion, ceili(window.y / TICK) + 1, 0.0)
		var state := _snapshot(motion)
		result.buffered = result.buffered and state.state == &"attack" and not motion.call(&"request_attack")
		_advance(motion, ceili(profile.duration / TICK) + 3, 0.0)
	else:
		result.buffered = false
	return result


func _check_motion_transitions(rig: EmberGuard, motion: RefCounted, attack_script: Script) -> void:
	rig.equip_hand(&"far", &"")
	var cases := [{"running": false, "state": &"walk"}, {"running": true, "state": &"run"}]
	var errors := []
	for entry: Dictionary in cases:
		_advance(motion, 45, 1.0, entry.running)
		var before := _snapshot(motion)
		var before_pose := rig.diagnostics()
		var start := rig.position
		var accepted: bool = motion.call(&"request_attack", &"horizontal", &"near")
		var begun := _snapshot(motion)
		var after_pose := rig.diagnostics()
		var transition := _pose_snap(before_pose, after_pose)
		var profile: Dictionary = attack_script.call(&"profile", &"horizontal", &"near", &"sword")
		var active: Vector2 = profile.active
		_advance(motion, floori(active.x / TICK) - 1, 1.0, entry.running)
		var early_distance := rig.position.distance_to(start)
		var early_active: bool = _snapshot(motion).active
		_advance(motion, ceili(profile.duration / TICK) + 45, 1.0, entry.running)
		var after := _snapshot(motion)
		if not accepted or before.state != entry.state or begun.state != &"attack" \
				or after.state != entry.state or early_active or transition > 18.0 \
				or early_distance >= float(active.x) * 70.0 or rig.position.x <= start.x:
			errors.append([entry.state, before.state, begun.state, after.state, transition, early_distance, early_active])
		_advance(motion, 60, 0.0)
	_expect(errors.is_empty(), "Walk and run enter attacks smoothly, restrict early movement and resume held input", errors)


func _pose_snap(before: Dictionary, after: Dictionary) -> float:
	var near_before: Vector2 = before.hands.near.grip
	var far_before: Vector2 = before.hands.far.grip
	var pelvis_before: Vector2 = before.joints.pelvis
	return maxf(pelvis_before.distance_to(after.joints.pelvis),
		maxf(near_before.distance_to(after.hands.near.grip), far_before.distance_to(after.hands.far.grip)))


func _check_armed_profiles(rig: EmberGuard, motion: RefCounted, attack_script: Script) -> void:
	var sword: Dictionary = attack_script.call(&"profile", &"horizontal", &"near", &"sword")
	var dagger: Dictionary = attack_script.call(&"profile", &"horizontal", &"near", &"dagger")
	var heavy: Dictionary = attack_script.call(&"profile", &"horizontal", &"near", &"heavy")
	_expect(dagger.duration < sword.duration and heavy.duration > sword.duration,
		"Short and heavy profiles remain independently configurable", [dagger.duration, sword.duration, heavy.duration])
	rig.equip_hand(&"near", &"")
	rig.equip_hand(&"far", &"")
	var empty := rig.held_item(&"near").is_empty() and rig.weapon_segment(&"near").is_empty()
	var refused: bool = not motion.call(&"request_attack", &"thrust", &"near")
	_expect(empty and refused, "An empty hand cannot start an attack or generate a blade sweep")
	rig.equip_hand(&"near", &"falchion")
	_advance(motion, 40, -1.0, true)
	_advance(motion, 45, 0.0)
	var launched: bool = motion.call(&"request_attack", &"thrust", &"near")
	_advance(motion, 18, 0.0)
	var segment := rig.weapon_segment(&"near")
	_expect(launched and int(_snapshot(motion).facing) < 0 and _matches_live_segment(rig, &"near", segment),
		"Facing left reflects the actual weapon segment with the rig", segment)
	_advance(motion, 100, 0.0)


func _check_training_yard(attack_script: Script) -> void:
	var scene := load(YARD_PATH) as PackedScene
	_expect(scene != null, "The gameplay scene loads with the shared motion controller")
	if scene == null:
		return
	var yard := scene.instantiate() as Node2D
	var has_api := yard.has_method(&"tick") and yard.has_method(&"request_attack") \
		and yard.has_method(&"set_loadout") and yard.has_method(&"snapshot")
	_expect(has_api, "Training Yard exposes the same operations its normal inputs use")
	if not has_api:
		yard.free()
		return
	yard.set(&"effects_enabled", false)
	root.add_child(yard)
	yard.set_physics_process(false)
	await process_frame
	var rig := yard.get(&"guard") as EmberGuard
	var target := yard.get(&"practice_target") as Node2D
	var motion := yard.get(&"motion") as RefCounted
	var sounds: Array[StringName] = []
	var contacts: Array[int] = []
	var pauses: Array[float] = []
	yard.connect(&"sound_event", func(id: StringName, _point: Vector2) -> void: sounds.append(id))
	yard.connect(&"strike_contact", func(_side: StringName, id: int, _point: Vector2) -> void:
		contacts.append(id)
		pauses.append(_snapshot(motion).hitstop))
	var original_target := target.position
	target.position.x += 900.0
	var started: bool = yard.call(&"request_attack", &"horizontal", &"near")
	var paused_on_miss := false
	for index in 60:
		yard.call(&"tick", YARD_TICK, 0.0, false)
		paused_on_miss = paused_on_miss or float(yard.call(&"snapshot").hitstop) > 0.0
	_expect(started and not paused_on_miss and contacts.is_empty()
		and sounds.count(&"attack_swing") == 1 and not sounds.has(&"attack_impact"),
		"A missed attack emits its swing sound and does not cause contact or hitstop", sounds)

	target.position = original_target
	var armed := _align_target_to_strike(rig, target, attack_script)
	var samples := {"overlaps": 0}
	var on_sample := func(_side: StringName, _id: int, _previous: PackedVector2Array, current: PackedVector2Array) -> void:
		var view: Dictionary = yard.call(&"snapshot")
		var center: Vector2 = view.target_center
		var nearest := Geometry2D.get_closest_point_to_segment(center, current[0], current[1])
		if nearest.distance_to(center) <= float(view.target_radius):
			samples.overlaps += 1
	motion.connect(&"strike_sampled", on_sample)
	var contact_attack: bool = yard.call(&"request_attack", &"horizontal", &"near")
	var froze := false
	var pause_seconds := 0.0
	for index in 60:
		yard.call(&"tick", YARD_TICK, 0.0, false)
		var state: Dictionary = yard.call(&"snapshot")
		if pause_seconds == 0.0 and state.hitstop > 0.0:
			pause_seconds = float(state.hitstop)
			yard.call(&"tick", minf(TICK, pause_seconds * 0.5), 1.0, true)
			var paused: Dictionary = yard.call(&"snapshot")
			froze = paused.time == state.time and paused.position == state.position and paused.hitstop < state.hitstop
	motion.disconnect(&"strike_sampled", on_sample)
	var after: Dictionary = yard.call(&"snapshot")
	_expect(armed and contact_attack and samples.overlaps > 1 and after.impact_count == 1
		and contacts == [after.last_impact_attack] and sounds.count(&"attack_impact") == 1,
		"A sustained overlap records exactly one target contact and impact sound for the swing",
		[samples.overlaps, after.impact_count, contacts, sounds])
	_expect(froze and pauses.size() == 1 and is_equal_approx(pauses[0], yard.get(&"light_pause"))
		and is_equal_approx(pauses[0], 0.025) and after.state == &"idle",
		"Confirmed contact briefly freezes attack time and travel before recovery continues", [pauses, froze, after.state])

	target.position.x += 900.0
	_check_yard_loadouts(yard, rig, attack_script)
	yard.free()


func _align_target_to_strike(rig: EmberGuard, target: Node2D, attack_script: Script) -> bool:
	var baseline := rig.motion_base_pose()
	var profile: Dictionary = attack_script.call(&"profile", &"horizontal", &"near", &"sword")
	var active: Vector2 = profile.active
	var strike: Dictionary = attack_script.call(&"sample", &"horizontal", &"near", lerpf(active.x, active.y, 0.5), baseline, &"sword")
	rig.apply_motion_pose(strike)
	var blade := rig.weapon_segment(&"near")
	rig.apply_motion_pose(baseline)
	if blade.size() != 2:
		return false
	var center: Vector2 = target.call(&"contact_center")
	target.global_position += blade[0].lerp(blade[1], 0.55) - center
	return true


func _check_yard_loadouts(yard: Node2D, rig: EmberGuard, attack_script: Script) -> void:
	_expect(yard.call(&"set_loadout", &"near"), "Fit the reference falchion before measuring both blades")
	var sword := rig.weapon_segment(&"near")
	var dagger: bool = yard.call(&"set_loadout", &"dagger")
	var short_blade := rig.weapon_segment(&"near")
	var thrust: bool = yard.call(&"request_attack", &"thrust", &"near")
	var dagger_state: Dictionary = yard.call(&"snapshot")
	var dagger_profile: Dictionary = attack_script.call(&"profile", &"thrust", &"near", &"short")
	for index in 60:
		yard.call(&"tick", YARD_TICK, 0.0, false)
	var single: bool = yard.call(&"set_loadout", &"far")
	var near_empty: bool = not yard.call(&"request_attack", &"thrust", &"near")
	var chop: bool = yard.call(&"request_attack", &"overhead", &"far")
	var chop_state: Dictionary = yard.call(&"snapshot")
	var chop_profile: Dictionary = attack_script.call(&"profile", &"overhead", &"far", &"sword")
	_expect(dagger and thrust and sword.size() == 2 and short_blade.size() == 2
		and short_blade[0].distance_to(short_blade[1]) < sword[0].distance_to(sword[1])
		and dagger_state.profile == dagger_profile,
		"The live dagger uses its shorter visible blade and thrust timing", [short_blade, dagger_state])
	_expect(single and near_empty and chop and chop_state.profile == chop_profile
		and _matches_live_segment(rig, &"far", rig.weapon_segment(&"far")),
		"The far-only falchion uses its own painted edge and overhead timings", chop_state)


func _matches_live_segment(rig: EmberGuard, side: StringName, segment: PackedVector2Array) -> bool:
	var item_id := _side_id(side, "item")
	var item := rig.get_part(item_id)
	var spec := rig.module_spec(item_id)
	return segment.size() == 2 and item != null and not spec.is_empty() \
		and segment[0].distance_to(item.to_global(item.offset + spec.get("hit_from_px", spec.pivot_px))) <= EPSILON \
		and segment[1].distance_to(item.to_global(item.offset + spec.get("hit_to_px", spec.end_px))) <= EPSILON


func _grip_stays_registered(rig: EmberGuard, view: Dictionary, side: StringName) -> bool:
	var hand: Dictionary = view.hands[side]
	if hand.anatomical_hand != (&"right" if side == &"near" else &"left"):
		return false
	var marker := rig.get_grip_point(side)
	var item := rig.get_part(_side_id(side, "item"))
	var palm := rig.get_part(_side_id(side, "hand"))
	var fingers := rig.get_part(_side_id(side, "fingers"))
	var thumb := rig.get_part(_side_id(side, "thumb"))
	if marker == null or item == null or palm == null or fingers == null or thumb == null:
		return false
	if rig.held_item(side).is_empty():
		return not item.visible and not fingers.visible and not thumb.visible
	var matches := item.global_position.distance_to(marker.global_position) <= EPSILON \
		and rig.to_global(hand.grip).distance_to(marker.global_position) <= EPSILON \
		and palm.global_transform.is_equal_approx(fingers.global_transform) \
		and palm.global_transform.is_equal_approx(thumb.global_transform)
	var ordered := palm.get_index() < item.get_index() and item.get_index() < fingers.get_index()
	if hand.thumb_order == &"behind_item":
		ordered = ordered and palm.get_index() < thumb.get_index() and thumb.get_index() < item.get_index()
	else:
		ordered = ordered and hand.thumb_order == &"in_front_of_item" and fingers.get_index() < thumb.get_index()
	return matches and ordered


func _limb_spans(view: Dictionary) -> PackedFloat32Array:
	var joints: Dictionary = view.joints
	var spans := PackedFloat32Array()
	for link: Array in JOINT_LINKS:
		var start: Vector2 = joints[link[0]]
		spans.append(start.distance_to(joints[link[1]]))
	return spans


func _span_error(expected: PackedFloat32Array, actual: PackedFloat32Array) -> float:
	var error := 0.0
	for index in expected.size():
		error = maxf(error, absf(expected[index] - actual[index]))
	return error


func _side_id(side: StringName, suffix: String) -> StringName:
	return StringName("%s_%s" % [side, suffix])


func _snapshot(motion: RefCounted) -> Dictionary:
	return motion.call(&"snapshot")


func _advance(motion: RefCounted, ticks: int, axis: float, running: bool = false,
		bounds := Vector2(-INF, INF)) -> void:
	for index in ticks:
		motion.call(&"advance", TICK, axis, running, bounds)


func _expect(condition: bool, description: String, details: Variant = null) -> void:
	_checks += 1
	if condition:
		print("PASS ", description)
		return
	_failures += 1
	push_error("FAIL %s%s" % [description, " · %s" % str(details) if details != null else ""])

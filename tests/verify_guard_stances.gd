extends SceneTree

const RIG := preload("res://actors/ember_guard/EmberGuard.tscn")
const YARD := preload("res://game/Main.tscn")
const MOTION := preload("res://actors/ember_guard/guard_motion.gd")
const DAMAGE := preload("res://actors/ember_guard/guard_damage_profile.gd")
const RELAXED_POSES := preload("res://actors/ember_guard/guard_relaxed_poses.gd")
const LOCOMOTION := preload("res://actors/ember_guard/guard_locomotion.gd")
const TICK := 1.0 / 120.0
const TOLERANCE := 0.03
const SIDES: Array[StringName] = [&"near", &"far"]
const ITEMS: Array[StringName] = [&"", &"falchion", &"dagger"]
const GRIP_PAINT: Array[StringName] = [&"hand", &"thumb", &"item", &"fingers"]

var _checks := 0
var _failures := 0
var _pixels: Dictionary[Texture2D, Image] = {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_idle_poses()
	_check_combat_free_arm()
	_check_offhand_guard()
	_check_carry_configurations()
	_check_rigid_grips()
	_check_relaxed_arm_layers()
	_check_relaxed_transitions()
	_check_standing_switch()
	_check_quick_switches()
	_check_gait(false)
	_check_gait(true)
	_check_attacks()
	_check_damage_recovery()
	_check_player_auto_relax()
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


func _check_combat_free_arm() -> void:
	for weapon: StringName in [&"falchion", &"pistol", &"smg", &"tesla", &"hand_launcher", &"sawed_off"]:
		for free: StringName in SIDES:
			var near := weapon if free == &"far" else &""
			var far := weapon if free == &"near" else &""
			var armed := &"far" if free == &"near" else &"near"
			var combat := _actor(&"combat", near, far)
			var relaxed := _actor(&"relaxed", near, far)
			var rig: EmberGuard = combat.rig
			var motion: MOTION = combat.motion
			var reference: MOTION = relaxed.motion
			var shoulder := _part_id(free, &"upper_arm")
			var glove := _part_id(free, &"hand")
			var depth_ok := true
			var ready := true
			var follows := true
			for mode: StringName in [&"idle", &"walk", &"run"]:
				var running := mode == &"run"
				var moving := mode != &"idle"
				var facing := 1 if free == &"far" else -1
				var axis := float(facing) if moving else 0.0
				var step := (LOCOMOTION.duration(running) if moving else RELAXED_POSES.BREATH_PERIOD) / 12.0
				motion.reset(facing)
				reference.reset(facing)
				motion.advance(0.26, axis, running)
				reference.advance(0.26, axis, running)
				for frame in 12:
					motion.advance(step, axis, running)
					reference.advance(step, axis, running)
					var guard := rig.diagnostics()
					var carry: Dictionary = relaxed.rig.diagnostics()
					# Compare shoulder-relative motion. The combat pelvis stays braced
					# while the relaxed idle pelvis rises and falls on its planted feet.
					var first: Vector2 = guard.hands[free].grip - guard.joints[shoulder]
					var second: Vector2 = carry.hands[free].grip - carry.joints[shoulder]
					follows = follows and first.distance_to(second) < (TOLERANCE if moving else 2.1) \
						and absf(angle_difference(guard.hands[free].angle, carry.hands[free].angle)) < 0.001
					var behind := rig.get_part(glove).get_index() < rig.get_part(&"far_thigh").get_index()
					depth_ok = depth_ok and (behind if free == &"far" else \
						rig.get_part(glove).get_index() > rig.get_part(&"torso").get_index())
					if rig.is_firearm(armed):
						var pivot := _part_id(armed, &"upper_arm")
						var low: Vector2 = guard.hands[armed].grip - guard.joints[pivot]
						var rest: Vector2 = carry.hands[armed].grip - carry.joints[pivot]
						ready = ready and low.distance_to(rest) < (TOLERANCE if moving else 2.1) \
							and absf(angle_difference(guard.hands[armed].angle, carry.hands[armed].angle)) < (0.001 if moving else 0.10)
					else:
						var blade := rig.weapon_segment(armed)
						ready = ready and blade[1].y < blade[0].y
			_expect(follows and depth_ok and ready,
				"Combat %s uses its idle carry while the free %s arm follows relaxed breathing, walk and run" % [weapon, free],
				[follows, depth_ok, ready])
			motion.reset()
			motion.advance(0.26, 0, false)
			var launched := motion.request_jump()
			motion.advance(0.38, 0, false)
			var jump := rig.diagnostics()
			_expect(launched and jump.hands[free].grip.y > jump.joints[shoulder].y + 15.0,
				"The %s jump keeps the free %s arm low through the apex" % [weapon, free])
			rig.free()
			relaxed.rig.free()


func _check_offhand_guard() -> void:
	for body: StringName in [&"smith", &"ember_guard"]:
		var reference := _actor(&"combat", &"falchion", &"falchion")
		var sword := _actor(&"relaxed", &"falchion", &"falchion")
		var pistol := _actor(&"relaxed", &"falchion", &"pistol")
		var actors := [reference, sword, pistol]
		for actor in actors:
			actor.rig.set_body_type(body)
		for facing in [-1, 1]:
			for actor in actors:
				actor.motion.reset(facing)
			var guard_error := 0.0
			var matching := true
			for mode in [&"idle", &"walk", &"run", &"idle"]:
				var axis := 0.0 if mode == &"idle" else float(facing)
				for frame in 24:
					for actor in actors:
						actor.motion.advance(4.0 * TICK, axis, mode == &"run")
					var guard := _arm_frame(reference.rig.diagnostics())[1]
					var blade := _arm_frame(sword.rig.diagnostics())[1]
					var gun := _arm_frame(pistol.rig.diagnostics())[1]
					# The breathing torso may shift the guard slightly, but the
					# pistol must use exactly the same elbow and grip as the sword.
					guard_error = maxf(guard_error, absf(guard.y - blade.y))
					matching = matching and gun.distance_to(blade) < TOLERANCE
			_expect(guard_error < 5.0 and matching,
				"%s offhand pistol and sword keep guard through idle, walk, run and stop facing %s" % [body, facing],
				[guard_error, matching])
		for actor in actors:
			actor.rig.free()


func _check_carry_configurations() -> void:
	_expect(RELAXED_POSES.BREATH_PERIOD >= 1.8 and RELAXED_POSES.BREATH_PERIOD <= 2.5,
		"Relaxed idle uses the intended breathing cadence", RELAXED_POSES.BREATH_PERIOD)
	for near: StringName in ITEMS:
		for far: StringName in ITEMS:
			for facing: int in [1, -1]:
				var fixture := _actor(&"relaxed", near, far)
				var reference := _actor(&"combat", near, far)
				for mode: StringName in [&"idle", &"walk", &"run"]:
					_check_carry_cycle(fixture, reference, mode, facing, [near, far])
				fixture.rig.free()
				reference.rig.free()


func _check_carry_cycle(fixture: Dictionary, reference: Dictionary, mode: StringName,
		facing: int, kit: Array[StringName]) -> void:
	var rig: EmberGuard = fixture.rig
	var motion: MOTION = fixture.motion
	var combat_rig: EmberGuard = reference.rig
	var combat_motion: MOTION = reference.motion
	var moving := mode != &"idle"
	var running := mode == &"run"
	var axis := float(facing) if moving else 0.0
	var duration := LOCOMOTION.duration(running) if moving else RELAXED_POSES.BREATH_PERIOD
	rig.position = Vector2.ZERO
	combat_rig.position = Vector2.ZERO
	motion.reset(facing)
	combat_motion.reset(facing)
	motion.advance(0.35, axis, running)
	combat_motion.advance(0.35, axis, running)
	var initial := rig.diagnostics()
	var start := _arm_frame(initial)
	var last := start
	var minima := start
	var maxima := start
	var sum := Vector2.ZERO
	var product := 0.0
	var legs_match := true
	var fixed_grips := true
	var carries := true
	var readable := 0
	var tilt := 0.0
	var frames := ceili(duration / (2.0 * TICK))
	var mounted := _grip_state(combat_rig)
	for index in frames:
		var step := minf(2.0 * TICK, duration - index * 2.0 * TICK)
		motion.advance(step, axis, running)
		combat_motion.advance(step, axis, running)
		var view := rig.diagnostics()
		last = _arm_frame(view)
		minima = [minima[0].min(last[0]), minima[1].min(last[1])]
		maxima = [maxima[0].max(last[0]), maxima[1].max(last[1])]
		sum += Vector2(last[0].x, last[1].x)
		product += last[0].x * last[1].x
		fixed_grips = _same_grips(mounted, _grip_state(rig, view)) and fixed_grips
		if _far_grip_visible(rig, view):
			readable += 1
		if moving:
			legs_match = _same_leg_paths(view, combat_rig.diagnostics()) and legs_match
		else:
			legs_match = _same_idle_supports(view.contacts, initial.contacts) and legs_match
		for side: StringName in SIDES:
			var blade := rig.weapon_segment(side)
			if rig.held_item(side).is_empty():
				carries = carries and blade.is_empty()
			elif blade.size() == 2:
				var blade_delta := blade[1] - blade[0]
				if side == &"far":
					var guard := combat_rig.weapon_segment(side)
					carries = carries and blade_delta.y < 0.0 and blade_delta.distance_to(guard[1] - guard[0]) < TOLERANCE
				else:
					carries = carries and _neutral_wrist(view, side) and blade_delta.x * facing > 0.0
				carries = carries and blade[1].y - rig.position.y < -1.0
				if side == &"near" and kit[0] == &"falchion":
					tilt += rad_to_deg(atan2(blade_delta.y, blade_delta.x * facing))
			else:
				carries = false
	var near_span: Vector4 = maxima[0] - minima[0]
	var far_span: Vector4 = maxima[1] - minima[1]
	var arm_minimum := 11.0 if running else (4.0 if moving else 2.6)
	var anti_phase := product / frames - sum.x * sum.y / float(frames * frames)
	var closed_loop: bool = start[0].distance_to(last[0]) < 0.4 and start[1].distance_to(last[1]) < 0.4
	var readable_carry := readable >= frames * 0.8
	var near_tilt := tilt / frames
	var natural_tilt := mode != &"idle" or kit[0] != &"falchion" or (near_tilt >= 7.0 and near_tilt <= 30.0)
	var free_swing := far_span.x >= arm_minimum and far_span.y > 0.6 and (not moving or anti_phase < 0.0)
	_expect(carries and fixed_grips and legs_match and closed_loop and readable_carry and natural_tilt
		and near_span.x >= arm_minimum and near_span.y > 0.6 and (not kit[1].is_empty() or free_swing),
		"Relaxed %s for %s facing %s keeps its leg path, grip and offhand guard or free swing" % [mode, kit, facing],
		{"carry": carries, "fixed": fixed_grips, "legs": legs_match, "closed": closed_loop, "cuff": readable,
			"frames": frames, "shoulders": Vector2(near_span.x, far_span.x), "elbows": Vector2(near_span.y, far_span.y),
			"covariance": anti_phase, "near_tilt": near_tilt})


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
				aligned = aligned and rig.get_part(&"far_upper_arm").get_index() < rig.get_part(&"far_forearm").get_index() \
					and rig.get_part(&"far_pauldron").get_index() < rig.get_part(&"far_forearm").get_index() \
					and rig.get_part(&"far_forearm").get_index() < rig.get_part(&"far_bracer").get_index() \
					and rig.get_part(&"far_bracer").get_index() < rig.get_part(&"far_hand").get_index() \
					and rig.get_part(&"far_hand").get_index() < rig.get_part(&"far_item").get_index() \
					and rig.get_part(&"far_item").get_index() < rig.get_part(&"far_fingers").get_index() \
					and rig.get_part(&"far_fingers").get_index() < rig.get_part(&"far_thumb").get_index() \
					and rig.get_part(&"far_thumb").get_index() < thigh \
					and rig.get_part(&"near_upper_arm").get_index() > torso \
					and rig.get_part(&"near_forearm").get_index() < rig.get_part(&"near_hand").get_index()
		_expect(aligned, "The relaxed far arm and whole grip sit behind the thigh while the near arm stays in front facing %s" % facing)
		rig.free()


func _check_relaxed_transitions() -> void:
	for facing: int in [1, -1]:
		var fixture := _actor(&"relaxed", &"falchion", &"dagger")
		var rig: EmberGuard = fixture.rig
		var motion: MOTION = fixture.motion
		motion.reset(facing)
		motion.advance(0.35, 0.0, false)
		for stage: Array in [[&"walk", float(facing), false], [&"run", float(facing), true], [&"idle", 0.0, false]]:
			var prior: StringName = motion.snapshot().state
			var measured := _transition_bounds(rig, motion, stage[1], stage[2], 32)
			_expect(motion.snapshot().state == stage[0] and _continuous_transition(measured),
				"Relaxed %s to %s preserves elbow, wrist and depth continuity facing %s" % [prior, stage[0], facing], measured)
		for stance: StringName in [&"combat", &"relaxed"]:
			var switched := motion.set_stance(stance)
			var measured := _transition_bounds(rig, motion, 0.0, false, 25)
			_expect(switched and motion.get_stance() == stance and _continuous_transition(measured),
				"Transition to %s keeps both arms continuous facing %s" % [stance, facing], measured)
		_check_running_attack(rig, motion, facing)
		rig.free()


func _check_running_attack(rig: EmberGuard, motion: MOTION, facing: int) -> void:
	var reference := _actor(&"combat", &"falchion", &"dagger")
	var combat_rig: EmberGuard = reference.rig
	var combat_motion: MOTION = reference.motion
	combat_motion.reset(facing)
	motion.advance(0.38, float(facing), true)
	combat_motion.advance(0.38, float(facing), true)
	var hits := []
	var combat_hits := []
	var listener := _strike_listener(motion, rig, hits)
	var combat_listener := _strike_listener(combat_motion, combat_rig, combat_hits)
	motion.strike_started.connect(listener)
	combat_motion.strike_started.connect(combat_listener)
	var accepted := motion.request_attack(&"horizontal", &"far", facing)
	accepted = combat_motion.request_attack(&"horizontal", &"far", facing) and accepted
	var attack := motion.snapshot()
	var timing: Vector2 = attack.profile.get(&"active", Vector2.ZERO)
	var entry_frames := ceili(minf(MOTION.READYING_ATTACK_BLEND, timing.x) / TICK)
	var measured := _transition_bounds(rig, motion, float(facing), true, entry_frames)
	combat_motion.advance(entry_frames * TICK, float(facing), true)
	var same_contact_path := true
	for frame in range(entry_frames, ceili(timing.x / TICK) + 1):
		motion.advance(TICK, float(facing), true)
		combat_motion.advance(TICK, float(facing), true)
		for side: StringName in SIDES:
			same_contact_path = _same_blade(_local_blade(rig, rig.weapon_segment(side)),
				_local_blade(combat_rig, combat_rig.weapon_segment(side))) and same_contact_path
	var struck: bool = hits.size() == 1 and combat_hits.size() == 1 \
		and absf(hits[0].time - timing.x) <= 0.0001 and absf(combat_hits[0].time - timing.x) <= 0.0001 \
		and _same_blade(_local_blade(rig, hits[0].blade), _local_blade(combat_rig, combat_hits[0].blade))
	_expect(accepted and attack.time == 0.0 and attack.stance == &"combat" and struck and same_contact_path
		and measured.x < 12.8 and measured.y < 19.0 and measured.z <= 1.0,
		"Relaxed run starts the far-hand attack immediately and joins its approved strike arc facing %s" % facing,
		[measured, same_contact_path, hits, combat_hits])
	motion.strike_started.disconnect(listener)
	combat_motion.strike_started.disconnect(combat_listener)
	combat_rig.free()


func _local_blade(rig: EmberGuard, blade: PackedVector2Array) -> PackedVector2Array:
	if blade.size() != 2:
		return PackedVector2Array()
	return PackedVector2Array([rig.to_local(blade[0]), rig.to_local(blade[1])])


func _transition_bounds(rig: EmberGuard, motion: MOTION, axis: float, running: bool, frames: int) -> Vector3:
	var previous := rig.diagnostics()
	var far_ahead := rig.get_part(&"far_hand").get_index() > rig.get_part(&"torso").get_index()
	var result := Vector3.ZERO
	for index in frames:
		motion.advance(TICK, axis, running)
		var current := rig.diagnostics()
		var current_ahead := rig.get_part(&"far_hand").get_index() > rig.get_part(&"torso").get_index()
		if current_ahead != far_ahead:
			result.z += 1.0
		far_ahead = current_ahead
		for side: StringName in SIDES:
			var elbow := _part_id(side, &"forearm")
			var previous_arm: Dictionary = previous.hands[side]
			var current_arm: Dictionary = current.hands[side]
			result.x = maxf(result.x, (previous.joints[elbow] as Vector2).distance_to(current.joints[elbow]))
			result.x = maxf(result.x, (previous_arm.wrist as Vector2).distance_to(current_arm.wrist))
			result.x = maxf(result.x, (previous_arm.grip as Vector2).distance_to(current_arm.grip))
			result.y = maxf(result.y, rad_to_deg(absf(angle_difference(previous_arm.angle, current_arm.angle))))
		previous = current
	return result


func _continuous_transition(measured: Vector3) -> bool:
	return measured.x < 8.0 and measured.y < 20.0 and measured.z <= 1.0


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


func _check_player_auto_relax() -> void:
	var yard := YARD.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	yard.set_training_target(&"opponent")
	var motion: MOTION = yard.motion
	motion.aim_at(Vector2(100, 435))
	var started := motion.request_attack()
	yard.tick(motion.snapshot().state_duration, Vector2.ZERO, false)
	yard.tick(1.0 - TICK, Vector2.ZERO, false)
	var ready := motion.get_stance() == &"combat"
	yard.tick(TICK, Vector2.ZERO, false)
	_expect(started and ready and motion.get_stance() == &"relaxed" and motion.snapshot().stance_transitioning
		and yard.opponent_motion.get_stance() == &"combat",
		"Only the player starts lowering the weapon exactly one second after the swing ends")
	yard.tick(0.06, Vector2.ZERO, false)
	_expect(motion.request_attack() and motion.get_stance() == &"combat" and motion.snapshot().time == 0.0,
		"An attack immediately interrupts automatic lowering")
	yard.tick(motion.snapshot().state_duration + 0.9, Vector2.ZERO, false)
	var cast := motion.request_cast(&"lightning")
	yard.tick(MOTION.CAST.DURATION + 0.5, Vector2.ZERO, false)
	yard.tick(0.25, Vector2.LEFT, false)
	_expect(cast and motion.get_stance() == &"combat", "A cast restarts the full combat timeout")
	yard.tick(0.5, Vector2.LEFT, true)
	_expect(motion.get_stance() == &"relaxed" and motion.snapshot().state == &"run"
		and not motion.snapshot().stance_transitioning, "Walking, running and cursor aim allow a smooth return to carry")

	yard.reset_training()
	yard.set_loadout(&"rifle")
	var held := motion.set_trigger(&"near", true)
	yard.tick(1.4, Vector2.ZERO, false)
	_expect(held and motion.get_stance() == &"combat", "Sustained automatic fire keeps the rifle raised")
	motion.set_trigger(&"near", false)
	yard.tick(0.9, Vector2.ZERO, false)
	var swapped: bool = yard.set_loadout(&"tesla")
	var fired := motion.request_shot()
	yard.tick(0.95, Vector2.ZERO, false)
	_expect(swapped and fired and motion.get_stance() == &"combat", "A shot with zero recoil refreshes the timeout")
	var hit := motion.receive_hit(DAMAGE.preset(&"hit_reaction"), Vector2.LEFT)
	yard.tick(1.0, Vector2.ZERO, false)
	_expect(hit and motion.get_stance() == &"combat", "Time spent recovering from damage is excluded")
	yard.tick(0.6, Vector2.ZERO, false)
	_expect(motion.get_stance() == &"relaxed", "The weapon lowers again after recovery and one quiet second")
	yard.free()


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


func _arm_frame(view: Dictionary) -> Array[Vector4]:
	var torso: Vector2 = view.joints.torso
	var down := torso - (view.joints.neck as Vector2)
	var result: Array[Vector4] = []
	for side: StringName in SIDES:
		var shoulder: Vector2 = view.joints[_part_id(side, &"upper_arm")]
		var elbow: Vector2 = view.joints[_part_id(side, &"forearm")]
		var arm: Dictionary = view.hands[side]
		var upper := elbow - shoulder
		var forearm := (arm.wrist as Vector2) - elbow
		var grip := ((arm.grip as Vector2) - torso).rotated(Vector2.DOWN.angle() - down.angle())
		result.append(Vector4(rad_to_deg(down.angle_to(upper)), rad_to_deg(upper.angle_to(forearm)), grip.x, grip.y))
	return result


func _same_leg_paths(current: Dictionary, reference: Dictionary) -> bool:
	for side: StringName in SIDES:
		for joint: StringName in [&"thigh", &"shin", &"foot"]:
			var id := _part_id(side, joint)
			var point: Vector2 = current.joints[id]
			if point.distance_to(reference.joints[id]) > TOLERANCE:
				return false
	for index in current.contacts.size():
		var a: Dictionary = current.contacts[index]
		var b: Dictionary = reference.contacts[index]
		var sole: Vector2 = a.point
		if a.planted != b.planted or sole.distance_to(b.point) > TOLERANCE or absf(a.pitch - b.pitch) > 0.001:
			return false
	return true


func _same_idle_supports(current: Array, reference: Array) -> bool:
	for index in current.size():
		var contact: Dictionary = current[index]
		var sole: Vector2 = contact.support_point
		if not contact.planted or sole.distance_to(reference[index].support_point) > TOLERANCE:
			return false
	return true


func _far_grip_visible(rig: EmberGuard, view: Dictionary) -> bool:
	var torso := rig.get_part(&"torso")
	var wrist: Vector2 = view.hands.far.wrist
	var palm: Vector2 = view.hands.far.palm
	var grip: Vector2 = view.hands.far.grip
	var wrist_outside := not _covered_by_paint(torso, rig.to_global(wrist))
	return wrist_outside and (not _covered_by_paint(torso, rig.to_global(palm))
		or not _covered_by_paint(torso, rig.to_global(grip)))


func _covered_by_paint(sprite: Sprite2D, point: Vector2) -> bool:
	if not _pixels.has(sprite.texture):
		_pixels[sprite.texture] = sprite.texture.get_image()
	var pixels := _pixels[sprite.texture]
	var location := Vector2i((sprite.to_local(point) - sprite.offset).floor())
	return Rect2i(Vector2i.ZERO, pixels.get_size()).has_point(location) and pixels.get_pixelv(location).a > 0.6


func _neutral_wrist(view: Dictionary, side: StringName) -> bool:
	var wrist: Vector2 = view.hands[side].wrist
	var grip: Vector2 = view.hands[side].grip
	var elbow: Vector2 = view.joints[_part_id(side, &"forearm")]
	return absf((wrist - elbow).angle_to(grip - wrist)) < 0.005


func _grip_state(rig: EmberGuard, view: Dictionary = {}) -> Dictionary:
	var hands: Dictionary = rig.diagnostics().hands if view.is_empty() else view.hands
	var result := {}
	for side: StringName in SIDES:
		var marker := rig.get_grip_point(side)
		var hand := marker.get_parent().get_parent() as Bone2D
		var wrist_frame := hand.global_transform.affine_inverse()
		var parts := {}
		for suffix: StringName in GRIP_PAINT:
			var sprite := rig.get_part(_part_id(side, suffix))
			parts[suffix] = [sprite.texture, sprite.offset, wrist_frame * sprite.global_transform, sprite.visible]
		result[side] = {"pose": hands[side].pose, "socket": wrist_frame * marker.global_transform, "parts": parts}
	return result


func _same_grips(initial: Dictionary, current: Dictionary) -> bool:
	for side: StringName in SIDES:
		var before: Dictionary = initial[side]
		var after: Dictionary = current[side]
		if before.pose != after.pose or not _same_transform(before.socket, after.socket):
			return false
		for suffix: StringName in GRIP_PAINT:
			var first: Array = before.parts[suffix]
			var last: Array = after.parts[suffix]
			if first[0] != last[0] or first[3] != last[3]:
				return false
			if first[3] and (first[1] != last[1] or not _same_transform(first[2], last[2])):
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

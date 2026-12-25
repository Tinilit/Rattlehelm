extends SceneTree

const RIG := preload("res://actors/ember_guard/EmberGuard.tscn")
const MAIN := preload("res://game/Main.tscn")
const MOTION := preload("res://actors/ember_guard/guard_motion.gd")
const WALKABLE_AREA := preload("res://actors/ember_guard/guard_walkable_area.gd")
const LOCOMOTION := preload("res://actors/ember_guard/guard_locomotion.gd")
const DAMAGE := preload("res://actors/ember_guard/guard_damage_profile.gd")
const TICK := 1.0 / 120.0
const TOLERANCE := 0.025
const HEADINGS: Array[Vector2] = [
	Vector2.RIGHT, Vector2(1, 1), Vector2.DOWN, Vector2(-1, 1),
	Vector2.LEFT, Vector2(-1, -1), Vector2.UP, Vector2(1, -1),
]
const FEET: Array[StringName] = [&"near_foot", &"far_foot"]
const KNEES: Array[StringName] = [&"near_shin", &"far_shin"]
const LEG_PAINT_ORDER: Array[StringName] = [&"far_thigh", &"far_lower_leg",
	&"pelvis", &"near_thigh", &"near_lower_leg", &"belt"]

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_floor_geometry()
	_check_run_toggle()
	_check_speeds()
	_check_gait_profiles()
	_check_run_body()
	_check_gait_transitions()
	_check_contact_sliding()
	_check_attack_exit()
	_check_reaction_motion()
	print("Ember Guard plane checks: %d passed, %d failed." % [_checks - _failures, _failures])
	quit(1 if _failures > 0 else 0)


func _check_floor_geometry() -> void:
	var area := WALKABLE_AREA.new(Rect2(0, 0, 100, 100), [Rect2(45, 25, 10, 50)], Vector2(10, 10))
	var through := area.move(Vector2(10, 50), Vector2(80, 0))
	var sliding := area.move(Vector2(20, 35), Vector2(60, 40))
	var corner := area.move(Vector2(10, 10), Vector2(-20, -20))
	_expect(through.is_equal_approx(Vector2(35, 50)) and sliding.is_equal_approx(Vector2(35, 75))
		and corner.is_equal_approx(Vector2(10, 10)) and area.contains(through) and area.contains(sliding),
		"Footprint sweeps stop at solids and preserve the unblocked direction", [through, sliding, corner])
	area.set_solid_footprints([])
	_expect(area.move(Vector2(35, 50), Vector2(80, 0)).is_equal_approx(Vector2(90, 50)),
		"Removing a solid restores travel while the perimeter still contains the footprint")


func _caps_lock() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_CAPSLOCK
	key.pressed = true
	root.push_input(key)
	key.echo = true
	root.push_input(key)
	key.echo = false
	key.pressed = false
	root.push_input(key)


func _check_run_toggle() -> void:
	var yard := MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	Input.action_press(&"yard_up")
	yard._physics_process(0.15)
	_expect(yard.motion.snapshot().state == &"run", "Movement defaults to running")
	_caps_lock()
	yard._physics_process(0.15)
	_expect(yard.motion.snapshot().state == &"walk", "Caps Lock toggles to walking once across repeat and release")
	_caps_lock()
	yard._physics_process(0.15)
	_expect(yard.motion.snapshot().state == &"run", "A second Caps Lock press restores running")
	yard.reset_training()
	yard.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	yard.set_debug_panel_visible(true, true)
	_caps_lock()
	yard.set_debug_panel_visible(false)
	Input.action_press(&"yard_up")
	var jump := InputEventAction.new()
	jump.action = &"yard_jump"
	jump.pressed = true
	root.push_input(jump)
	jump.pressed = false
	root.push_input(jump)
	yard._physics_process(0.25)
	_expect(absf(yard.motion.snapshot().air_plane_velocity.y) > LOCOMOTION.WALK_SPEED,
		"The run toggle survives a focus change, ignores menu input and powers takeoff from rest")
	yard.reset_training()
	_caps_lock()
	Input.action_press(&"yard_run")
	yard._physics_process(0.15)
	var held: bool = yard.motion.snapshot().state == &"run"
	Input.action_release(&"yard_run")
	yard._physics_process(0.15)
	Input.action_release(&"yard_up")
	_expect(held and yard.motion.snapshot().state == &"walk",
		"After toggling off, holding RB runs only until release")
	yard.free()


func _check_speeds() -> void:
	var area := _open_floor()
	var speeds: Array[float] = []
	for running: bool in [false, true]:
		for input: Vector2 in [Vector2.RIGHT, Vector2.DOWN, Vector2(1.0, 1.0)]:
			var rig := _actor(Vector2(100, 100))
			var motion := MOTION.new(rig)
			_advance(motion, 36, input, running, area)
			var start := rig.position
			_advance(motion, 120, input, running, area)
			speeds.append(_ground_distance(rig.position - start))
			rig.free()
	var result := true
	for index in speeds.size():
		result = result and absf(speeds[index] - LOCOMOTION.speed(index >= 3)) <= TOLERANCE
	_expect(result, "Vertical, horizontal and diagonal inputs converge on the same walk and run speed", speeds)


func _check_gait_profiles() -> void:
	for stance: StringName in [&"combat", &"relaxed"]:
		for running: bool in [false, true]:
			var measurements: Array[Dictionary] = []
			for heading: Vector2 in HEADINGS:
				measurements.append(_measure_gait(running, heading, stance))
			var expected := "Run" if running else "Walk"
			var lateral: float = measurements[0].stride
			var continuous := true
			var supported := true
			for row: Dictionary in measurements:
				continuous = (continuous and row.heading and row.knee_impulse < (4.8 if running else 6.0)
					and row.pelvis_step < 2.75 and row.flight_beats == (2 if running else 0))
				supported = (supported and row.stride >= lateral * 0.70 and row.rail_error < TOLERANCE
					and row.contact_error < TOLERANCE)
			_expect(continuous, "%s %s keeps heading, phase, flight and joint velocity across all eight directions" % [stance, expected],
				measurements)
			_expect(supported and measurements[0].world_drift < TOLERANCE and measurements[4].world_drift < TOLERANCE,
				"%s %s reads sideways in depth and keeps both painted contacts on their floor rails" % [stance, expected],
				measurements)


func _measure_gait(running: bool, input: Vector2, stance: StringName) -> Dictionary:
	var area := _open_floor()
	var rig := _actor(Vector2(200, 200))
	var motion := MOTION.new(rig, stance)
	motion.reset(-1)
	_advance(motion, 65, input, running, area)
	var heading := input.normalized()
	var stride_direction := Vector2(lerpf(MOTION.DEPTH_STRIDE_WIDTH, 1.0, absf(heading.x)),
		heading.y * MOTION.DEPTH_STRIDE_TRAVEL)
	var expected_facing := -1 if is_zero_approx(heading.x) else int(signf(heading.x))
	var expected_state := &"run" if running else &"walk"
	var last := rig.diagnostics()
	var last_knee_velocity := [Vector2.ZERO, Vector2.ZERO]
	var range_x := [Vector2(INF, -INF), Vector2(INF, -INF)]
	var result := {"input": input, "heading": true, "flight_beats": 0, "rail_error": 0.0,
		"world_drift": 0.0, "contact_error": 0.0, "knee_impulse": 0.0, "pelvis_step": 0.0, "stride": 0.0}
	var duration := LOCOMOTION.duration(running)
	var frames := ceili(duration / TICK)
	for frame in frames:
		var origin := rig.position
		var previous_phase: float = motion.snapshot().phase
		motion.advance_2d(TICK, input, running, area)
		var current := rig.diagnostics()
		var snapshot := motion.snapshot()
		var world_delta := rig.position - origin
		var distance := _ground_distance(world_delta)
		var progress: float = fposmod(snapshot.phase - previous_phase, 1.0)
		result.heading = (result.heading and snapshot.state == expected_state and snapshot.facing == expected_facing
			and absf(progress - distance / (LOCOMOTION.speed(running) * duration)) < 0.0001)
		if ((last.contacts[0].planted or last.contacts[1].planted)
				and not current.contacts[0].planted and not current.contacts[1].planted):
			result.flight_beats += 1
		result.pelvis_step = maxf(result.pelvis_step,
			(current.joints.pelvis as Vector2).distance_to(last.joints.pelvis))
		for side in FEET.size():
			var knee_delta: Vector2 = current.joints[KNEES[side]] - last.joints[KNEES[side]]
			if frame > 0:
				result.knee_impulse = maxf(result.knee_impulse, knee_delta.distance_to(last_knee_velocity[side]))
			last_knee_velocity[side] = knee_delta
			var contact: Dictionary = current.contacts[side]
			if not contact.planted:
				continue
			var sole: Vector2 = contact.support_point
			var old_range: Vector2 = range_x[side]
			range_x[side] = Vector2(minf(old_range.x, sole.x), maxf(old_range.y, sole.x))
			result.rail_error = maxf(result.rail_error, absf(sole.y - contact.floor_y))
			if last.contacts[side].planted:
				var delta: Vector2 = sole - last.contacts[side].support_point
				result.contact_error = maxf(result.contact_error, (delta + stride_direction * distance).length())
				result.world_drift = maxf(result.world_drift,
					(delta * Vector2(expected_facing, 1.0) + world_delta).length())
		last = current
	result.stride = minf(range_x[0].y - range_x[0].x, range_x[1].y - range_x[1].x)
	rig.free()
	return result


func _check_run_body() -> void:
	for stance: StringName in [&"combat", &"relaxed"]:
		var profiles: Array[Dictionary] = []
		for heading: Vector2 in HEADINGS:
			profiles.append(_measure_run_body(heading, stance))
		var stable := true
		var ordered := true
		for result: Dictionary in profiles:
			stable = (stable and result.turns == 4 and result.pelvis_span < 3.30
				and result.head_span < 3.55 and result.head_turn < deg_to_rad(1.0)
				and result.speed_impulse < 75.0 and result.paint_error < TOLERANCE)
			ordered = ordered and result.legs_ordered
		_expect(stable, "%s Run has two fitted body waves and a steady head in every heading" % stance, profiles)
		_expect(ordered, "%s Run preserves anatomical leg, pelvis and belt paint order in every heading" % stance)


func _measure_run_body(heading: Vector2, stance: StringName) -> Dictionary:
	var area := _open_floor()
	var rig := _actor(Vector2(200, 200))
	var motion := MOTION.new(rig, stance)
	_advance(motion, 75, heading, true, area)
	var cycle_frames := 64
	var step := LOCOMOTION.RUN_DURATION / cycle_frames
	var pelvis_height: Array[float] = []
	var head_height: Array[float] = []
	var head_turn: Array[float] = []
	var initial_turn := rig.get_part(&"head").global_transform.x.angle()
	var paint_error := 0.0
	var legs_ordered := true
	for frame in cycle_frames:
		motion.advance_2d(step, heading, true, area)
		var view := rig.diagnostics()
		var head: Vector2 = view.joints.head
		var paint := rig.get_part(&"head").global_transform
		pelvis_height.append(view.joints.pelvis.y)
		head_height.append(head.y)
		head_turn.append(angle_difference(initial_turn, paint.x.angle()))
		paint_error = maxf(paint_error, paint.origin.distance_to(rig.to_global(head)))
		legs_ordered = legs_ordered and _legs_are_ordered(rig)
	var turns := 0
	var last_sign := 0.0
	var first_sign := 0.0
	var speed_impulse := 0.0
	for frame in cycle_frames:
		var previous := posmod(frame - 1, cycle_frames)
		var following := (frame + 1) % cycle_frames
		var slope := pelvis_height[frame] - pelvis_height[previous]
		if absf(slope) > 0.0002:
			var next_sign := signf(slope)
			if is_zero_approx(first_sign):
				first_sign = next_sign
			elif next_sign != last_sign:
				turns += 1
			last_sign = next_sign
		speed_impulse = maxf(speed_impulse,
			absf(pelvis_height[following] - 2.0 * pelvis_height[frame] + pelvis_height[previous]) / step)
	turns += int(last_sign != first_sign)
	rig.free()
	return {"heading": heading, "turns": turns, "pelvis_span": pelvis_height.max() - pelvis_height.min(),
		"head_span": head_height.max() - head_height.min(), "head_turn": head_turn.max() - head_turn.min(),
		"speed_impulse": speed_impulse, "paint_error": paint_error, "legs_ordered": legs_ordered}


func _legs_are_ordered(rig: EmberGuard) -> bool:
	var previous := -1
	for id: StringName in LEG_PAINT_ORDER:
		var part := rig.get_painted_part(id)
		if part == null or not part.is_visible_in_tree() or part.get_index() <= previous:
			return false
		previous = part.get_index()
	return true


func _check_gait_transitions() -> void:
	var area := _open_floor()
	for stance: StringName in [&"combat", &"relaxed"]:
		var rig := _actor(Vector2(200, 200))
		var motion := MOTION.new(rig, stance)
		_advance(motion, 60, Vector2.RIGHT, true, area)
		var phase_error := 0.0
		var largest_step := 0.0
		var facing_ok := true
		for input: Vector2 in [Vector2.LEFT, Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2(-1, -1)]:
			var facing: int = motion.snapshot().facing
			for index in 11:
				var pose := rig.diagnostics()
				var origin := rig.position
				var phase: float = motion.snapshot().phase
				motion.advance_2d(TICK, input, true, area)
				var result := motion.snapshot()
				var travel := _ground_distance(rig.position - origin)
				var progress: float = fposmod(result.phase - phase, 1.0)
				phase_error = maxf(phase_error,
					absf(progress - travel / (LOCOMOTION.RUN_SPEED * LOCOMOTION.RUN_DURATION)))
				largest_step = maxf(largest_step, _greatest_joint_step(pose, rig.diagnostics()))
				facing_ok = facing_ok and result.facing == (facing if is_zero_approx(input.x) else int(signf(input.x)))
		_expect(facing_ok and phase_error < 0.0001 and largest_step < 9.0,
			"%s steering and reversals retain the gait clock and keep depth-only facing" % stance, [phase_error, largest_step])
		largest_step = 0.0
		for stage: Array in [[Vector2.UP, false], [Vector2.ONE, true], [Vector2.ZERO, false], [Vector2.LEFT, false]]:
			for index in 26:
				var pose := rig.diagnostics()
				motion.advance_2d(TICK, stage[0], stage[1], area)
				largest_step = maxf(largest_step, _greatest_joint_step(pose, rig.diagnostics()))
		_expect(largest_step < 10.0 and motion.snapshot().state == &"walk",
			"%s starts, stops and changes gait without a foot or knee snap" % stance, largest_step)
		rig.free()


func _greatest_joint_step(previous: Dictionary, current: Dictionary) -> float:
	var largest := (current.joints.pelvis as Vector2).distance_to(previous.joints.pelvis)
	for joint: StringName in FEET + KNEES:
		largest = maxf(largest, (current.joints[joint] as Vector2).distance_to(previous.joints[joint]))
	return largest


func _check_contact_sliding() -> void:
	var area := WALKABLE_AREA.new(Rect2(0, 0, 100, 100), [Rect2(45, 25, 10, 50)], Vector2(10, 10))
	var rig := _actor(Vector2(20, 35))
	var motion := MOTION.new(rig)
	var phase_error := 0.0
	for index in 110:
		var before := rig.position
		var prior := motion.snapshot()
		motion.advance_2d(TICK, Vector2.ONE, false, area)
		var current := motion.snapshot()
		if prior.state == &"walk" and current.state == &"walk":
			var actual_phase := fposmod(current.phase - prior.phase, 1.0)
			var expected_phase := _ground_distance(rig.position - before) / (LOCOMOTION.WALK_SPEED * LOCOMOTION.WALK_DURATION)
			phase_error = maxf(phase_error, absf(actual_phase - expected_phase))
	_expect(absf(rig.position.x - 35.0) <= TOLERANCE and rig.position.y > 60.0 and phase_error < 0.0001,
		"The actor slides along a stand and advances its gait only over the traveled distance", [rig.position, phase_error])
	_advance(motion, 140, Vector2.DOWN, true, area)
	_expect(absf(rig.position.y - 90.0) <= TOLERANCE and motion.snapshot().state == &"idle" and area.contains(rig.position),
		"Running into the front edge stops movement and stride", [rig.position, motion.snapshot().state])
	rig.free()


func _check_attack_exit() -> void:
	var area := _open_floor()
	var rig := _actor(Vector2(100, 100))
	var motion := MOTION.new(rig)
	motion.reset(-1)
	var started := motion.request_attack(&"horizontal", &"near")
	_advance(motion, 8, Vector2.UP, false, area)
	var locked: bool = motion.snapshot().state == &"attack" and rig.position.is_equal_approx(Vector2(100, 100))
	_advance(motion, 100, Vector2.UP, false, area)
	_expect(started and locked and motion.snapshot().state == &"walk" and motion.snapshot().facing == -1
		and absf(rig.position.x - 100.0) <= TOLERANCE and rig.position.y < 88.0,
		"Attack recovery resumes held depth-only input without turning the actor", [rig.position, motion.snapshot().state])
	rig.free()


func _check_reaction_motion() -> void:
	var area := WALKABLE_AREA.new(Rect2(0, 0, 160, 200), [], Vector2(14, 7))
	var rig := _actor(Vector2(140, 185))
	var motion := MOTION.new(rig)
	motion.reset(-1)
	var impacts: Array[Vector2] = []
	motion.ground_impact.connect(func(point: Vector2, _fatal: bool) -> void: impacts.append(point))
	var hit := motion.receive_hit(DAMAGE.preset(&"knockdown"), Vector2.ONE)
	var tallest := 0.0
	var lift_error := 0.0
	var inside := true
	for index in 270:
		motion.advance_2d(TICK, Vector2.ZERO, false, area)
		var state := motion.snapshot()
		var lift: float = state.visual_height
		tallest = maxf(tallest, lift)
		lift_error = maxf(lift_error, absf(lift - float(rig.diagnostics().visual_lift)))
		inside = inside and area.contains(rig.position) and state.facing == -1
	_expect(hit and inside and tallest > 16.0 and lift_error <= TOLERANCE
		and rig.position.distance_to(Vector2(146, 193)) <= TOLERANCE and impacts.size() == 1
		and absf(impacts[0].y - rig.global_position.y) <= TOLERANCE and motion.snapshot().state == &"idle",
		"Diagonal knockback stops at both walls, lands at the ground root and keeps height separate", [rig.position, tallest, impacts])
	rig.free()


func _open_floor() -> WALKABLE_AREA:
	return WALKABLE_AREA.new(Rect2(-1000, -1000, 2000, 2000))


func _ground_distance(projected_displacement: Vector2) -> float:
	return (projected_displacement / MOTION.GROUND_PROJECTION).length()


func _actor(point: Vector2) -> EmberGuard:
	var rig := RIG.instantiate() as EmberGuard
	rig.position = point
	root.add_child(rig)
	return rig


func _advance(motion: MOTION, ticks: int, input: Vector2, running: bool, area: WALKABLE_AREA) -> void:
	for index in ticks:
		motion.advance_2d(TICK, input, running, area)


func _expect(condition: bool, label: String, details: Variant = null) -> void:
	_checks += 1
	if condition:
		print("PASS ", label)
	else:
		_failures += 1
		push_error("FAIL %s%s" % [label, " · %s" % str(details) if details != null else ""])

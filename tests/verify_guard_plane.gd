extends SceneTree

const RIG := preload("res://actors/ember_guard/EmberGuard.tscn")
const MOTION := preload("res://actors/ember_guard/guard_motion.gd")
const WALKABLE_AREA := preload("res://actors/ember_guard/guard_walkable_area.gd")
const LOCOMOTION := preload("res://actors/ember_guard/guard_locomotion.gd")
const DAMAGE := preload("res://actors/ember_guard/guard_damage_profile.gd")
const TICK := 1.0 / 120.0
const TOLERANCE := 0.025

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_floor_geometry()
	_check_speeds()
	_check_gait(false, Vector2.DOWN)
	_check_gait(true, Vector2.UP)
	_check_gait(true, Vector2(-1.0, -1.0))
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


func _check_gait(running: bool, input: Vector2) -> void:
	var area := _open_floor()
	var rig := _actor(Vector2(200, 200))
	var motion := MOTION.new(rig)
	motion.reset(-1)
	_advance(motion, 45, input, running, area)
	var anchors: Dictionary[StringName, Vector2] = {}
	var supported: Dictionary[StringName, bool] = {}
	var anchor_error := 0.0
	var rail_error := 0.0
	var phase_error := 0.0
	var pelvis_step := 0.0
	var pelvis: Vector2 = rig.diagnostics().joints.pelvis
	var expected_state := &"run" if running else &"walk"
	var steady := true
	for index in 155:
		var before := rig.position
		var before_phase: float = motion.snapshot().phase
		motion.advance_2d(TICK, input, running, area)
		var current := motion.snapshot()
		var distance := _ground_distance(rig.position - before)
		var phase: float = fposmod(current.phase - before_phase, 1.0)
		var expected := distance / (LOCOMOTION.speed(running) * LOCOMOTION.duration(running))
		phase_error = maxf(phase_error, absf(phase - expected))
		steady = steady and current.state == expected_state and current.facing == -1
		var pose := rig.diagnostics()
		var next_pelvis: Vector2 = pose.joints.pelvis
		pelvis_step = maxf(pelvis_step, absf(next_pelvis.y - pelvis.y))
		pelvis = next_pelvis
		for contact: Dictionary in pose.contacts:
			var side: StringName = contact.side
			if not contact.planted:
				anchors.erase(side)
				continue
			var sole: Vector2 = contact.support_point
			var world_sole := rig.to_global(sole)
			if not anchors.has(side):
				anchors[side] = world_sole
			supported[side] = true
			anchor_error = maxf(anchor_error, world_sole.distance_to(anchors[side]))
			rail_error = maxf(rail_error, absf(sole.y - contact.floor_y))
	_expect(steady and phase_error < 0.0001, "%s retains its facing and derives phase from actual plane travel" % expected_state,
		[input, phase_error, motion.snapshot()])
	_expect(supported.size() == 2 and anchor_error <= TOLERANCE and rail_error <= TOLERANCE,
		"Both painted supports stay fixed in world X and Y while %s moves in depth" % expected_state,
		[input, anchor_error, rail_error])
	_expect(pelvis_step < 2.75, "%s has no pelvis snap as a depth contact begins or ends" % expected_state,
		[input, pelvis_step])
	rig.free()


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

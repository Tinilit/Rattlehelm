extends SceneTree

const GUARD := preload("res://actors/ember_guard/EmberGuard.tscn")
const YARD := preload("res://game/Main.tscn")
const MOTION := preload("res://actors/ember_guard/guard_motion.gd")
const AREA := preload("res://actors/ember_guard/guard_walkable_area.gd")
const DAMAGE := preload("res://actors/ember_guard/guard_damage_profile.gd")
const COMBAT := preload("res://game/combat_contact.gd")
const SWEEP := preload("res://game/blade_sweep.gd")
const TICK := 1.0 / 120.0
const TOLERANCE := 0.035
const STAGES: Array[StringName] = [&"preparation", &"takeoff", &"rise", &"apex", &"fall", &"landing"]
const DIRECTIONS: Array[Vector2] = [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN,
	Vector2(1, -1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_standing()
	_check_double_jump()
	_check_directions(false)
	_check_directions(true)
	_check_steering()
	_check_wall()
	_check_lifted_contact()
	_check_airborne_hit(&"hit_reaction", false, &"rise")
	_check_airborne_hit(&"knockdown", false, &"fall")
	_check_airborne_hit(&"hit_reaction", true, &"apex")
	_check_reset()
	_check_training_yard()
	for facing in [1, -1]:
		_check_rifle_jump(facing)
	print("Ember Guard jump checks: %d passed, %d failed." % [_checks - _failures, _failures])
	quit(1 if _failures else 0)


func _check_standing() -> void:
	var fixture := _actor(&"relaxed")
	var rig: EmberGuard = fixture.rig
	var motion: MOTION = fixture.motion
	var area: AREA = fixture.area
	var shadow := rig.get_node("GroundShadow") as Node2D
	var ground_origin := rig.position
	var initial_shadow := shadow.position
	var stand := rig.diagnostics()
	var start_pelvis: Vector2 = stand.joints.pelvis
	var grip_fit := _weapon_fits(rig)
	var jumped := motion.request_jump()
	var landed: Array[Vector2] = []
	var landing_listener := func(point: Vector2) -> void: landed.append(point)
	motion.jump_landed.connect(landing_listener)
	var stages: Array[StringName] = []
	var peak := 0.0
	var crouch := 0.0
	var apex_knees := Vector2.ZERO
	var apex_plants := Vector2.ZERO
	var both_planted := true
	var feet_clear := true
	var controls_blocked := true
	var root_stays := true
	for tick in 130:
		var snapshot := motion.snapshot()
		if not motion.is_jumping():
			break
		var phase: StringName = snapshot.jump_phase
		if not stages.has(phase):
			stages.append(phase)
		var view := rig.diagnostics()
		var pelvis: Vector2 = view.joints.pelvis
		peak = maxf(peak, snapshot.visual_height)
		controls_blocked = controls_blocked and not motion.toggle_stance()
		if phase in [&"preparation", &"landing"]:
			controls_blocked = controls_blocked and not motion.request_attack() and not motion.request_jump()
		root_stays = root_stays and rig.position.is_equal_approx(ground_origin) and shadow.position == initial_shadow \
			and absf(view.visual_lift - snapshot.visual_height) < TOLERANCE
		grip_fit = grip_fit and _weapon_fits(rig)
		if phase == &"preparation":
			crouch = maxf(crouch, pelvis.y - start_pelvis.y)
			both_planted = both_planted and _planted_feet(view.contacts)
		elif phase == &"landing":
			both_planted = both_planted and _planted_feet(view.contacts)
		elif snapshot.visual_height > 3.0:
			for contact: Dictionary in view.contacts:
				var sole: Vector2 = contact.support_point
				feet_clear = feet_clear and not contact.planted and sole.y < contact.floor_y - 1.0
			if phase == &"apex" and absf(snapshot.vertical_speed) < 6.0:
				apex_knees = Vector2(view.knees.near, view.knees.far)
				var near_sole: Vector2 = view.contacts[0].point
				var far_sole: Vector2 = view.contacts[1].point
				apex_plants = Vector2(minf(near_sole.y, far_sole.y) - pelvis.y, absf(near_sole.x - far_sole.x))
		motion.advance_2d(TICK, Vector2.ZERO, false, area)
	var final := motion.snapshot()
	_expect(jumped and stages == STAGES and final.state == &"idle" and final.visual_height == 0.0
		and landed.size() == 1 and landed[0].distance_to(rig.global_position) < TOLERANCE,
		"The standing jump executes all six stages and lands at its own ground position once", [stages, landed, final.state])
	_expect(root_stays and peak > 35.0 and peak < 55.0 and crouch > 3.0
		and apex_knees.x > 54.0 and apex_knees.x < 78.0 and apex_knees.y > 38.0 and apex_knees.y < 59.0
		and apex_plants.x > 29.0 and apex_plants.y > 13.0,
		"Elevation lifts only the skeleton, with grounded preparation and a clear asymmetric tuck",
		[peak, crouch, apex_knees, apex_plants, root_stays])
	_expect(controls_blocked and both_planted and feet_clear and grip_fit and final.stance == &"relaxed",
		"Soles leave their locks during flight, land flat, and preserve the rigid grips and stance", [both_planted, feet_clear, grip_fit])
	motion.jump_landed.disconnect(landing_listener)
	rig.free()


func _check_double_jump() -> void:
	for time: float in [0.19, 0.38, 0.61]:
		var fixture := _actor()
		var rig: EmberGuard = fixture.rig
		var motion: MOTION = fixture.motion
		var area: AREA = fixture.area
		var landings: Array[Vector2] = []
		var listener := func(point: Vector2) -> void: landings.append(point)
		motion.jump_landed.connect(listener)
		motion.request_jump(Vector2.RIGHT, true)
		motion.advance_2d(time, Vector2.RIGHT, true, area)
		var before := motion.snapshot()
		var feet: Array = rig.diagnostics().contacts
		var launched := motion.request_jump(Vector2.LEFT, true)
		var after := motion.snapshot()
		var blocked := not motion.request_jump()
		motion.advance_2d(TICK, Vector2.LEFT, true, area)
		var next_feet: Array = rig.diagnostics().contacts
		var continuous := true
		for index in feet.size():
			var previous: Vector2 = feet[index].point
			continuous = continuous and previous.distance_to(next_feet[index].point) < 5.0 and not next_feet[index].planted
		_expect(launched and before.jump_count == 1 and before.can_double_jump and after.jump_count == 2
			and not after.can_double_jump and blocked and continuous and before.visual_height == after.visual_height
			and before.ground_position == after.ground_position and after.vertical_speed == MOTION.DOUBLE_JUMP_IMPULSE
			and after.air_plane_velocity.x < 0 and after.facing == before.facing,
			"Second jump from %s redirects immediately from the current pose without a third launch" % before.jump_phase)
		var ascent := MOTION.DOUBLE_JUMP_IMPULSE / MOTION.DOUBLE_JUMP_GRAVITY
		motion.advance_2d(ascent - TICK, Vector2.LEFT, true, area)
		var apex := motion.snapshot()
		var expected := 0.5 * ascent * MOTION.DOUBLE_JUMP_IMPULSE
		_expect(apex.jump_phase == &"apex" and absf(apex.visual_height - before.visual_height - expected) < TOLERANCE
			and rig.diagnostics().knees.near > 70.0 and _weapon_fits(rig) and not motion.request_jump(),
			"Second impulse adds its full rise and tucks the legs while keeping both grips")
		motion.advance_2d(0.67, Vector2.ZERO, false, area)
		_expect(motion.snapshot().jump_count == 0 and landings.size() == 1
			and _planted_feet(rig.diagnostics().contacts) and motion.request_jump(),
			"A double jump lands once and restores the next jump")
		motion.jump_landed.disconnect(listener)
		rig.free()


func _check_directions(running: bool) -> void:
	for move in DIRECTIONS:
		var fixture := _actor(&"combat")
		var rig: EmberGuard = fixture.rig
		var motion: MOTION = fixture.motion
		var area: AREA = fixture.area
		motion.reset(-1)
		motion.advance_2d(0.34, move, running, area)
		var facing: int = motion.snapshot().facing
		var start := rig.position
		var accepted := motion.request_jump(move, running)
		var directional := true
		var traveled := Vector2.ZERO
		for tick in 126:
			motion.advance_2d(TICK, move, running, area)
			var snapshot := motion.snapshot()
			directional = directional and snapshot.facing == facing
			if snapshot.jump_phase == &"landing":
				traveled = (rig.position - start) / MOTION.GROUND_PROJECTION
			if not motion.is_jumping():
				break
		motion.advance_2d(TICK, move, running, area)
		var expected := &"run" if running else &"walk"
		var distance := traveled.length()
		_expect(accepted and directional and distance > (85.0 if running else 33.0)
			and traveled.normalized().dot(move.normalized()) > 0.999
			and motion.snapshot().state == expected and motion.snapshot().visual_height == 0.0,
			"A %s jump preserves its floor direction and resumes moving %s" % [expected, move], [traveled, facing, motion.snapshot().state])
		rig.free()


func _check_steering() -> void:
	var fixture := _actor()
	var rig: EmberGuard = fixture.rig
	var motion: MOTION = fixture.motion
	var area: AREA = fixture.area
	motion.reset(-1)
	var start := rig.position
	motion.request_jump()
	motion.advance_2d(MOTION.JUMP_PREPARATION + 0.024, Vector2.ZERO, false, area)
	motion.advance_2d(0.46, Vector2.RIGHT, false, area)
	var traveled := rig.position - start
	var controlled := motion.snapshot()
	_expect(traveled.x > 7.0 and traveled.x < 22.0 and is_zero_approx(traveled.y)
		and controlled.facing == -1 and controlled.jump_phase == &"fall",
		"A standing jump allows limited air steering without changing the takeoff facing", traveled)
	rig.free()


func _check_wall() -> void:
	var fixture := _actor()
	var rig: EmberGuard = fixture.rig
	var motion: MOTION = fixture.motion
	var area := AREA.new(Rect2(125.0, 120.0, 120.0, 190.0), [], Vector2(14.0, 7.0))
	rig.position = Vector2(225.0, 190.0)
	motion.request_jump(Vector2(1.0, 1.0), true)
	var stayed_in_room := true
	var sliding := false
	for tick in 173:
		if tick == 41:
			_expect(motion.request_jump(Vector2(1, 1), true), "A wall does not prevent the second jump")
		var before := rig.position
		motion.advance_2d(TICK, Vector2(1.0, 1.0), true, area)
		stayed_in_room = stayed_in_room and area.contains(rig.position)
		if motion.is_jumping() and is_equal_approx(rig.position.x, 231.0) and rig.position.y > before.y:
			sliding = true
	_expect(stayed_in_room and sliding and not motion.is_jumping(),
		"Air travel respects the ordinary room footprint and slides along walls", rig.position)
	rig.free()


func _check_lifted_contact() -> void:
	var fixture := _actor()
	var attacker := _actor()
	var rig: EmberGuard = fixture.rig
	var source: EmberGuard = attacker.rig
	var motion: MOTION = fixture.motion
	var area: AREA = fixture.area
	source.position -= Vector2(44.0, 0.0)
	var floor_edge := -INF
	for outline: PackedVector2Array in SWEEP.guard_outlines(rig):
		for point: Vector2 in outline:
			floor_edge = maxf(floor_edge, point.y)
	var aimed_low := PackedVector2Array([Vector2(rig.position.x - 45.0, floor_edge - 1.0),
		Vector2(rig.position.x + 45.0, floor_edge - 1.0)])
	var hits_standing := COMBAT.guard_contact(source, rig, aimed_low, aimed_low).is_finite()
	motion.request_jump()
	motion.advance_2d(0.38, Vector2.ZERO, false, area)
	var torso := rig.get_part(&"torso")
	var middle := torso.to_global(torso.get_rect().get_center())
	var aimed_high := PackedVector2Array([middle - Vector2(35.0, 0.0), middle + Vector2(35.0, 0.0)])
	var misses_low := not COMBAT.guard_contact(source, rig, aimed_low, aimed_low).is_finite()
	var hits_airborne := COMBAT.guard_contact(source, rig, aimed_high, aimed_high).is_finite()
	var damage_result := COMBAT.apply_hit(motion, 100, &"hit_reaction", Vector2.RIGHT) if hits_airborne else {}
	_expect(hits_standing and misses_low and hits_airborne and not damage_result.is_empty()
		and motion.snapshot().state == &"airborne_knockback",
		"The shared blade sweep follows the lifted painted hurt regions while the lane stays grounded")
	source.free()
	rig.free()


func _check_airborne_hit(reaction: StringName, fatal: bool, at: StringName) -> void:
	var fixture := _actor()
	var rig: EmberGuard = fixture.rig
	var motion: MOTION = fixture.motion
	var area: AREA = fixture.area
	var jumps: Array[Vector2] = []
	var impacts: Array[Vector2] = []
	var on_jump_land := func(point: Vector2) -> void: jumps.append(point)
	var on_impact := func(point: Vector2, _fatal: bool) -> void: impacts.append(point)
	motion.jump_landed.connect(on_jump_land)
	motion.ground_impact.connect(on_impact)
	motion.request_jump(Vector2.RIGHT, false)
	if fatal:
		motion.advance_2d(0.38, Vector2.RIGHT, false, area)
		_expect(motion.request_jump(), "The second jump starts before the lethal airborne hit")
	for sample in 110:
		if motion.snapshot().jump_phase == at:
			break
		motion.advance_2d(TICK, Vector2.RIGHT, false, area)
	var before := motion.snapshot()
	var before_ground := rig.position
	var accepted := motion.receive_hit(DAMAGE.preset(reaction), Vector2.LEFT, fatal)
	var after := motion.snapshot()
	var held_height: bool = absf(before.visual_height - after.visual_height) < TOLERANCE
	var held_speed: bool = absf(before.vertical_speed - after.vertical_speed) < TOLERANCE
	var held_root := before_ground.is_equal_approx(rig.position)
	for sample in 340:
		motion.advance_2d(TICK, Vector2.ZERO, false, area)
		if motion.snapshot().state in [&"idle", &"dead"]:
			break
	_expect(before.jump_phase == at and accepted and held_height and held_speed and held_root and not motion.is_jumping()
		and after.state == (&"dying" if fatal else &"airborne_knockback") and after.jump_count == 0
		and motion.snapshot().state == (&"dead" if fatal else &"idle")
		and jumps.is_empty() and impacts.size() == 1 and motion.snapshot().visual_height == 0.0,
		"%s at %s inherits air height and velocity and completes exactly one damage landing" % ["Fatal hit" if fatal else reaction, at],
		[held_height, held_speed, after.state, motion.snapshot().state, jumps, impacts])
	motion.jump_landed.disconnect(on_jump_land)
	motion.ground_impact.disconnect(on_impact)
	rig.free()


func _check_reset() -> void:
	var fixture := _actor()
	var rig: EmberGuard = fixture.rig
	var motion: MOTION = fixture.motion
	var area: AREA = fixture.area
	motion.request_jump(Vector2.RIGHT, true)
	motion.advance_2d(0.31, Vector2.RIGHT, true, area)
	motion.request_jump()
	var position := rig.position
	motion.reset()
	var state := motion.snapshot()
	_expect(state.visual_height == 0.0 and state.jump_phase == &"" and state.state == &"idle" and state.jump_count == 0
		and position.is_equal_approx(rig.position) and motion.request_jump(),
		"Reset clears an unfinished jump while preserving its world floor position")
	rig.free()


func _check_training_yard() -> void:
	var yard := YARD.instantiate() as Node2D
	root.add_child(yard)
	yard.set_physics_process(false)
	var rig: EmberGuard = yard.get(&"guard")
	var motion: MOTION = yard.get(&"motion")
	var shadow := rig.get_node("GroundShadow") as Node2D
	var parent := rig.get_parent() as Node2D
	var position := rig.position
	var grounded_shadow := shadow.global_position
	var order := rig.get_index()
	var depth := rig.z_index
	var key := InputEventKey.new()
	key.physical_keycode = KEY_SPACE
	key.keycode = KEY_SPACE
	key.pressed = true
	yard.call(&"_unhandled_input", key)
	var accepted: bool = motion.snapshot().jump_phase == &"preparation"
	yard.call(&"tick", 0.38, Vector2.ZERO, false)
	var air := motion.snapshot()
	_expect(accepted and not key.is_action_pressed(&"yard_attack") and air.jump_phase == &"apex"
		and air.visual_height > 35.0 and rig.position.is_equal_approx(position)
		and shadow.visible and shadow.global_position.is_equal_approx(grounded_shadow)
		and parent.y_sort_enabled and rig.get_index() == order and rig.z_index == depth,
		"Space jumps in the Training Yard while ground shadow and sort root keep their depth", air.jump_phase)
	key.echo = true
	yard.call(&"_unhandled_input", key)
	var ignored_echo: bool = motion.snapshot().can_double_jump
	key.echo = false
	yard.call(&"_unhandled_input", key)
	yard.call(&"tick", MOTION.DOUBLE_JUMP_IMPULSE / MOTION.DOUBLE_JUMP_GRAVITY, Vector2.ZERO, false)
	yard.call(&"_unhandled_input", key)
	var peak := motion.snapshot()
	_expect(ignored_echo and peak.jump_count == 2 and peak.jump_phase == &"apex" and peak.visual_height > 110.0
		and shadow.global_position.is_equal_approx(grounded_shadow), "Only a new Space press triggers the second jump")
	yard.free()


func _planted_feet(contacts: Array) -> bool:
	for contact: Dictionary in contacts:
		var sole: Vector2 = contact.support_point
		if not contact.planted or absf(sole.y - contact.floor_y) > TOLERANCE:
			return false
	return contacts.size() == 2


func _check_rifle_jump(facing: int) -> void:
	var yard := YARD.instantiate() as Node2D
	root.add_child(yard)
	yard.set_physics_process(false)
	var rig: EmberGuard = yard.guard
	var motion: MOTION = yard.motion
	motion.reset(facing)
	var ready: bool = yard.set_loadout(&"rifle") and rig.two_handed_item() == &"rifle" and motion.get_stance() == &"relaxed"
	var lifted: bool = ready and yard.request_jump()
	yard.tick(0.38, Vector2.ZERO, false)
	var apex := rig.diagnostics()
	yard.tick(0.55, Vector2.ZERO, false)
	_expect(lifted and apex.visual_lift > 40.0 and not motion.is_jumping() and _planted_feet(rig.diagnostics().contacts)
		and motion.get_stance() == &"relaxed", "The rifle jumps and lands in relaxed carry facing %d" % facing)

	var shots: Array[Vector2] = []
	var on_round := func(_kind: StringName, point: Vector2, _dir: int, _remaining: float) -> void:
		shots.append(Vector2(motion.snapshot().visual_height, point.distance_to(rig.pistol_origin())))
	motion.spell_released.connect(on_round)
	rig.position = Vector2(605, 557)
	var axis := Vector2(facing, 0)
	motion.aim_at(rig.position + Vector2(350 * facing, -104))
	motion.set_stance(&"combat")
	yard.tick(0.25, axis, true)
	motion.set_trigger(&"near", true)
	yard.tick(0.04, axis, true)
	var accepted: bool = yard.request_jump(axis, true)
	var stages: Array[StringName] = []
	var fitted := true
	var tracking := false
	for tick in 112:
		yard.tick(TICK, axis, true)
		var pose := rig.diagnostics()
		var phase: StringName = motion.snapshot().jump_phase
		if not phase.is_empty() and not stages.has(phase):
			stages.append(phase)
		if phase == &"apex":
			tracking = tracking or rig.pistol_direction().y > 0.08
		fitted = fitted and pose.expression == &"effort" and absf(pose.visual_lift - motion.snapshot().visual_height) < TOLERANCE
		for side: StringName in EmberGuard.SIDES:
			fitted = fitted and rig.get_grip_point(side).global_position.distance_to(rig.two_hand_socket(side)) < TOLERANCE
	motion.set_trigger(&"near", false)
	yard.tick(0.18, Vector2.ZERO, false)
	var airborne := 0
	for shot in shots:
		if shot.x > 0.0 and shot.y < TOLERANCE:
			airborne += 1
	_expect(accepted and stages == STAGES and fitted and tracking and shots.size() == 8 and airborne >= 4
		and rig.diagnostics().expression == &"neutral" and not motion.is_jumping(),
		"Running rifle fire tracks aim from the elevated muzzle through all six jump phases facing %d" % facing,
		[stages, fitted, tracking, shots])
	shots.clear()
	motion.set_trigger(&"near", true)
	var first_jump: bool = yard.request_jump()
	yard.tick(0.38, Vector2.ZERO, false)
	var second_jump: bool = yard.request_jump()
	yard.tick(0.35, Vector2.ZERO, false)
	motion.set_trigger(&"near", false)
	var high_shots := 0
	for shot in shots:
		if shot.x > 55.0 and shot.y < TOLERANCE:
			high_shots += 1
	_expect(first_jump and second_jump and high_shots >= 2 and motion.snapshot().jump_count == 2,
		"A held rifle keeps firing from its elevated muzzle through the second launch facing %d" % facing, shots)
	motion.spell_released.disconnect(on_round)
	yard.free()


func _weapon_fits(rig: EmberGuard) -> bool:
	return rig.get_grip_point(&"near").global_position.distance_to(rig.get_part(&"near_item").global_position) < TOLERANCE \
		and rig.get_grip_point(&"far").global_position.distance_to(rig.get_part(&"far_item").global_position) < TOLERANCE


func _actor(stance: StringName = &"combat") -> Dictionary:
	var rig := GUARD.instantiate() as EmberGuard
	root.add_child(rig)
	rig.position = Vector2(360.0, 360.0)
	rig.equip_hand(&"near", &"falchion")
	rig.equip_hand(&"far", &"dagger")
	return {"rig": rig, "motion": MOTION.new(rig, stance), "area": AREA.new(Rect2(0, 0, 800, 800))}


func _expect(condition: bool, label: String, details: Variant = null) -> void:
	_checks += 1
	if condition:
		print("PASS ", label)
	else:
		_failures += 1
		push_error("FAIL %s%s" % [label, " · %s" % str(details) if details != null else ""])

extends SceneTree

const RIG := preload("res://actors/ember_guard/EmberGuard.tscn")
const MOTION := preload("res://actors/ember_guard/guard_motion.gd")
const ATTACKS := preload("res://actors/ember_guard/guard_attack_poses.gd")
const DAMAGE := preload("res://actors/ember_guard/guard_damage_profile.gd")
const GAIT := preload("res://actors/ember_guard/guard_locomotion.gd")
const LOWER_LEGS := preload("res://tests/ember_guard_lower_leg_checks.gd")
const YARD := preload("res://game/Main.tscn")
const STEP := 1.0 / 120.0
const FRAME := 1.0 / 60.0
const EPSILON := 0.03
const ORIGIN := Vector2(580.0, 548.0)
const BOUNDS := Vector2(108.0, 1172.0)
const SIDES: Array[StringName] = [&"near", &"far"]
const MOVES: Array[StringName] = [&"horizontal", &"reverse", &"overhead", &"thrust"]

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_attack_facing()
	_check_rapid_input_and_hitstop()
	_check_reaction_release()
	_check_rapid_reversals()
	_check_live_sweep_rates()
	_check_attack_staging()
	_check_recovery_support()
	_check_terminal_pose()
	await _check_training_controls()
	print("Ember Guard final polish checks: %d passed, %d failed." % [_checks - _failures, _failures])
	quit(1 if _failures else 0)


func _check_attack_facing() -> void:
	var failures: Array = []
	for origin: StringName in [&"idle", &"walk", &"run"]:
		var fixture := _fighter()
		var rig: EmberGuard = fixture.rig
		var motion: RefCounted = fixture.motion
		if origin != &"idle":
			_advance(motion, 28, 1.0, origin == &"run")
		var initial := _state(motion)
		var position := rig.position
		var bad_press := _attack(motion, &"missing", &"near", -1.0)
		var before := _state(motion)
		var attacked := _attack(motion, &"horizontal", &"near", -1.0)
		var first := _state(motion)
		if initial.state != origin or bad_press or before.facing != 1 or not attacked \
				or first.state != &"attack" or first.facing != -1 or rig.transform.x.x >= 0.0 \
				or not rig.position.is_equal_approx(position) or first.time > EPSILON:
			failures.append([origin, initial.state, bad_press, before.facing, attacked, first.facing, rig.position - position])
		rig.free()
	_expect(failures.is_empty(), "Valid attacks face the held direction immediately from idle, walk and run", failures)


func _check_rapid_input_and_hitstop() -> void:
	var fixture := _fighter(true)
	var rig: EmberGuard = fixture.rig
	var motion: RefCounted = fixture.motion
	var beginnings: Array[Array] = []
	var samples: Array[int] = []
	var on_begin := func(move: StringName, side: StringName, serial: int) -> void:
		beginnings.append([move, side, serial, _state(motion).facing])
	var on_sample := func(_side: StringName, serial: int, _a: PackedVector2Array, _b: PackedVector2Array) -> void:
		samples.append(serial)
	motion.connect(&"attack_started", on_begin)
	motion.connect(&"strike_sampled", on_sample)
	var began := _attack(motion, &"horizontal", &"near", -1.0)
	for index in 90:
		if _state(motion).active:
			break
		_advance(motion, 1, 1.0, true)
	var active := _state(motion)
	var origin := rig.position
	var sample_count := samples.size()
	motion.call(&"hitstop", 0.055)
	var accepted := _attack(motion, &"reverse", &"far", 1.0)
	var extra := false
	for index in 3:
		extra = _attack(motion, &"thrust", &"near", -1.0 if index % 2 == 0 else 1.0) or extra
		_advance(motion, 1, 1.0, true)
	var frozen := _state(motion)
	var held: bool = active.active and frozen.time == active.time and frozen.facing == -1 \
		and rig.position.is_equal_approx(origin) and samples.size() == sample_count
	_expect(began and accepted and not extra and held and frozen.queued_attack == &"reverse"
		and frozen.queued_side == &"far" and beginnings.size() == 1,
		"Rapid opposing inputs during hitstop queue exactly one follow-up without advancing the active blade",
		[beginnings, active.time, frozen.time, sample_count, samples.size(), frozen.queued_attack])
	var both_attacks := [&"horizontal", &"reverse"]
	var seen_move := false
	for index in 210:
		_advance(motion, 1, 1.0, true)
		if _state(motion).state == &"run":
			seen_move = true
			break
	var final := _state(motion)
	var sequence := []
	for entry: Array in beginnings:
		sequence.append(entry[0])
	var facing_ok: bool = beginnings.size() == 2 and beginnings[0][3] == -1 and beginnings[1][3] == -1
	var hands_ok: bool = beginnings.size() == 2 and beginnings[0][1] == &"near" and beginnings[1][1] == &"far" \
		and beginnings[1][2] == beginnings[0][2] + 1
	_expect(sequence == both_attacks and facing_ok and hands_ok and seen_move and final.facing == 1,
		"The buffered strike retains its hand and facing, then movement adopts the current held direction", [beginnings, final.state, final.facing])
	motion.disconnect(&"attack_started", on_begin)
	motion.disconnect(&"strike_sampled", on_sample)
	rig.free()


func _check_reaction_release() -> void:
	var fixture := _fighter(true)
	var motion: RefCounted = fixture.motion
	var rig: EmberGuard = fixture.rig
	var began := _attack(motion, &"horizontal", &"near", -1.0)
	var queued := _attack(motion, &"reverse", &"far", 1.0)
	var serial: int = _state(motion).attack_id
	var interrupted: bool = motion.call(&"receive_hit", DAMAGE.preset(&"stagger"), Vector2.RIGHT)
	var early := false
	var ran := false
	for index in 130:
		if _state(motion).can_control:
			ran = _state(motion).state == &"run" and _state(motion).facing == 1
			break
		early = _attack(motion, &"thrust", &"near", -1.0) or early
		_advance(motion, 1, 1.0, true)
	var stopped := _state(motion)
	# Recovery can end at a simulation boundary before the next movement substep.
	if stopped.can_control and not ran:
		_advance(motion, 1, 1.0, true)
		ran = _state(motion).state == &"run" and _state(motion).facing == 1
	var later := _attack(motion, &"thrust", &"near", -1.0)
	var final := _state(motion)
	_expect(began and queued and interrupted and not early and stopped.queued_attack == &"" and ran and later \
		and final.attack == &"thrust" and final.attack_id == serial + 1 and final.facing == -1,
		"Stun discards prior and repeated attacks, then movement and a fresh directed thrust resume", [stopped.state, final.state, final.attack, final.facing])
	rig.free()


func _check_rapid_reversals() -> void:
	var fixture := _fighter()
	var rig: EmberGuard = fixture.rig
	var motion: RefCounted = fixture.motion
	var visited: Array[int] = []
	var maximum_step := 0.0
	var y_error := 0.0
	var errors: Array = []
	for direction: int in [1, -1, 1, -1, 1, -1]:
		var from := rig.position
		for index in 12:
			var last := rig.position
			_advance(motion, 1, float(direction), true)
			maximum_step = maxf(maximum_step, absf(rig.position.x - last.x))
			y_error = maxf(y_error, absf(rig.position.y - ORIGIN.y))
		var view := _state(motion)
		visited.append(view.facing)
		if (rig.position.x - from.x) * direction <= 2.5 or view.state != &"run" or signf(rig.transform.x.x) != direction:
			errors.append([direction, rig.position - from, view.state, view.facing])
	_advance(motion, 30)
	_expect(errors.is_empty() and visited == [1, -1, 1, -1, 1, -1] and y_error <= EPSILON \
		and maximum_step <= GAIT.speed(true) * STEP + EPSILON and _state(motion).state == &"idle",
		"Repeated running reversals follow the held direction and stay within one movement step", [visited, maximum_step, y_error, errors])
	rig.free()


func _check_live_sweep_rates() -> void:
	for move: StringName in MOVES:
		var errors: Array = []
		for side: StringName in SIDES:
			var facing := 1.0 if side == &"near" else -1.0
			var timing := ATTACKS.profile(move, side, &"sword")
			var sixty := _sample_sweep(move, side, timing, facing, FRAME)
			var one_twenty := _sample_sweep(move, side, timing, facing, STEP)
			if not _same_sweep(sixty, one_twenty, side, facing, timing.active):
				errors.append([side, facing, sixty.size(), one_twenty.size()])
		_expect(errors.is_empty(), "%s sweeps the real near and far blade art identically at 60 and 120 Hz" % move, errors)


func _sample_sweep(move: StringName, side: StringName, timing: Dictionary, direction: float, delta: float) -> Array[Dictionary]:
	var fixture := _fighter(true)
	var rig: EmberGuard = fixture.rig
	var motion: RefCounted = fixture.motion
	var samples: Array[Dictionary] = []
	var capture := func(hand: StringName, serial: int, last: PackedVector2Array, current: PackedVector2Array) -> void:
		var snapshot := _state(motion)
		var item_id := _id(hand, "item")
		var item := rig.get_part(item_id)
		var spec := rig.module_spec(item_id)
		var painted := PackedVector2Array([
			item.to_global(item.offset + spec.get("hit_from_px", spec.pivot_px)),
			item.to_global(item.offset + spec.get("hit_to_px", spec.end_px)),
		])
		samples.append({"side": hand, "id": serial, "time": snapshot.time, "facing": snapshot.facing,
			"last": last, "current": current, "painted": painted})
	motion.connect(&"strike_sampled", capture)
	if _attack(motion, move, side, direction):
		for index in ceili(float(timing.duration) / delta) + 3:
			motion.call(&"advance", delta, 0.0, false, BOUNDS)
	motion.disconnect(&"strike_sampled", capture)
	rig.free()
	return samples


func _same_sweep(a: Array[Dictionary], b: Array[Dictionary], side: StringName, facing: float, active: Vector2) -> bool:
	if a.size() < 4 or a.size() != b.size():
		return false
	var previous: PackedVector2Array = a[0].current
	var serial: int = a[0].id
	for index in a.size():
		var sample := a[index]
		var mirror := b[index]
		if sample.side != side or sample.id != serial or sample.facing != facing \
				or float(sample.time) < active.x - 0.0001 or float(sample.time) > active.y + 0.0001 \
				or absf(float(sample.time) - float(mirror.time)) > 0.0001 \
				or not _segments_match(sample.current, sample.painted) or not _segments_match(mirror.current, mirror.painted) \
				or not _segments_match(previous, sample.last) or not _segments_match(sample.current, mirror.current):
			return false
		previous = sample.current
	return true


func _segments_match(a: PackedVector2Array, b: PackedVector2Array) -> bool:
	return a.size() == 2 and b.size() == 2 and a[0].distance_to(b[0]) <= EPSILON and a[1].distance_to(b[1]) <= EPSILON


func _check_attack_staging() -> void:
	for side: StringName in SIDES:
		var fixture := _fighter()
		var rig: EmberGuard = fixture.rig
		rig.equip_hand(&"near", &"falchion" if side == &"near" else &"")
		rig.equip_hand(&"far", &"falchion" if side == &"far" else &"")
		var base := rig.motion_base_pose()
		var overhead := _authored_staging(rig, &"overhead", side, base)
		_expect(overhead.wound and overhead.finished_forward and overhead.step_lift > 1.0 and overhead.step_x > 5.0,
			"The %s overhead raises the live blade above the head at its intended depth, chops down and plants a lead step" % side,
			[overhead.wound, overhead.finished_forward, overhead.step_lift, overhead.step_x])
		var thrust := _authored_staging(rig, &"thrust", side, base)
		_expect(thrust.step_lift > 1.0 and thrust.step_x > 5.0 and thrust.restored \
			and thrust.rear_stayed and thrust.slide <= EPSILON and thrust.mesh_errors.is_empty(),
			"The %s thrust lifts and plants its lead foot with a supported rear leg and recovers the stance" % side,
			[thrust.step_lift, thrust.step_x, thrust.restored, thrust.rear_stayed, thrust.slide, thrust.mesh_errors])
		_expect(overhead.restored and overhead.slide <= EPSILON and overhead.mesh_errors.is_empty(),
			"The %s overhead keeps its planted sole, leg mesh and recovery pose intact" % side,
			[overhead.restored, overhead.slide, overhead.mesh_errors])
		var horizontal := _authored_staging(rig, &"horizontal", side, base)
		var reverse := _authored_staging(rig, &"reverse", side, base)
		_expect(horizontal.arc > 14.0 and reverse.arc < -14.0 \
			and horizontal.effort and reverse.effort and thrust.effort and overhead.effort \
			and horizontal.expression_changes <= 2 and reverse.expression_changes <= 2 \
			and thrust.expression_changes <= 2 and overhead.expression_changes <= 2,
			"The %s horizontal and reverse cuts travel opposite ways and the attacks settle facial effort once" % side,
			[horizontal.arc, reverse.arc, horizontal.expression_changes, reverse.expression_changes,
			thrust.expression_changes, overhead.expression_changes])
		rig.free()


func _authored_staging(rig: EmberGuard, move: StringName, side: StringName, base: Dictionary) -> Dictionary:
	var timing := ATTACKS.profile(move, side, &"sword")
	var active: Vector2 = timing.active
	var duration: float = timing.duration
	var result := {"wound": false, "finished_forward": false, "step_lift": 0.0, "step_x": 0.0, "slide": 0.0,
		"restored": false, "rear_stayed": true, "mesh_errors": [], "arc": 0.0, "effort": false, "expression_changes": 0}
	var push := move in [&"overhead", &"thrust"]
	var front: Vector2 = base.far_sole
	var rear: Vector2 = base.near_sole
	var anchor := Vector2.INF
	var tip_start := 0.0
	var tip_end := 0.0
	var expression := &"neutral"
	var palm := rig.get_part(_id(side, "hand"))
	var head := rig.get_part(&"head")
	for tick in ceili(duration / STEP) + 1:
		var time := minf(tick * STEP, duration)
		var pose := ATTACKS.sample(move, side, time, base, &"sword")
		rig.apply_motion_pose(pose)
		var view := rig.diagnostics()
		var segment := rig.weapon_segment(side)
		var tip := rig.to_local(segment[1])
		var grip: Vector2 = view.hands[side].grip
		var skull: Vector2 = view.joints.head
		if time < active.x:
			var intended_depth := (palm.get_index() > head.get_index()) == (side == &"near")
			if move == &"overhead" and grip.y < skull.y - 18.0 and tip.x < skull.x - 4.0 \
					and tip.y < _crown_height(rig, head) - 6.0 and intended_depth:
				result.wound = true
		elif time <= active.y:
			if time - active.x < STEP:
				tip_start = tip.y
			tip_end = tip.y
			result.effort = result.effort or view.expression == &"effort"
		elif time < duration * 0.86:
			result.finished_forward = result.finished_forward or (tip.x > grip.x + 14.0 and tip.y > grip.y + 8.0 \
				and float(pose.torso_deg) > float(base.torso_deg) + 6.0)
		if view.expression != expression:
			result.expression_changes += 1
			expression = view.expression
		if push:
			var lead := _contact(view, &"far")
			var back := _contact(view, &"near")
			var sole: Vector2 = lead.point
			result.step_lift = maxf(result.step_lift, front.y - sole.y)
			result.rear_stayed = result.rear_stayed and back.planted and (back.point as Vector2).distance_to(rear) <= EPSILON
			if not lead.planted:
				anchor = Vector2.INF
			else:
				if not anchor.is_finite():
					anchor = sole
				result.slide = maxf(result.slide, absf(sole.x - anchor.x))
				if time >= active.x and time <= active.y:
					result.step_x = maxf(result.step_x, sole.x - front.x)
			if tick % 3 == 0 and result.mesh_errors.size() < 4:
				var issues := LOWER_LEGS.pose_issues(rig, view)
				if not issues.is_empty():
					result.mesh_errors.append([time, issues])
			if time >= duration:
				result.restored = (lead.point as Vector2).distance_to(front) <= EPSILON and view.expression == &"neutral"
	result.arc = tip_end - tip_start
	return result


func _contact(view: Dictionary, side: StringName) -> Dictionary:
	for contact: Dictionary in view.contacts:
		if contact.side == side:
			return contact
	return {}


func _crown_height(rig: EmberGuard, head: Sprite2D) -> float:
	var spec := rig.module_spec(&"head")
	var highest := INF
	for pixel: Vector2 in spec.contact_outline_px:
		highest = minf(highest, rig.to_local(head.to_global(head.offset + pixel)).y)
	return highest


func _check_recovery_support() -> void:
	for free_hand: StringName in [&"far", &"near", &""]:
		var fixture := _fighter(true)
		var rig: EmberGuard = fixture.rig
		var motion: RefCounted = fixture.motion
		if free_hand != &"":
			rig.equip_hand(free_hand, &"")
		var hit: bool = motion.call(&"receive_hit", DAMAGE.preset(&"knockdown"), Vector2.LEFT)
		var trace := _rise_trace(rig, motion, free_hand)
		var supported: bool = trace.brace_frames >= 6 and trace.brace_error < 0.3 and trace.brace_slide < 0.3 if free_hand != &"" \
			else trace.brace_frames == 0 and trace.both_feet
		var label := "%s free hand" % free_hand if free_hand != &"" else "dual swords"
		_expect(hit and supported and trace.handoff and trace.foot_error <= EPSILON and trace.blade_floor < 0.1 \
			and trace.issues.is_empty() and trace.restored,
			"Get up with %s transfers stable support to the feet, clears the blades and resumes guard" % label, trace)
		rig.free()


func _rise_trace(rig: EmberGuard, motion: RefCounted, free_hand: StringName) -> Dictionary:
	var trace := {"brace_frames": 0, "brace_error": 0.0, "brace_slide": 0.0, "both_feet": false,
		"handoff": false, "foot_error": 0.0, "blade_floor": -INF, "issues": [], "restored": false}
	var first_anchor := Vector2.INF
	var got_up := false
	for index in 350:
		_advance(motion, 1)
		var state := _state(motion)
		if got_up and state.state == &"idle":
			trace.restored = state.can_control
			break
		if state.state != &"get_up":
			continue
		got_up = true
		var view := rig.diagnostics()
		var hand: Dictionary = view.get("hand_contact", {})
		var feet := 0
		for contact: Dictionary in view.contacts:
			if contact.planted:
				feet += 1
				trace.foot_error = maxf(trace.foot_error, absf(float(contact.support_point.y) - float(contact.floor_y)))
		trace.both_feet = trace.both_feet or feet == 2
		if not hand.is_empty():
			var point: Vector2 = hand.point
			var anchor := rig.to_global(hand.anchor)
			if not first_anchor.is_finite():
				first_anchor = anchor
			trace.brace_frames += 1
			trace.brace_error = maxf(trace.brace_error, maxf(point.distance_to(hand.anchor), absf(point.y)))
			trace.brace_slide = maxf(trace.brace_slide, rig.to_global(point).distance_to(first_anchor))
			if hand.side != free_hand or view.hands[free_hand].pose != &"support" or rig.held_item(free_hand) != &"":
				trace.issues.append(["invalid bracing hand", hand.side, view.hands])
		elif feet > 0 and (first_anchor.is_finite() or free_hand == &""):
			trace.handoff = true
		for side: StringName in SIDES:
			for point: Vector2 in rig.weapon_segment(side):
				trace.blade_floor = maxf(trace.blade_floor, rig.to_local(point).y)
		if index % 4 == 0 and trace.issues.size() < 4:
			var issues := LOWER_LEGS.pose_issues(rig, view)
			if not issues.is_empty():
				trace.issues.append([state.phase, issues])
	return trace


func _check_terminal_pose() -> void:
	var fixture := _fighter(true)
	var rig: EmberGuard = fixture.rig
	var motion: RefCounted = fixture.motion
	var hit: bool = motion.call(&"receive_hit", DAMAGE.preset(&"knockdown"), Vector2.RIGHT, true)
	for index in 220:
		if _state(motion).state == &"dead":
			break
		_advance(motion, 1)
	var dead := rig.diagnostics()
	var floor: Vector2 = dead.floor_anchor
	var left: Vector2 = dead.joints.near_foot
	var right: Vector2 = dead.joints.far_foot
	var horizontal: Vector2 = (dead.joints.head as Vector2) - (dead.joints.pelvis as Vector2)
	var blade_floor := -INF
	for side: StringName in SIDES:
		for point: Vector2 in rig.weapon_segment(side):
			blade_floor = maxf(blade_floor, rig.to_local(point).y)
	var issues := LOWER_LEGS.pose_issues(rig, dead)
	_advance(motion, 40, 1.0, true)
	_expect(hit and _state(motion).state == &"dead" and dead.joints == rig.diagnostics().joints \
		and dead.expression == &"closed" and absf(horizontal.x) > 2.0 * absf(horizontal.y) \
		and float(dead.knees.near) < 20.0 and float(dead.knees.far) < 20.0 \
		and floor.is_finite() and absf(floor.y) <= EPSILON and not _contact(dead, &"near").planted \
		and not _contact(dead, &"far").planted and left.distance_to(right) > 4.0 and blade_floor < 0.1 and issues.is_empty(),
		"The terminal pose keeps closed eyes, an asymmetric grounded body and both blades clear of the floor",
		[dead.expression, horizontal, floor, dead.knees, left, right, blade_floor, issues])
	rig.free()


func _check_training_controls() -> void:
	var yard := YARD.instantiate() as Node2D
	root.add_child(yard)
	yard.set_physics_process(false)
	await process_frame
	var rig := yard.get(&"guard") as EmberGuard
	var opponent := yard.get(&"opponent") as EmberGuard
	var initial := _yard_state(yard)
	_press_key(KEY_V)
	var opened := _yard_state(yard)
	var attack_picker := yard.get_node_or_null(^"%AttackPicker") as Control
	var focused := attack_picker != null and root.gui_get_focus_owner() == attack_picker
	_press_pad(JOY_BUTTON_X)
	var in_menu := _yard_state(yard)
	_press_pad(JOY_BUTTON_START)
	var closed := _yard_state(yard)
	_expect(not initial.debug_panel_open and opened.debug_panel_open and focused and in_menu.state == &"idle" \
		and in_menu.attack_id == initial.attack_id and not closed.debug_panel_open,
		"Keyboard and gamepad share a focusable, hideable training menu with combat buttons isolated while open", [opened.state, focused, in_menu.state, closed.debug_panel_open])

	_press_key(KEY_B)
	_press_key(KEY_N)
	_press_key(KEY_M)
	_press_key(KEY_P)
	var diagnostics := _yard_state(yard)
	var invalid_speed: bool = yard.call(&"set_training_speed", 0.1)
	var selected: bool = yard.call(&"set_attack_selection", &"overhead")
	var dual: bool = yard.call(&"set_loadout", &"dual")
	Input.action_press(&"yard_left")
	_press_pad(JOY_BUTTON_X)
	Input.action_release(&"yard_left")
	var chosen := _yard_state(yard)
	yard.call(&"tick", 0.10, 0.0, false)
	var slowed := _yard_state(yard)
	_expect(diagnostics.hitboxes_visible and diagnostics.skeleton_visible and not diagnostics.combat_effects \
		and diagnostics.training_speed == 0.5 and not invalid_speed and selected and dual \
		and chosen.attack_selection == &"overhead" and chosen.attack == &"overhead" and chosen.attack_side == &"far" \
		and chosen.facing == -1 and absf(float(slowed.time) - 0.05) < 0.0001,
		"Training hotkeys toggle diagnostics and half speed applies to the selected, directed far-hand attack",
		[diagnostics.training_speed, chosen.attack, chosen.attack_side, chosen.facing, slowed.time])

	yard.call(&"reset_training", &"both")
	yard.call(&"set_training_speed", 1.0)
	yard.call(&"set_loadout", &"near")
	yard.call(&"set_attack_selection", &"horizontal")
	yard.call(&"set_training_target", &"opponent")
	yard.call(&"set_reaction_preset", &"hit_reaction")
	opponent.position = rig.position + Vector2(-76.0, 0.0)
	var hits: Array[Dictionary] = []
	yard.connect(&"damage_event", func(target: StringName, kind: StringName, direction: Vector2, amount: int, fatal: bool) -> void:
		hits.append({"target": target, "kind": kind, "direction": direction, "amount": amount,
			"fatal": fatal, "active": _yard_state(yard).active}))
	_set_gamepad_axis(-0.8)
	var gamepad_axis := Input.get_axis(&"yard_left", &"yard_right")
	_press_pad(JOY_BUTTON_A)
	_set_gamepad_axis(0.0)
	var mirrored := _yard_state(yard)
	for index in 42:
		yard.call(&"tick", FRAME, 0.0, false)
	var hit: Dictionary = hits[0] if hits.size() == 1 else {}
	var end := _yard_state(yard)
	var direction: Vector2 = hit.get("direction", Vector2.ZERO)
	_expect(gamepad_axis < -0.5 and mirrored.attack == &"horizontal" and mirrored.attack_side == &"near" and mirrored.facing == -1 \
		and hit.get("target") == &"opponent" and hit.get("kind") == &"hit_reaction" and hit.get("active", false) \
		and direction.x < 0.0 and end.impact_count == 1 and end.opponent_health < 100,
		"The mapped stick and gamepad attack hit once through the mirrored active blade", [gamepad_axis, mirrored.attack, mirrored.facing, hits, end.opponent_health])

	var before_heal := opponent.position
	_press_key(KEY_H)
	var healed := _yard_state(yard)
	var healed_in_place := opponent.position.is_equal_approx(before_heal)
	var lethal: bool = yard.call(&"apply_training_hit", &"opponent", &"death", Vector2.LEFT)
	var refused: bool = not yard.call(&"heal_training", &"opponent")
	var terminal := _yard_state(yard)
	_press_key(KEY_BACKSPACE)
	var reset := _yard_state(yard)
	_expect(healed.opponent_health == 100 and healed_in_place and lethal and refused \
		and terminal.opponent_health == 0 and reset.opponent_health == 100 and reset.opponent_state == &"idle",
		"Heal restores live health and reset restores the defeated training opponent", [healed.opponent_health, terminal.opponent_health, reset.opponent_health])
	yard.free()


func _press_key(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)
	event = event.duplicate() as InputEventKey
	event.pressed = false
	root.push_input(event)


func _press_pad(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	root.push_input(event)
	event = event.duplicate() as InputEventJoypadButton
	event.pressed = false
	root.push_input(event)


func _set_gamepad_axis(value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_LEFT_X
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _yard_state(yard: Node2D) -> Dictionary:
	return yard.call(&"snapshot")


func _fighter(dual: bool = false) -> Dictionary:
	var rig := RIG.instantiate() as EmberGuard
	rig.position = ORIGIN
	root.add_child(rig)
	if dual:
		rig.equip_hand(&"far", &"falchion")
	return {"rig": rig, "motion": MOTION.new(rig)}


func _attack(motion: RefCounted, move: StringName, side: StringName, direction: float) -> bool:
	return motion.call(&"request_attack", move, side, direction)


func _advance(motion: RefCounted, ticks: int, axis: float = 0.0, running: bool = false) -> void:
	for index in ticks:
		motion.call(&"advance", STEP, axis, running, BOUNDS)


func _state(motion: RefCounted) -> Dictionary:
	return motion.call(&"snapshot")


func _id(side: StringName, suffix: String) -> StringName:
	return StringName("%s_%s" % [side, suffix])


func _expect(condition: bool, description: String, details: Variant = null) -> void:
	_checks += 1
	if condition:
		print("PASS ", description)
		return
	_failures += 1
	push_error("FAIL %s%s" % [description, " · %s" % str(details) if details != null else ""])

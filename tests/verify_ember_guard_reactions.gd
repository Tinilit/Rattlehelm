extends SceneTree

const RIG := preload("res://actors/ember_guard/EmberGuard.tscn")
const LOWER_LEGS := preload("res://tests/ember_guard_lower_leg_checks.gd")
const MOTION_PATH := "res://actors/ember_guard/guard_motion.gd"
const PROFILE_PATH := "res://actors/ember_guard/guard_damage_profile.gd"
const ATTACK_PATH := "res://actors/ember_guard/guard_attack_poses.gd"
const YARD_PATH := "res://game/Main.tscn"
const STEP := 1.0 / 120.0
const YARD_STEP := 1.0 / 60.0
const EPSILON := 0.035
const GROUND := Vector2(580.0, 548.0)
const BOUNDS := Vector2(108.0, 1172.0)
const SIDES: Array[StringName] = [&"near", &"far"]
const LIMB_LINKS := [
	[&"near_upper_arm", &"near_forearm"], [&"near_forearm", &"near_hand"],
	[&"far_upper_arm", &"far_forearm"], [&"far_forearm", &"far_hand"],
	[&"near_thigh", &"near_shin"], [&"near_shin", &"near_foot"],
	[&"far_thigh", &"far_shin"], [&"far_shin", &"far_foot"],
]

var _motion_script: Script
var _profile_script: Script
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_motion_script = load(MOTION_PATH) as Script
	_profile_script = load(PROFILE_PATH) as Script if ResourceLoader.exists(PROFILE_PATH) else null
	var attack_script := load(ATTACK_PATH) as Script
	var loaded := _motion_script != null and _profile_script != null and attack_script != null
	_expect(loaded, "The shared motion, attack and damage-profile scripts load")
	if loaded:
		_check_normal_reactions()
		_check_direction_and_boundaries()
		_check_attack_interruption()
		_check_fall_recovery()
		_check_recovery_policy()
		_check_fatal_priority()
		_check_thrust_authoring(attack_script)
		_check_expression_registration()
		await _check_training_yard()
	print("Ember Guard reaction checks: %d passed, %d failed." % [_checks - _failures, _failures])
	quit(1 if _failures > 0 else 0)


func _check_normal_reactions() -> void:
	var cases := [
		[&"idle", 0.0, false, &"hit_reaction"],
		[&"walk", 1.0, false, &"hit_reaction"],
		[&"run", 1.0, true, &"stagger"],
		[&"idle", 0.0, false, &"ground_knockback"],
	]
	for test: Array in cases:
		var fixture := _add_fighter()
		var rig: EmberGuard = fixture.rig
		var motion: RefCounted = fixture.motion
		var events := _observe_reaction(motion)
		_advance(motion, 45, test[1], test[2])
		var initial := _snapshot(motion)
		var direction := Vector2.LEFT
		var hit := _hit(motion, test[3], direction)
		var reacted := _snapshot(motion)
		var controls_locked: bool = not reacted.can_control and not motion.call(&"request_attack")
		var finished := _wait_for(motion, test[0], 210, test[1], test[2])
		var final := _snapshot(motion)
		_expect(initial.state == test[0] and hit and reacted.state == test[3] and reacted.reaction == test[3]
			and controls_locked and finished and final.can_control and events.impacts.is_empty()
			and events.reactions == [[test[3], direction, false]],
			"%s enters %s and returns control to %s" % [test[0], test[3], test[0]],
			[initial.state, reacted.state, finished, final.state, events])
		rig.free()

	var fixture := _add_fighter()
	var motion: RefCounted = fixture.motion
	var first := _hit(motion, &"hit_reaction", Vector2.LEFT)
	var duplicate := _hit(motion, &"hit_reaction", Vector2.RIGHT)
	var stronger := _hit(motion, &"stagger", Vector2.RIGHT)
	var lower := _hit(motion, &"hit_reaction", Vector2.LEFT)
	var state := _snapshot(motion)
	_expect(first and not duplicate and stronger and not lower and state.state == &"stagger"
		and state.impulse_direction == Vector2.RIGHT,
		"Repeated weaker hits do not restart stun, and a stronger reaction can replace it", state.state)
	fixture.rig.free()


func _check_direction_and_boundaries() -> void:
	var errors: Array = []
	for facing: int in [-1, 1]:
		for direction_sign: int in [-1, 1]:
			var fixture := _add_fighter()
			var rig: EmberGuard = fixture.rig
			var motion: RefCounted = fixture.motion
			_advance(motion, 30, float(facing))
			_advance(motion, 40)
			var start := rig.global_position
			var direction := Vector2(3.0 * direction_sign, 0.0)
			var hit := _hit(motion, &"ground_knockback", direction)
			var begin := _snapshot(motion)
			_advance(motion, 15, float(-direction_sign), true)
			var travelled := rig.global_position - start
			var midway := _snapshot(motion)
			if not hit or begin.facing != facing or midway.facing != facing or midway.can_control \
					or absf(travelled.y) > EPSILON or travelled.x * direction_sign < 4.0 \
					or begin.impulse_direction != direction.normalized() or midway.visual_height > EPSILON:
				errors.append([facing, direction_sign, travelled, begin.impulse_direction, midway.state])
			rig.free()
	_expect(errors.is_empty(), "World knockback direction is independent of facing and locked movement input", errors)

	var fixture := _add_fighter(Vector2(BOUNDS.y - 4.0, GROUND.y))
	var rig: EmberGuard = fixture.rig
	var motion: RefCounted = fixture.motion
	var hit := _hit(motion, &"knockdown", Vector2.RIGHT)
	var trace := _trace_reaction(rig, motion, 325)
	_expect(hit and trace.maximum_x <= BOUNDS.y + EPSILON and trace.minimum_x >= BOUNDS.y - 4.0 - EPSILON
		and absf(rig.global_position.x - BOUNDS.y) <= EPSILON and trace.height > 5.0
		and trace.y_error <= EPSILON and _snapshot(motion).state == &"idle",
		"A knockdown against the wall lands and recovers at its clamped gameplay position", trace)
	rig.free()


func _check_attack_interruption() -> void:
	var cases := [[&"hit_reaction", false, &"hit_reaction"], [&"ground_knockback", false, &"ground_knockback"],
		[&"knockdown", true, &"dying"]]
	for test: Array in cases:
		var fixture := _add_fighter()
		var rig: EmberGuard = fixture.rig
		var motion: RefCounted = fixture.motion
		var events := {"attacks": 0, "samples": 0}
		motion.connect(&"attack_started", func(_attack: StringName, _side: StringName, _id: int) -> void: events.attacks += 1)
		motion.connect(&"strike_sampled", func(_side: StringName, _id: int, _before: PackedVector2Array, _after: PackedVector2Array) -> void:
			events.samples += 1)
		var attacked: bool = motion.call(&"request_attack", &"horizontal", &"near")
		for index in 90:
			if _snapshot(motion).active:
				break
			_advance(motion, 1)
		var swinging := _snapshot(motion)
		var queued: bool = motion.call(&"request_attack", &"reverse", &"near")
		var strikes: int = events.samples
		var restrained: GuardDamageProfile = _profile_script.call(&"preset", test[0])
		restrained.interrupts_attack = false
		var refused: bool = not motion.call(&"receive_hit", restrained, Vector2.LEFT, false)
		var interrupted := _hit(motion, test[0], Vector2.LEFT) if not test[1] \
			else bool(motion.call(&"receive_hit", restrained, Vector2.LEFT, true))
		var state := _snapshot(motion)
		_advance(motion, 240)
		_expect(attacked and swinging.active and queued and strikes > 0 and refused and interrupted and state.state == test[2]
			and not state.active and not state.trail and state.queued_attack == &""
			and events.samples == strikes and events.attacks == 1,
			"%s cancels live blade events and discards the buffered combo" % test[2],
			[swinging.state, queued, strikes, events, state.state])
		rig.free()


func _check_fall_recovery() -> void:
	var fixture := _add_fighter()
	var rig: EmberGuard = fixture.rig
	var motion: RefCounted = fixture.motion
	rig.equip_hand(&"far", &"falchion")
	_advance(motion, 45)
	var baseline := rig.diagnostics()
	var events := _observe_reaction(motion)
	var hit := _hit(motion, &"knockdown", Vector2.RIGHT)
	var trace := _trace_reaction(rig, motion, 360)
	var expected := [&"airborne_knockback", &"knockdown", &"grounded", &"get_up", &"idle"]
	_expect(hit and trace.states == expected and trace.height > 8.0 and trace.y_error <= EPSILON and trace.shadow_error <= EPSILON,
		"Knockdown launches the visual rig over its ground root and completes landing, grounded and get up", trace)
	var impact: Dictionary = events.impacts[0] if events.impacts.size() == 1 else {}
	var position: Vector2 = impact.get("position", Vector2.INF)
	_expect(events.reactions.size() == 1 and position.is_finite() and absf(position.y - GROUND.y) <= EPSILON
		and not impact.get("fatal", true) and trace.grounded_error <= EPSILON,
		"The measured fall lands on the painted body and emits one ground contact", [events, trace.grounded_error])
	_expect(trace.limb_error <= EPSILON and trace.grips and trace.mesh_errors.is_empty(),
		"Launch, floor impact and rise retain unscaled limbs, both sword grips and continuous lower legs",
		[trace.limb_error, trace.grips, trace.mesh_errors])
	_expect(trace.locked and _snapshot(motion).can_control and _guard_error(baseline, rig.diagnostics()) <= EPSILON,
		"Recovery restores the local guard pose without accumulating a visual offset", [trace.locked, _guard_error(baseline, rig.diagnostics())])
	var recovered_at := rig.global_position.x
	_advance(motion, 40, -1.0, true)
	_expect(_snapshot(motion).state == &"run" and rig.global_position.x < recovered_at - 8.0,
		"Movement resumes after getting up without restoring the pre-impact world position")
	rig.free()

	var airborne := _add_fighter()
	var airborne_started := _hit(airborne.motion, &"airborne_knockback", Vector2.LEFT)
	var short_trace := _trace_reaction(airborne.rig, airborne.motion, 320)
	_expect(airborne_started and short_trace.states.front() == &"airborne_knockback"
		and short_trace.height > 5.0 and short_trace.states.back() == &"idle" and short_trace.mesh_errors.is_empty(),
		"The airborne preset lifts the guard, holds the lower-leg shape and returns to control", short_trace)
	airborne.rig.free()


func _check_recovery_policy() -> void:
	var fixture := _add_fighter()
	var rig: EmberGuard = fixture.rig
	var motion: RefCounted = fixture.motion
	var early: bool = motion.call(&"request_get_up")
	var profile: GuardDamageProfile = _profile_script.call(&"preset", &"knockdown")
	profile.grounded_duration = 0.9
	var received: bool = motion.call(&"receive_hit", profile, Vector2.RIGHT)
	var down := _wait_for(motion, &"grounded", 170)
	var state := _snapshot(motion)
	var accepted: bool = motion.call(&"request_get_up")
	var rising := _snapshot(motion)
	var recovered := _wait_for(motion, &"idle", 120)
	_expect(not early and received and down and is_equal_approx(state.state_duration, 0.9)
		and accepted and rising.state == &"get_up" and not rising.can_control and recovered,
		"A profile controls the ground wait, and a grounded guard can start recovery early",
		[state.state, state.state_duration, rising.state])

	profile = _profile_script.call(&"preset", &"airborne_knockback")
	profile.causes_knockdown = false
	var launched: bool = motion.call(&"receive_hit", profile, Vector2.LEFT)
	var trace := _trace_reaction(rig, motion, 230)
	_expect(launched and trace.states == [&"airborne_knockback", &"idle"] and trace.height > 5.0
		and trace.y_error <= EPSILON and trace.mesh_errors.is_empty(),
		"A configured airborne hit can land standing without entering knockdown", trace)
	rig.free()


func _trace_reaction(rig: EmberGuard, motion: RefCounted, ticks: int) -> Dictionary:
	var origin := rig.global_position
	var shadow := rig.get_node_or_null(^"GroundShadow") as Polygon2D
	var spans := _limb_spans(rig.diagnostics())
	var result := {"states": [], "height": 0.0, "y_error": 0.0, "shadow_error": 0.0, "locked": true,
		"maximum_x": origin.x, "minimum_x": origin.x, "limb_error": 0.0, "grips": true,
		"mesh_errors": [], "grounded_error": 0.0}
	for index in ticks:
		var state := _snapshot(motion)
		var entered: bool = result.states.is_empty() or result.states.back() != state.state
		if entered:
			result.states.append(state.state)
		result.height = maxf(result.height, state.visual_height)
		result.maximum_x = maxf(result.maximum_x, rig.global_position.x)
		result.minimum_x = minf(result.minimum_x, rig.global_position.x)
		result.y_error = maxf(result.y_error, absf(rig.global_position.y - origin.y))
		if shadow != null:
			result.shadow_error = maxf(result.shadow_error, absf(shadow.global_position.y - origin.y))
		if state.state != &"idle":
			result.locked = result.locked and not state.can_control
			if entered or index % 4 == 0:
				var view := rig.diagnostics()
				result.limb_error = maxf(result.limb_error, _span_error(spans, _limb_spans(view)))
				result.grips = result.grips and _grips_match(rig, view)
				var issues := LOWER_LEGS.pose_issues(rig, view)
				if not issues.is_empty() and result.mesh_errors.size() < 5:
					result.mesh_errors.append([state.state, state.state_time, issues])
				if state.state in [&"grounded", &"dead"]:
					result.grounded_error = maxf(result.grounded_error, absf(_painted_floor(rig)))
		if state.state == &"dead":
			break
		_advance(motion, 1)
	return result


func _check_fatal_priority() -> void:
	var states := [&"idle", &"walk", &"run", &"attack", &"hit_reaction", &"stagger", &"ground_knockback",
		&"airborne_knockback", &"knockdown", &"grounded", &"get_up"]
	var errors := []
	for from: StringName in states:
		var fixture := _add_fighter()
		var rig: EmberGuard = fixture.rig
		var motion: RefCounted = fixture.motion
		var ready := _enter_state(motion, from)
		var events := _observe_reaction(motion)
		var accepted := _hit(motion, &"hit_reaction", Vector2.LEFT, true)
		var dying := _snapshot(motion)
		var trace := _trace_reaction(rig, motion, 310)
		var dead := _snapshot(motion)
		var terminal_position := rig.global_position
		var terminal_joints: Dictionary = rig.diagnostics().joints
		var second_hit := _hit(motion, &"knockdown", Vector2.RIGHT)
		var second_fatal := _hit(motion, &"knockdown", Vector2.RIGHT, true)
		var attack: bool = motion.call(&"request_attack")
		_advance(motion, 40, 1.0, true)
		var terminal := _snapshot(motion)
		var stable: bool = rig.global_position == terminal_position and rig.diagnostics().joints == terminal_joints
		if not ready or not accepted or not dying.fatal or dying.state != &"dying" or dead.state != &"dead" \
				or trace.states != [&"dying", &"dead"] or not trace.locked or trace.y_error > EPSILON \
				or trace.grounded_error > EPSILON or trace.limb_error > EPSILON or not trace.mesh_errors.is_empty() or not trace.grips \
				or events.reactions.size() != 1 or events.impacts.size() > 1 or not stable \
				or second_hit or second_fatal or attack or terminal.state != &"dead" or terminal.can_control:
			errors.append([from, ready, accepted, dying.state, dead.state, trace, events, stable])
		motion.call(&"reset")
		var reset := _snapshot(motion)
		if reset.state != &"idle" or reset.fatal or not reset.can_control or reset.visual_height > EPSILON \
				or rig.global_position != terminal_position:
			errors.append([from, "reset", reset.state, rig.global_position])
		rig.free()
	_expect(errors.is_empty(), "Fatal hits preempt every live state, settle into terminal death and require reset", errors.slice(0, 5))


func _enter_state(motion: RefCounted, state: StringName) -> bool:
	match state:
		&"idle":
			return true
		&"walk", &"run":
			_advance(motion, 38, 1.0, state == &"run")
		&"attack":
			motion.call(&"request_attack", &"horizontal", &"near")
		&"hit_reaction", &"stagger", &"ground_knockback", &"airborne_knockback":
			_hit(motion, state, Vector2.RIGHT)
		_:
			_hit(motion, &"knockdown", Vector2.RIGHT)
	return _wait_for(motion, state, 260)


func _check_thrust_authoring(attack_script: Script) -> void:
	for side: StringName in SIDES:
		var fixture := _add_fighter()
		var rig: EmberGuard = fixture.rig
		rig.equip_hand(&"near", &"falchion" if side == &"near" else &"")
		rig.equip_hand(&"far", &"falchion" if side == &"far" else &"")
		var base := rig.motion_base_pose()
		rig.apply_motion_pose(base)
		var baseline := _limb_spans(rig.diagnostics())
		var neutral_tip := rig.weapon_segment(side)[1].x
		var timing: Dictionary = attack_script.call(&"profile", &"thrust", side, &"sword")
		var active: Vector2 = timing.active
		var preparation := 1.0
		var extension := 0.0
		var reach := 0.0
		var preserved := true
		for index in ceili(float(timing.duration) / STEP):
			var time := index * STEP
			var pose: Dictionary = attack_script.call(&"sample", &"thrust", side, time, base, &"sword")
			rig.apply_motion_pose(pose)
			var view := rig.diagnostics()
			var spans := _limb_spans(view)
			var arm_offset := 0 if side == &"near" else 2
			var shoulder: Vector2 = view.joints[_side_id(side, "upper_arm")]
			var wrist: Vector2 = view.joints[_side_id(side, "hand")]
			var fraction := wrist.distance_to(shoulder) / (spans[arm_offset] + spans[arm_offset + 1])
			preserved = preserved and _span_error(baseline, spans) <= EPSILON and _grips_match(rig, view)
			if time < active.x:
				preparation = minf(preparation, fraction)
			elif time <= active.y:
				extension = maxf(extension, fraction)
				reach = maxf(reach, rig.weapon_segment(side)[1].x - neutral_tip)
		_expect(preserved and preparation < 0.88 and extension > 0.95 and extension <= 1.001 and reach > 18.0,
			"The %s Thrust retracts, extends within the real arm length and gains active blade reach" % side,
			[preparation, extension, reach])
		rig.free()


func _check_expression_registration() -> void:
	var fixture := _add_fighter()
	var rig: EmberGuard = fixture.rig
	var base := rig.motion_base_pose()
	var head := rig.get_part(&"head")
	var registration := head.global_transform
	var neutral := head.texture
	var applied: Array[Texture2D] = []
	var consistent := true
	for expression: StringName in [&"neutral", &"effort", &"pain", &"closed"]:
		var pose := base.merged({&"expression": expression}, true)
		rig.apply_motion_pose(pose)
		consistent = consistent and rig.diagnostics().expression == expression \
			and head.texture.get_size() == neutral.get_size() and head.global_transform.is_equal_approx(registration)
		if not applied.has(head.texture):
			applied.append(head.texture)
	var replacement := ImageTexture.create_from_image(neutral.get_image())
	var swapped := rig.set_part_texture(&"head", replacement)
	rig.apply_motion_pose(base.merged({&"expression": &"pain"}, true))
	_expect(consistent and applied.size() == 4 and swapped and head.texture == replacement,
		"Four painted expressions share the approved head registration and respect a custom texture", applied.size())
	rig.free()


func _check_training_yard() -> void:
	var scene := load(YARD_PATH) as PackedScene
	if scene == null:
		_expect(false, "Training Yard scene with a second Ember Guard loads")
		return
	var yard := scene.instantiate() as Node2D
	var ready := yard.has_method(&"set_training_target") and yard.has_method(&"set_training_health") \
		and yard.has_method(&"set_reaction_preset") and yard.has_method(&"reset_training")
	_expect(ready, "Training Yard exposes the real second-character damage path")
	if not ready:
		yard.free()
		return
	yard.set(&"effects_enabled", false)
	root.add_child(yard)
	yard.set_physics_process(false)
	await process_frame
	var attacker := yard.get(&"guard") as EmberGuard
	var defender := yard.get(&"opponent") as EmberGuard
	var opponent_motion := yard.get(&"opponent_motion") as RefCounted
	var player_motion := yard.get(&"motion") as RefCounted
	if attacker == null or defender == null or opponent_motion == null or player_motion == null:
		_expect(false, "Training Yard starts both characters and motion controllers")
		yard.free()
		return
	var damages: Array[Dictionary] = []
	var floor_events: Array[Dictionary] = []
	var sounds: Array[StringName] = []
	yard.connect(&"damage_event", func(target: StringName, kind: StringName, direction: Vector2, amount: int, fatal: bool) -> void:
		damages.append({"target": target, "kind": kind, "direction": direction, "amount": amount, "fatal": fatal,
			"active": _snapshot(player_motion).active, "hitstop": _snapshot(opponent_motion).hitstop}))
	yard.connect(&"ground_contact", func(target: StringName, position: Vector2, fatal: bool) -> void:
		floor_events.append({"target": target, "position": position, "fatal": fatal}))
	yard.connect(&"sound_event", func(id: StringName, _position: Vector2) -> void: sounds.append(id))
	yard.call(&"set_training_target", &"opponent")
	yard.call(&"set_reaction_preset", &"hit_reaction")
	yard.call(&"set_training_health", &"opponent", 100)
	defender.position = attacker.position + Vector2(350.0, 0.0)
	var missed: bool = yard.call(&"request_attack", &"horizontal", &"near")
	var before: Dictionary = yard.call(&"snapshot")
	var missed_states := _run_yard(yard, 70)
	var after: Dictionary = yard.call(&"snapshot")
	_expect(missed and damages.is_empty() and floor_events.is_empty() and after.opponent_health == before.opponent_health \
		and missed_states.opponent == [&"idle"] and missed_states.pause <= 0.0 and sounds == [&"attack_swing"],
		"A real attack outside opponent range causes no reaction, damage or hitstop", missed_states)

	var modes := [
		[&"hit_reaction", 100, [&"idle", &"hit_reaction", &"idle"], false],
		[&"knockdown", 100, [&"idle", &"airborne_knockback", &"knockdown", &"grounded", &"get_up", &"idle"], false],
		[&"hit_reaction", 1, [&"idle", &"dying", &"dead"], true],
	]
	for test: Array in modes:
		yard.call(&"reset_training", &"both")
		yard.call(&"set_training_target", &"opponent")
		yard.call(&"set_reaction_preset", test[0])
		yard.call(&"set_training_health", &"opponent", test[1])
		defender.position = attacker.position + Vector2(76.0, 0.0)
		damages.clear()
		floor_events.clear()
		sounds.clear()
		var attacked: bool = yard.call(&"request_attack", &"horizontal", &"near")
		var result := _run_yard(yard, 175)
		var end: Dictionary = yard.call(&"snapshot")
		var damage: Dictionary = damages[0] if damages.size() == 1 else {}
		var impulse: Vector2 = damage.get("direction", Vector2.ZERO)
		var impact_ok := floor_events.is_empty() if test[0] == &"hit_reaction" and not test[3] else floor_events.size() == 1
		var supported_sounds := [&"attack_swing", &"attack_impact"]
		if floor_events.size() == 1:
			impact_ok = impact_ok and floor_events[0].target == &"opponent" and floor_events[0].fatal == test[3]
			supported_sounds.append(&"ground_impact")
		_expect(attacked and result.opponent == test[2] and damage.get("target") == &"opponent"
			and damage.get("fatal") == test[3] and damage.get("active", false) and damage.get("hitstop", 0.0) > 0.0
			and impulse.x > 0.0 and end.opponent_health < int(test[1]) and impact_ok and sounds == supported_sounds,
			"Confirmed Training Yard contact from the live blade produces %s once" % ("terminal death" if test[3] else test[0]),
			[result, damages, floor_events, end.opponent_health])
		if test[3]:
			var repeat: bool = yard.call(&"apply_training_hit", &"opponent", &"death", Vector2.RIGHT)
			_expect(not repeat and damages.size() == 1, "A second confirmed damage request leaves the dead opponent terminal")
	yard.call(&"reset_training", &"both")
	var restored: Dictionary = yard.call(&"snapshot")
	_expect(restored.opponent_state == &"idle" and restored.opponent_health > 0 and restored.player_health > 0,
		"Training Yard reset restores the defeated opponent and player", restored)
	yard.free()


func _run_yard(yard: Node2D, ticks: int) -> Dictionary:
	var result := {"opponent": [], "pause": 0.0}
	var opponent_motion := yard.get(&"opponent_motion") as RefCounted
	for index in ticks:
		var state: Dictionary = yard.call(&"snapshot")
		if result.opponent.is_empty() or result.opponent.back() != state.opponent_state:
			result.opponent.append(state.opponent_state)
		result.pause = maxf(result.pause, maxf(state.hitstop, _snapshot(opponent_motion).hitstop))
		yard.call(&"tick", YARD_STEP, 0.0, false)
	return result


func _add_fighter(position := GROUND) -> Dictionary:
	var rig := RIG.instantiate() as EmberGuard
	rig.position = position
	root.add_child(rig)
	return {"rig": rig, "motion": _motion_script.new(rig)}


func _observe_reaction(motion: RefCounted) -> Dictionary:
	var events := {"reactions": [], "impacts": []}
	motion.connect(&"reaction_started", func(state: StringName, direction: Vector2, fatal: bool) -> void:
		events.reactions.append([state, direction, fatal]))
	motion.connect(&"ground_impact", func(position: Vector2, fatal: bool) -> void:
		events.impacts.append({"position": position, "fatal": fatal}))
	return events


func _hit(motion: RefCounted, kind: StringName, direction: Vector2, fatal: bool = false) -> bool:
	return motion.call(&"receive_hit", _profile_script.call(&"preset", kind), direction, fatal)


func _wait_for(motion: RefCounted, state: StringName, ticks: int, axis := 0.0, running := false) -> bool:
	for index in ticks:
		if _snapshot(motion).state == state:
			return true
		_advance(motion, 1, axis, running)
	return _snapshot(motion).state == state


func _snapshot(motion: RefCounted) -> Dictionary:
	return motion.call(&"snapshot")


func _advance(motion: RefCounted, ticks: int, axis := 0.0, running := false) -> void:
	for index in ticks:
		motion.call(&"advance", STEP, axis, running, BOUNDS)


func _painted_floor(rig: EmberGuard) -> float:
	var bottom := -INF
	for id: StringName in [&"head", &"neck", &"torso", &"pelvis"]:
		var paint := rig.get_part(id)
		var spec := rig.module_spec(id)
		for pixel: Vector2 in spec.get("contact_outline_px", [spec.pivot_px]):
			bottom = maxf(bottom, rig.to_local(paint.to_global(paint.offset + pixel)).y)
	for side: StringName in SIDES:
		var spec := rig.module_spec(LOWER_LEGS.part_id(side))
		for pixel: Vector2 in spec.contact_outline_px:
			bottom = maxf(bottom, rig.lower_leg_point(side, pixel).y)
	return bottom


func _grips_match(rig: EmberGuard, view: Dictionary) -> bool:
	for side: StringName in SIDES:
		var hand: Dictionary = view.hands[side]
		if hand.anatomical_hand != (&"right" if side == &"near" else &"left"):
			return false
		var palm := rig.get_part(_side_id(side, "hand"))
		var item := rig.get_part(_side_id(side, "item"))
		var fingers := rig.get_part(_side_id(side, "fingers"))
		var thumb := rig.get_part(_side_id(side, "thumb"))
		if rig.held_item(side).is_empty():
			if item.visible or fingers.visible or thumb.visible:
				return false
			continue
		var marker := rig.get_grip_point(side)
		var registration := rig.module_spec(_side_id(side, "item"))
		var item_frame := rig.global_transform.affine_inverse() * item.global_transform
		if item.global_position.distance_to(marker.global_position) > EPSILON \
				or rig.to_global(hand.grip).distance_to(marker.global_position) > EPSILON \
				or not palm.global_transform.is_equal_approx(fingers.global_transform) \
				or not palm.global_transform.is_equal_approx(thumb.global_transform) \
				or not is_equal_approx(item_frame.x.length(), registration.units_per_px) \
				or not is_equal_approx(item_frame.y.length(), registration.units_per_px) \
				or not (palm.get_index() < item.get_index() and item.get_index() < fingers.get_index()):
			return false
		for point: Vector2 in rig.weapon_segment(side):
			if rig.to_local(point).y > EPSILON:
				return false
		if hand.thumb_order == &"behind_item":
			if not (palm.get_index() < thumb.get_index() and thumb.get_index() < item.get_index()):
				return false
		elif hand.thumb_order != &"in_front_of_item" or fingers.get_index() >= thumb.get_index():
			return false
	return true


func _guard_error(before: Dictionary, after: Dictionary) -> float:
	var error := 0.0
	for key: StringName in before.joints:
		var start: Vector2 = before.joints[key]
		error = maxf(error, start.distance_to(after.joints[key]))
	return error


func _limb_spans(view: Dictionary) -> PackedFloat32Array:
	var spans := PackedFloat32Array()
	for link: Array in LIMB_LINKS:
		var start: Vector2 = view.joints[link[0]]
		spans.append(start.distance_to(view.joints[link[1]]))
	return spans


func _span_error(expected: PackedFloat32Array, actual: PackedFloat32Array) -> float:
	var error := 0.0
	for index in expected.size():
		error = maxf(error, absf(expected[index] - actual[index]))
	return error


func _side_id(side: StringName, suffix: String) -> StringName:
	return StringName("%s_%s" % [side, suffix])


func _expect(condition: bool, description: String, details: Variant = null) -> void:
	_checks += 1
	if condition:
		print("PASS ", description)
		return
	_failures += 1
	push_error("FAIL %s%s" % [description, " · %s" % str(details) if details != null else ""])

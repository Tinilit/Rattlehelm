extends SceneTree
## Measure Smith's complete run cycle after retargeting and the foot locks.

const GUARD := preload("res://actors/ember_guard/EmberGuard.tscn")
const MOTION := preload("res://actors/ember_guard/guard_motion.gd")
const GAIT := preload("res://actors/ember_guard/guard_locomotion.gd")
const DT := 1.0 / 120.0
const SPEED := 1.35
# Distance from the waist to the collar and from each shoulder to the cap
# on drawings 03, 09 and 14, in the same pixel space as Smith's joints.
const TUNIC_EXTENTS := {
	&"hauberk": Vector3(146, 30, 37),
	&"scale": Vector3(134, 46, 40),
	&"blacksteel": Vector3(138, 45, 39),
}

var rig: EmberGuard
var errors := {}
var outlines := {}


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok and not errors.has(label):
		errors[label] = true
		push_error(label)


func _run() -> void:
	_check_armor_height()
	rig = GUARD.instantiate()
	root.add_child(rig)
	_check(rig.set_body_type(&"smith"), "Switch to Smith")
	for facing: int in [1, -1]:
		_check_shirt(facing)
		_check_cuirass_fit(facing)
		_check_pauldron(facing)
		_check_armored_transition(facing)
		_check_relaxed_arms(facing)
		_cycle(facing, &"dagger", &"relaxed")
		_cycle(facing, &"dagger", &"combat")
		_cycle(facing, &"pistol", &"combat")
		_cycle(facing, &"", &"relaxed")
		_cycle(facing, &"rifle", &"combat")
		_cycle(facing, &"greatsword", &"combat")
		_cycle(facing, &"greatsword", &"relaxed")
		_jump_grips(facing)
	rig.free()
	print("Smith run failures: ", errors.size())
	quit(int(not errors.is_empty()))


func _check_armor_height() -> void:
	# Hold the pose still while swapping individual slots. Crests and horns
	# can add height to a helmet, but the skull and eyes stay in place.
	var actor := GUARD.instantiate() as EmberGuard
	root.add_child(actor)
	actor.plain_clothes = true
	var head := actor.get_part(&"head")
	var eye: Vector2 = EmberGuard.HEAD_EQUIPMENT.registration(actor.equipped_head()).near_eye_px
	for body: StringName in [&"smith", &"ember_guard"]:
		actor.set_body_type(body)
		actor.equip_armor(&"")
		actor.equip_leg_set(&"")
		actor.equip_helmet(&"")
		var motion := MOTION.new(actor, &"relaxed")
		motion.reset(1)
		var skull := head.global_position
		var gaze := head.to_global(head.offset + eye)
		for kit in actor.armor_ids():
			actor.equip_armor(kit)
			_check(head.global_position.distance_to(skull) < 0.01, "%s %s keeps skull height" % [body, kit])
			actor.equip_leg_set(kit)
			actor.equip_helmet(EmberGuard.HELMET_EQUIPMENT.for_armor(kit))
			_check(head.global_position.distance_to(skull) < 0.01, "%s %s keeps height in boots" % [body, kit])
			# Smith's Forge helm replaces the head texture entirely.
			if not EmberGuard.HELMET_EQUIPMENT.closed(actor.helmet_id()):
				_check(head.to_global(head.offset + eye).distance_to(gaze) < 0.01,
					"%s %s keeps eye level with a helmet" % [body, kit])
			actor.equip_helmet(&"")
			_check(head.to_global(head.offset + eye).distance_to(gaze) < 0.01,
				"%s %s keeps eye level without a helmet" % [body, kit])
	actor.free()


func _outline(texture: Texture2D) -> Array:
	if not outlines.has(texture):
		var mask := BitMap.new()
		mask.create_from_image_alpha(texture.get_image(), 0.4)
		outlines[texture] = mask.opaque_to_polygons(Rect2i(Vector2i.ZERO, mask.get_size()), 0.5)
	return outlines[texture]


func _back_edge(part: StringName, height: float) -> float:
	# Sample both outlines at the same height. The cuff and hand swing
	# farther back than the shoulder and must not mask a bulge behind it.
	var sprite := rig.get_part(part)
	var local := (rig.global_transform.affine_inverse() * sprite.global_transform).translated_local(sprite.get_rect().position)
	var edge := INF
	for polygon: PackedVector2Array in _outline(sprite.texture):
		var a := local * polygon[-1]
		for point in polygon:
			var b := local * point
			if (a.y <= height) != (b.y <= height):
				edge = minf(edge, lerpf(a.x, b.x, (height - a.y) / (b.y - a.y)))
			a = b
	_check(is_finite(edge), "Visible silhouette for %s" % part)
	return edge


func _check_shirt(facing: int) -> void:
	for item: StringName in [&"", &"dagger", &"falchion"]:
		rig.equip_hand(&"near", item)
		var motion := MOTION.new(rig, &"relaxed")
		motion.configure_player(SPEED, .18, .6, 920)
		motion.reset(facing)
		var swing := Vector2(INF, -INF)
		for frame in 100:
			motion.advance(DT, 0 if frame < 45 else facing, frame >= 45)
			var shoulder: Vector2 = rig.diagnostics().joints.near_upper_arm
			for height: float in [shoulder.y - 5.0, shoulder.y]:
				var overlap := _back_edge(&"torso", height) - _back_edge(&"near_upper_arm", height)
				_check(overlap >= -0.5 and overlap < 8.0, "Flush shirt shoulder / %s" % item)
			if frame >= 55:
				var reach := rig.to_local(rig.get_grip_point(&"near").global_position).x - shoulder.x
				swing.x = minf(swing.x, reach)
				swing.y = maxf(swing.y, reach)
		_check(swing.y - swing.x > 8.0, "Free main arm swing / %s" % item)
	_check(rig.equip_armor(&"forge"), "Equip the broad shoulder")
	var y: float = rig.diagnostics().joints.near_upper_arm.y
	_check(_back_edge(&"near_pauldron", y) < _back_edge(&"torso", y), "Armor retains its broad shoulder")
	rig.equip_armor(&"")


func _reach(part: StringName, direction: Vector2) -> float:
	# Measure opaque paint from its joint, ignoring transparent canvas margins.
	var sprite := rig.get_part(part)
	var local := rig.global_transform.affine_inverse() * sprite.global_transform
	var extent := -INF
	for polygon: PackedVector2Array in _outline(sprite.texture):
		for point in polygon:
			extent = maxf(extent, direction.dot(local.basis_xform(point + sprite.offset)))
	return extent


func _check_cuirass_fit(facing: int) -> void:
	var reference := {}
	var heights := Vector3.ZERO
	for kit: StringName in [&"forge", &"grove", &"frostfang", &"hauberk", &"scale", &"blacksteel", &"bone"]:
		_check(rig.equip_armor(kit) and rig.equip_hand(&"near", &"greatsword"), "Fit " + kit)
		var motion := MOTION.new(rig, &"combat")
		motion.reset(facing)
		var j: Dictionary = rig.diagnostics().joints
		var up: Vector2 = j.torso.direction_to(j.neck)
		var fit := Vector3(
			_reach(&"torso", up), _reach(&"near_pauldron", up), _reach(&"far_pauldron", up))
		if kit == &"forge":
			reference = j
			heights = fit
		var target: Vector3 = TUNIC_EXTENTS[kit] * EmberGuard.SMITH.UNIT if TUNIC_EXTENTS.has(kit) else heights
		var delta := (fit - target).abs()
		_check(delta.x < 1.0 and delta.y < 2.0 and delta.z < 2.0, "%s matches collar and cap heights %s" % [kit, delta])
		for joint in [&"near_upper_arm", &"far_upper_arm", &"neck", &"head", &"near_hand", &"far_hand"]:
			_check(j[joint].distance_to(reference[joint]) < 0.01, "%s keeps Forge joint %s" % [kit, joint])
		_check(rig.get_part(&"neck").visible == (kit == &"forge"), "%s shows just its own collar" % kit)
		_check(motion.request_attack(&"heavy"), "Swing with " + kit)
		var head := rig.get_part(&"head")
		var chest := rig.get_part(&"torso")
		_check((chest.material != null) == (kit == &"hauberk"), "%s uses its own collar edge" % kit)
		for frame in 120:
			motion.advance(DT, facing if frame >= 85 else 0, frame >= 85)
			if kit == &"scale":
				var cap := rig.get_part(&"near_pauldron")
				_check(cap.get_index() > rig.get_part(&"near_upper_arm").get_index()
					and cap.get_index() < head.get_index(), "Scales stay over the sleeve and under the jaw")
			# Check the seam between the jaw and the painted collar as the head tilts.
			for step in 13:
				var point := head.global_position.lerp(chest.global_position, step / 48.0)
				_check(head.is_pixel_opaque(head.to_local(point)) or chest.is_pixel_opaque(chest.to_local(point)),
					"%s covers the neck during the swing and run" % kit)
			for side in EmberGuard.SIDES:
				_check_cap(side, kit)
				if TUNIC_EXTENTS.has(kit):
					var arm := rig.get_part(side + "_forearm")
					var hand := rig.get_part(side + "_hand")
					var cuff := rig.get_part(side + "_bracer")
					for distance in [0.0, 0.1, 0.2]:
						var wrist := hand.global_position.lerp(arm.global_position, distance)
						_check(arm.is_pixel_opaque(arm.to_local(wrist)) or cuff.is_pixel_opaque(cuff.to_local(wrist)),
							"%s %s covers the wrist as the hand turns" % [kit, side])
	rig.equip_hand(&"near", &"")
	rig.equip_armor(&"")


func _check_cap(side: StringName, kit: StringName) -> float:
	var sleeve := rig.get_part(side + "_upper_arm")
	var plate := rig.get_part(side + "_pauldron")
	var joint := sleeve.global_position
	var offset := rig.to_local(plate.global_position) - rig.to_local(joint)
	var angle := rig.get_part(&"torso").global_transform.x.angle_to(plate.global_transform.x)
	_check(plate.visible and offset.length() <= 2.5 and plate.is_pixel_opaque(plate.to_local(joint)),
		"%s %s covers the shoulder throughout the movement" % [kit, side])
	_check(absf(angle) < deg_to_rad(8.0), "%s %s stays upright on the chest" % [kit, side])
	return angle


func _check_pauldron(facing: int) -> void:
	_check(rig.equip_armor(&"forge"), "Equip Forge for the arm sweep")
	var sleeve := rig.get_part(&"near_upper_arm")
	var cap := rig.get_part(&"near_pauldron")
	for weapon: StringName in [&"pistol", &"greatsword"]:
		_check(rig.equip_hand(&"near", weapon), "Equip " + weapon)
		var motion := MOTION.new(rig, &"combat")
		motion.reset(facing)
		var previous := _check_cap(&"near", &"forge")
		var span := Vector2(previous, previous)
		var separation := 0.0
		for frame in 200:
			if frame == 60:
				if weapon == &"pistol":
					_check(motion.request_shot(), "Raise the pistol")
				else:
					_check(motion.request_attack(&"heavy"), "Swing overhead")
			motion.advance(DT, facing if frame < 48 else 0, frame < 48)
			var angle := _check_cap(&"near", &"forge")
			_check(absf(angle - previous) < deg_to_rad(2), "No abrupt plate rotation / %s" % weapon)
			previous = angle
			span.x = minf(span.x, angle)
			span.y = maxf(span.y, angle)
			separation = maxf(separation, absf(sleeve.global_transform.x.angle_to(cap.global_transform.x)))
		_check(span.y - span.x > deg_to_rad(1), "Plate yields to the arm / %s" % weapon)
		_check(separation > deg_to_rad(45), "The sleeve swings freely beneath the plate / %s" % weapon)
	# Interrupt a high windup. Repainting the guard alone must not advance
	# time, and doubling the frame rate must not change the settling time.
	var motion := MOTION.new(rig, &"combat")
	var halfway := 0.0
	for hz in [60, 120]:
		motion.reset(facing)
		var rest := cap.global_position.distance_to(sleeve.global_position)
		_check(motion.request_attack(&"heavy"), "Begin high windup")
		motion.advance(0.32, 0, false)
		var raised := cap.global_position.distance_to(sleeve.global_position)
		rig.apply_motion_pose(rig.motion_base_pose())
		_check(raised > rest + 0.5 and absf(cap.global_position.distance_to(sleeve.global_position) - raised) < 0.01,
			"Plate retains lift when the arm drops")
		for frame in int(hz * 0.1):
			rig.advance_pauldrons(1.0 / hz)
		var settling := cap.global_position.distance_to(sleeve.global_position)
		_check(settling > rest + 0.1 and settling < raised - 0.1, "Gradual return to rest")
		if hz == 60:
			halfway = settling
		else:
			_check(absf(settling - halfway) < 0.01, "Equal settling at 60 and 120 Hz")
		rig.advance_pauldrons(0.8)
		_check(absf(cap.global_position.distance_to(sleeve.global_position) - rest) < 0.01, "Plate settles")
	rig.equip_armor(&"")


func _check_armored_transition(facing: int) -> void:
	# The wide armored shoulders used to force the hilt to jump between two
	# IK solutions halfway through the run-to-guard blend.
	_check(rig.equip_armor(&"bone") and rig.equip_leg_set(&"grove"), "Mixed equipment for transitions")
	for weapon: StringName in [&"greatsword", &"battle_axe", &"rifle"]:
		_check(rig.equip_hand(&"near", weapon), "Equip " + weapon)
		var motion := MOTION.new(rig, &"relaxed")
		motion.configure_player(SPEED, .18, .6, 640)
		motion.reset(facing)
		for frame in 90:
			motion.advance(DT, facing if frame >= 30 else 0, frame >= 30)
		for stance: StringName in [&"combat", &"relaxed"]:
			_check(motion.set_stance(stance), "Enter " + stance)
			var previous := rig.to_local(rig.two_hand_socket(&"near"))
			for frame in 55:
				motion.advance(DT, 0, false)
				var hilt := rig.to_local(rig.two_hand_socket(&"near"))
				_check(hilt.distance_to(previous) < 5.0, "Continuous hilt / %s / %s" % [weapon, stance])
				previous = hilt
				for side in EmberGuard.SIDES:
					_check(rig.two_hand_socket(side).distance_to(rig.get_grip_point(side).global_position) < .06,
						"Both grips stay on %s during %s" % [weapon, stance])
					_check_cap(side, &"bone")
					var paint := rig.get_part(side + "_bracer")
					var limb := rig.get_part(side + "_forearm")
					_check(paint.visible and paint.global_transform.is_equal_approx(limb.global_transform)
						and paint.offset == limb.offset, "Bracer follows %s / %s" % [side, weapon])
	rig.equip_armor(&"")
	rig.equip_leg_set(&"")


func _jump_grips(facing: int) -> void:
	# Exercise takeoff from different points in the relaxed run cycle.
	for offset in range(0, 48, 4):
		var motion := MOTION.new(rig, &"relaxed")
		motion.configure_player(SPEED, .18, .6, 920)
		motion.reset(facing)
		for frame in 24 + offset:
			motion.advance(DT, facing, true)
		_check(motion.request_jump(Vector2(facing, 0), true), "Jump from stride")
		for frame in 18:
			motion.advance(DT, facing, true)
			for side: StringName in EmberGuard.SIDES:
				_check(rig.two_hand_socket(side).distance_to(rig.get_grip_point(side).global_position) < .06,
					"%s grip at takeoff, offset %d" % [side, offset])


func _check_relaxed_arms(facing: int) -> void:
	for item in [&"", &"dagger", &"falchion"]:
		_check(rig.equip_hand(&"near", item), "Equip for relaxed swing")
		var motion := MOTION.new(rig, &"relaxed")
		motion.configure_player(SPEED, .18, .6, 920)
		motion.reset(facing)
		for running in [false, true]:
			var label := "%s / %s / %d" % [item, "run" if running else "walk", facing]
			var bend := Vector2(INF, -INF)
			var least_offhand_bend := INF
			for frame in 96:
				motion.advance(DT, facing, running)
				if frame < 18:
					continue
				var joints: Dictionary = rig.diagnostics().joints
				var upper: Vector2 = joints.near_forearm - joints.near_upper_arm
				var lower: Vector2 = joints.near_hand - joints.near_forearm
				var angle := -rad_to_deg(upper.angle_to(lower))
				bend.x = minf(bend.x, angle)
				bend.y = maxf(bend.y, angle)
				var far_upper: Vector2 = joints.far_forearm - joints.far_upper_arm
				var far_lower: Vector2 = joints.far_hand - joints.far_forearm
				least_offhand_bend = minf(least_offhand_bend, -rad_to_deg(far_upper.angle_to(far_lower)))
			_check(bend.x > 36 and bend.y < 58 and bend.y - bend.x > 4,
				"Relaxed main elbow stays bent through the stride " + label)
			_check(least_offhand_bend > 49 and least_offhand_bend < 53,
				"Empty offhand stays softly bent at full swing " + label)


func _cycle(facing: int, weapon: StringName, stance: StringName) -> void:
	var label := "%s / %s / %d" % [weapon, stance, facing]
	_check(rig.equip_hand(&"near", weapon), "Equip " + label)
	var motion := MOTION.new(rig, stance)
	motion.configure_player(SPEED, .18, .6, 920)
	motion.reset(facing)
	motion.advance(.2, 0, false)
	var free := rig.two_handed_item().is_empty()
	var start := rig.diagnostics()
	var sash := rig.get_part(&"belt")
	var last_hand: Vector2 = start.hands.far.grip
	var hips := Vector2(INF, -INF)
	var reach := Vector2(INF, -INF)
	var anchors := {}
	if free:
		_check(last_hand.x < 36.0, "Offhand rests beside the hip " + label)
	for frame in 78:
		motion.advance(DT, facing, true)
		var pose := rig.diagnostics()
		var j: Dictionary = pose.joints
		var hand: Vector2 = pose.hands.far.grip
		for thigh in [&"near_thigh", &"far_thigh"]:
			var socket := sash.to_local(rig.to_global(j[thigh]))
			_check(sash.visible and sash.get_index() > rig.get_part(thigh).get_index()
				and sash.is_pixel_opaque(socket) and sash.is_pixel_opaque(socket + Vector2.DOWN * 40),
				"Sash covers both thigh seams throughout the stride " + label)
		# Two-handed guard starts with the feet wider and the hips already low.
		_check(j.pelvis.y < maxf(start.joints.pelvis.y + 1.25, -54.5), "No squat on acceleration " + label)
		if free:
			_check(hand.distance_to(last_hand) < 6.5, "Smooth offhand entry " + label)
			last_hand = hand
		if frame < 12:
			continue
		var lean := rad_to_deg(Vector2.UP.angle_to(j.neck - j.torso))
		_check(lean > 3.0 and lean < 8.0, "Small forward lean " + label)
		hips.x = minf(hips.x, j.pelvis.y)
		hips.y = maxf(hips.y, j.pelvis.y)
		if free:
			var upper: Vector2 = j.far_forearm - j.far_upper_arm
			var lower: Vector2 = j.far_hand - j.far_forearm
			var bend := -rad_to_deg(upper.angle_to(lower))
			_check(bend > 49 and bend < 59, "Soft elbow throughout the swing " + label)
			_check(absf(lower.angle_to(hand - j.far_hand)) < .04, "Straight wrist " + label)
			reach.x = minf(reach.x, hand.x)
			reach.y = maxf(reach.y, hand.x)
		else:
			for side: StringName in EmberGuard.SIDES:
				_check(rig.two_hand_socket(side).distance_to(rig.get_grip_point(side).global_position) < .06,
					"Support hand stays on the weapon " + label)
		for foot: Dictionary in pose.contacts:
			if not foot.planted:
				anchors.erase(foot.side)
				continue
			var point := rig.to_global(foot.support_point)
			_check(point.distance_to(anchors.get(foot.side, point)) < .04, "No support slip " + label)
			anchors[foot.side] = point
	_check(hips.y < -55 and hips.y - hips.x < 1.5, "Gentle vertical travel " + label)
	if free:
		_check(reach.y <= 34 and reach.x < 17 and reach.y - reach.x > 16, "Sweep back to low carry " + label)
	_check(absf(motion.snapshot().plane_velocity.x - facing * GAIT.RUN_SPEED * SPEED) < .1,
		"Run speed preserved " + label)
	if free:
		for frame in 130:
			motion.advance(DT, facing if frame < 95 else 0, false)
			var hand := rig.to_local(rig.get_grip_point(&"far").global_position)
			_check(hand.x < 37 and hand.distance_to(last_hand) < 6.5, "Low offhand through walk and stop " + label)
			last_hand = hand

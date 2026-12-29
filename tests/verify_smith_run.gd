extends SceneTree
## Measure Smith's complete run cycle after retargeting and the foot locks.

const GUARD := preload("res://actors/ember_guard/EmberGuard.tscn")
const MOTION := preload("res://actors/ember_guard/guard_motion.gd")
const GAIT := preload("res://actors/ember_guard/guard_locomotion.gd")
const DT := 1.0 / 120.0
const SPEED := 1.35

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
	rig = GUARD.instantiate()
	root.add_child(rig)
	_check(rig.set_body_type(&"smith"), "Switch to Smith")
	for facing: int in [1, -1]:
		_check_shirt(facing)
		_check_cuirass_fit(facing)
		_check_pauldron(facing)
		_check_armored_transition(facing)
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
	for kit: StringName in [&"forge", &"grove", &"frostfang", &"bone"]:
		_check(rig.equip_armor(kit) and rig.equip_hand(&"near", &"greatsword"), "Fit " + kit)
		var motion := MOTION.new(rig, &"combat")
		motion.reset(facing)
		var j: Dictionary = rig.diagnostics().joints
		# Forge's far cap is painted into its sleeve.
		var fit := Vector3(
			_reach(&"torso", j.torso.direction_to(j.neck)),
			_reach(&"near_pauldron", j.near_forearm.direction_to(j.near_upper_arm)),
			_reach(&"far_upper_arm" if kit == &"forge" else &"far_pauldron", j.far_forearm.direction_to(j.far_upper_arm)))
		if kit == &"forge":
			reference = j
			heights = fit
			continue
		var delta := (fit - heights).abs()
		_check(delta.x < 1.0 and delta.y < 2.0 and delta.z < 2.0, "%s matches Forge collar and cap heights %s" % [kit, delta])
		for joint in [&"near_upper_arm", &"far_upper_arm", &"neck", &"head", &"near_hand", &"far_hand"]:
			_check(j[joint].distance_to(reference[joint]) < 0.01, "%s keeps Forge joint %s" % [kit, joint])
		_check(not rig.get_part(&"neck").visible, "%s shows its own collar without a second neckline" % kit)
		_check(motion.request_attack(&"heavy"), "Swing with " + kit)
		var head := rig.get_part(&"head")
		var chest := rig.get_part(&"torso")
		for frame in 120:
			motion.advance(DT, facing if frame >= 85 else 0, frame >= 85)
			# Check the seam between the jaw and the painted collar as the head tilts.
			for step in 13:
				var point := head.global_position.lerp(chest.global_position, step / 48.0)
				_check(head.is_pixel_opaque(head.to_local(point)) or chest.is_pixel_opaque(chest.to_local(point)),
					"%s covers the neck during the swing and run" % kit)
			for side in EmberGuard.SIDES:
				var sleeve := rig.get_part(side + "_upper_arm")
				var cap := rig.get_part(side + "_pauldron")
				_check(cap.visible and cap.offset == sleeve.offset and cap.global_transform.is_equal_approx(sleeve.global_transform),
					"%s %s cap stays on sleeve" % [kit, side])
	rig.equip_hand(&"near", &"")
	rig.equip_armor(&"")


func _check_pauldron(facing: int) -> void:
	_check(rig.equip_armor(&"forge"), "Equip Forge for the arm sweep")
	var sleeve := rig.get_part(&"near_upper_arm")
	var cap := rig.get_part(&"near_pauldron")
	for weapon: StringName in [&"pistol", &"greatsword"]:
		_check(rig.equip_hand(&"near", weapon), "Equip " + weapon)
		var motion := MOTION.new(rig, &"combat")
		motion.reset(facing)
		for frame in 200:
			if frame == 60:
				if weapon == &"pistol":
					_check(motion.request_shot(), "Raise the pistol")
				else:
					_check(motion.request_attack(&"heavy"), "Swing overhead")
			motion.advance(DT, facing if frame < 48 else 0, frame < 48)
			# Compare the paint origins and both axes, not just the shoulder joint.
			var arm := sleeve.global_transform.translated_local(sleeve.get_rect().position)
			var plate := cap.global_transform.translated_local(cap.get_rect().position)
			_check(cap.visible and plate.is_equal_approx(arm), "Pauldron follows the sleeve / %s" % weapon)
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
					for layer: String in ["pauldron", "bracer"]:
						var paint := rig.get_part(side + "_" + layer)
						var limb := rig.get_part(side + ("_upper_arm" if layer == "pauldron" else "_forearm"))
						_check(paint.visible and paint.global_transform.is_equal_approx(limb.global_transform)
							and paint.offset == limb.offset, "%s follows %s / %s" % [layer, side, weapon])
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


func _cycle(facing: int, weapon: StringName, stance: StringName) -> void:
	var label := "%s / %s / %d" % [weapon, stance, facing]
	_check(rig.equip_hand(&"near", weapon), "Equip " + label)
	var motion := MOTION.new(rig, stance)
	motion.configure_player(SPEED, .18, .6, 920)
	motion.reset(facing)
	motion.advance(.2, 0, false)
	var free := rig.two_handed_item().is_empty()
	var start := rig.diagnostics()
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
			_check(bend > 24 and bend < 54, "Soft elbow throughout the swing " + label)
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

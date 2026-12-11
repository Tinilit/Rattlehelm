extends SceneTree

const SCENE_PATH := "res://actors/ember_guard/EmberGuard.tscn"
const ART := preload("res://actors/ember_guard/guard_art.gd")
const GRIP_CHECKS := preload("res://tests/ember_guard_grip_checks.gd")
const CONTACT_TOLERANCE := 0.02
const MAX_FAR_DEPTH := 2.4
const ANGLE_TOLERANCE := 0.25
const APPROVED_WAIST_HEIGHT := 73.348709
const BOOT_ART := {
	&"near_foot": preload("res://actors/ember_guard/art/legs/near-boot.png"),
	&"far_foot": preload("res://actors/ember_guard/art/legs/far-boot.png"),
}
const BOOT_SIZES := {
	&"near_foot": Vector2(30.0, 31.213),
	&"far_foot": Vector2(30.7, 26.355),
}
const BONE_PARENTS := {
	&"Root": &"Skeleton",
	&"Body": &"Root",
	&"Pelvis": &"Body",
	&"Torso": &"Pelvis",
	&"Neck": &"Torso",
	&"Head": &"Neck",
	&"ScarfTail": &"Neck",
	&"NearUpperArm": &"Torso",
	&"NearForearm": &"NearUpperArm",
	&"NearHand": &"NearForearm",
	&"FarUpperArm": &"Torso",
	&"FarForearm": &"FarUpperArm",
	&"FarHand": &"FarForearm",
	&"NearThigh": &"Pelvis",
	&"NearShin": &"NearThigh",
	&"NearFoot": &"NearShin",
	&"FarThigh": &"Pelvis",
	&"FarShin": &"FarThigh",
	&"FarFoot": &"FarShin",
}
const LIMB_ENDS := [
	&"NearForearm", &"NearHand", &"FarForearm", &"FarHand",
	&"NearShin", &"NearFoot", &"FarShin", &"FarFoot",
]
const PART_IDS := [
	&"pelvis", &"torso", &"neck", &"head",
	&"near_upper_arm", &"near_forearm", &"near_hand", &"far_upper_arm", &"far_forearm", &"far_hand",
	&"near_thigh", &"near_shin", &"near_foot", &"far_thigh", &"far_shin", &"far_foot",
	&"weapon", &"near_fingers", &"belt", &"near_pauldron", &"scarf_tail", &"near_bracer", &"far_bracer",
]

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene := load(SCENE_PATH) as PackedScene
	_expect(scene != null, "Ember Guard scene loads from disk")
	if scene == null:
		_finish()
		return
	var rig := scene.instantiate() as Node2D
	root.add_child(rig)
	await process_frame
	var skeleton := rig.get_node_or_null(^"Skeleton") as Skeleton2D
	var painted := rig.get_node_or_null(^"PaintedParts") as Node2D
	_expect(skeleton != null and painted != null, "Skeleton2D and PaintedParts are separate scene branches")
	if skeleton == null or painted == null:
		rig.free()
		_finish()
		return
	var bones := _check_bones(skeleton)
	var parts := _check_parts(rig, painted)
	if bones.has_all(BONE_PARENTS.keys()) and parts.size() == PART_IDS.size():
		await GRIP_CHECKS.new().run(rig, bones, _expect)
		_expect(_moves_independently(bones[&"FarUpperArm"], bones[&"FarHand"], bones[&"NearHand"]),
			"Rotating the far arm leaves the near hand independent")
		_expect(_moves_independently(bones[&"NearThigh"], bones[&"NearFoot"], bones[&"FarFoot"]),
			"Rotating the near thigh leaves the far foot independent")
		_check_poses(rig, bones, parts)
		await _check_driven_paint(rig, bones[&"NearHand"], parts)
		_check_layer_override(rig, bones[&"FarForearm"], parts)
		_check_texture_swap(rig, parts)
		_check_detachable_bracers(rig, bones, parts)
		_check_polish(rig, bones)
	_expect(rig.find_children("*", "AnimationPlayer", true, false).is_empty()
		and rig.find_children("*", "AnimationTree", true, false).is_empty(),
		"Static stance inspection has no animation playback")
	rig.free()
	_finish()


func _check_bones(skeleton: Skeleton2D) -> Dictionary:
	var bones := {}
	var errors := []
	for bone: Bone2D in skeleton.find_children("*", "Bone2D", true, false):
		if bones.has(bone.name):
			errors.append(["duplicate", bone.name])
		bones[bone.name] = bone
	for id: StringName in BONE_PARENTS:
		var bone: Bone2D = bones.get(id)
		if bone == null or bone.get_parent().name != BONE_PARENTS[id]:
			errors.append([id, BONE_PARENTS[id], bone.get_parent().name if bone != null else &"missing"])
	var count := skeleton.get_bone_count()
	_expect(errors.is_empty() and count >= BONE_PARENTS.size(),
		"Skeleton2D contains the authored torso, head and four independent limb chains",
		[count, errors])
	return bones


func _check_parts(rig: Node2D, painted: Node2D) -> Dictionary:
	var parts := {}
	var unique: Array[Texture2D] = []
	for id: StringName in PART_IDS:
		var part := rig.call(&"get_part", id) as Sprite2D
		if part != null and part.texture != null and painted.is_ancestor_of(part) and part.is_visible_in_tree():
			parts[id] = part
			if not unique.has(part.texture):
				unique.append(part.texture)
	_expect(parts.size() == PART_IDS.size() and unique.size() == PART_IDS.size(),
		"Each anatomical module and the weapon has its own visible texture",
		[parts.keys(), unique.size()])
	return parts


func _moves_independently(origin: Bone2D, distal: Bone2D, other: Bone2D) -> bool:
	var fixed_pose := other.global_transform
	var distal_rest := distal.global_position
	var turn := origin.rotation
	origin.rotation += 0.12
	var moved := distal.global_position.distance_to(distal_rest) > CONTACT_TOLERANCE
	var held := other.global_transform.is_equal_approx(fixed_pose)
	origin.rotation = turn
	return moved and held


func _check_poses(rig: Node2D, bones: Dictionary, parts: Dictionary) -> void:
	var stance_count: int = rig.call(&"stance_count")
	rig.call(&"set_stance", 0)
	var baseline := _limb_spans(rig, bones)
	var poses: Array[Dictionary] = []
	var support_errors: Array[int] = []
	var link_errors: Array[int] = []
	var grip_errors: Array[int] = []
	var scale_errors: Array[int] = []
	var wrist: Bone2D = bones[&"NearHand"]
	var socket := wrist.get_node_or_null(^"WeaponSocket") as Marker2D
	var hand: Sprite2D = parts[&"near_hand"]
	var weapon: Sprite2D = parts[&"weapon"]
	var fingers: Sprite2D = parts[&"near_fingers"]
	var grip := socket.get_node_or_null(^"GripPoint") as Marker2D if socket != null else null
	_expect(grip != null, "The near hand carries a WeaponSocket and an explicit GripPoint")
	for index in stance_count:
		rig.call(&"set_stance", index)
		var view: Dictionary = rig.call(&"diagnostics")
		var joints: Dictionary = view.get("joints", {})
		if not joints.is_empty() and not poses.has(joints):
			poses.append(joints.duplicate())
		if not _supports(rig, parts, view):
			support_errors.append(index)
		if not _links_match(baseline, _limb_spans(rig, bones)):
			link_errors.append(index)
		var wraps_grip := hand.get_index() < weapon.get_index() and weapon.get_index() < fingers.get_index()
		if not wraps_grip or not _grip_matches(rig, socket, weapon, hand, view):
			grip_errors.append(index)
		for part: Sprite2D in parts.values():
			if not is_equal_approx(absf(part.scale.x), absf(part.scale.y)):
				scale_errors.append(index)
				break
	_expect(stance_count >= 5 and poses.size() == stance_count,
		"Stance inspection provides at least five different skeletal poses", [stance_count, poses.size()])
	_expect(support_errors.is_empty(), "Both declared foot contacts support every static stance", support_errors)
	_expect(link_errors.is_empty() and scale_errors.is_empty(),
		"Static posing keeps limb links fixed and module scale uniform", [link_errors, scale_errors])
	_expect(grip_errors.is_empty(), "The visible weapon stays registered to its grip in every stance", grip_errors)


func _limb_spans(rig: Node2D, bones: Dictionary) -> PackedFloat32Array:
	var spans := PackedFloat32Array()
	for id: StringName in LIMB_ENDS:
		var distal: Bone2D = bones[id]
		var proximal := distal.get_parent() as Bone2D
		if proximal == null:
			continue
		spans.append(rig.to_local(proximal.global_position).distance_to(rig.to_local(distal.global_position)))
	return spans


func _links_match(expected: PackedFloat32Array, actual: PackedFloat32Array) -> bool:
	if expected.size() != LIMB_ENDS.size() or expected.size() != actual.size():
		return false
	for index in expected.size():
		if expected[index] <= 0.0 or not is_equal_approx(expected[index], actual[index]):
			return false
	return true


func _supports(rig: Node2D, parts: Dictionary, view: Dictionary) -> bool:
	var floor: float = view.get("floor_y", 0.0)
	var contacts := {}
	for item: Dictionary in view.get("contacts", []):
		if item.get("planted", false):
			contacts[item.get("side", &"")] = item.get("point", Vector2.INF)
	var near: Vector2 = contacts.get(&"near", Vector2.INF)
	var far: Vector2 = contacts.get(&"far", Vector2.INF)
	var near_bottom := _painted_sole_y(rig, parts[&"near_foot"], &"near_foot")
	var far_bottom := _painted_sole_y(rig, parts[&"far_foot"], &"far_foot")
	return (
		near.is_finite() and far.is_finite() and absf(near.x - far.x) > CONTACT_TOLERANCE
		and absf(near.y - floor) <= CONTACT_TOLERANCE
		and far.y <= floor + CONTACT_TOLERANCE and far.y >= floor - MAX_FAR_DEPTH - CONTACT_TOLERANCE
		and absf(near_bottom - near.y) <= CONTACT_TOLERANCE and absf(far_bottom - far.y) <= CONTACT_TOLERANCE
	)


func _painted_sole_y(rig: Node2D, boot: Sprite2D, id: StringName) -> float:
	var bottom := -INF
	var spec := _module_spec(rig, id)
	for pixel: Vector2 in spec.get("sole_outline_px", []):
		bottom = maxf(bottom, rig.to_local(boot.to_global(boot.offset + pixel)).y)
	return bottom


func _grip_matches(rig: Node2D, socket: Marker2D, weapon: Sprite2D, hand: Sprite2D, view: Dictionary) -> bool:
	if socket == null:
		return false
	var grip := socket.get_node_or_null(^"GripPoint") as Marker2D
	if grip == null:
		return false
	var sockets: Dictionary = view.get("sockets", {})
	var held_point := rig.to_local(grip.global_position)
	var weapon_point: Vector2 = sockets.get("weapon", Vector2.INF)
	var grip_point: Vector2 = sockets.get("grip", Vector2.INF)
	var palm_spec := _module_spec(rig, &"near_hand")
	var palm_pixel: Vector2 = palm_spec.get("end_px", Vector2.INF)
	var painted_palm := hand.to_global(hand.offset + palm_pixel)
	var palm_axis := (painted_palm - hand.global_position).normalized()
	var weapon_spec := _module_spec(rig, &"weapon")
	var tip_pixel: Vector2 = weapon_spec.get("end_px", Vector2.INF)
	var blade_axis := (weapon.to_global(weapon.offset + tip_pixel) - weapon.global_position).normalized()
	var grip_turn := deg_to_rad(float(palm_spec.get("grip_axis_offset_deg", -81.8)))
	return (
		grip.position.length() <= CONTACT_TOLERANCE
		and held_point.distance_to(grip_point) <= CONTACT_TOLERANCE
		and held_point.distance_to(weapon_point) <= CONTACT_TOLERANCE
		and weapon.global_position.distance_to(grip.global_position) <= CONTACT_TOLERANCE
		and painted_palm.distance_to(grip.global_position) <= CONTACT_TOLERANCE
		and blade_axis.dot(socket.global_transform.x.normalized()) > 0.999
		and absf(angle_difference(palm_axis.angle_to(blade_axis), grip_turn)) <= deg_to_rad(ANGLE_TOLERANCE)
	)


func _module_spec(rig: Node2D, id: StringName) -> Dictionary:
	if rig.has_method(&"module_spec"):
		return rig.call(&"module_spec", id)
	return ART.PARTS.get(id, {})


func _check_driven_paint(rig: Node2D, wrist: Bone2D, parts: Dictionary) -> void:
	rig.call(&"set_stance", 0)
	var socket := wrist.get_node_or_null(^"WeaponSocket") as Marker2D
	if socket == null:
		return
	var hand: Sprite2D = parts[&"near_hand"]
	var weapon: Sprite2D = parts[&"weapon"]
	var forearm: Sprite2D = parts[&"near_forearm"]
	var hand_before := hand.global_rotation
	var weapon_before := weapon.global_position
	var forearm_before := forearm.global_transform
	wrist.rotation += 0.17
	await process_frame
	var view: Dictionary = rig.call(&"diagnostics")
	var turn := absf(angle_difference(hand_before, hand.global_rotation))
	var travelled := weapon_before.distance_to(weapon.global_position)
	var followed := turn > 0.10 and travelled > 0.1
	followed = followed and forearm.global_transform.is_equal_approx(forearm_before)
	followed = followed and _grip_matches(rig, socket, weapon, hand, view)
	rig.call(&"set_stance", 0)
	_expect(followed, "Rotating only the wrist drives its painted hand and weapon while leaving the forearm unchanged",
		[turn, travelled])


func _check_layer_override(rig: Node2D, forearm: Bone2D, parts: Dictionary) -> void:
	rig.call(&"set_stance", 0)
	var art: Sprite2D = parts[&"far_forearm"]
	var torso: Sprite2D = parts[&"torso"]
	var before: Dictionary = rig.call(&"diagnostics")
	var initial := _depth(before, &"far_forearm")
	var fixed_joint := forearm.global_transform
	var fixed_parent := forearm.get_parent()
	var fixed_art := art.global_transform
	var initially_before := art.get_index() < torso.get_index()
	var depth := _depth(before, &"torso") + (1 if initially_before else -1)
	var accepted: bool = rig.call(&"set_layer", &"far_forearm", depth)
	var changed: Dictionary = rig.call(&"diagnostics")
	var reordered := (
		art.get_parent() == torso.get_parent()
		and (art.get_index() < torso.get_index()) != initially_before
		and _depth(changed, &"far_forearm") == depth
	)
	var unchanged := (
		forearm.get_parent() == fixed_parent and forearm.global_transform.is_equal_approx(fixed_joint)
		and art.global_transform.is_equal_approx(fixed_art)
	)
	rig.call(&"set_layer", &"far_forearm", initial)
	_expect(accepted and reordered and unchanged,
		"Moving the painted forearm across the torso layer leaves its bone and transform unchanged")


func _check_texture_swap(rig: Node2D, parts: Dictionary) -> void:
	var head: Sprite2D = parts[&"head"]
	var neck: Sprite2D = parts[&"neck"]
	var original := head.texture
	var neighbor := neck.texture
	var registered := head.global_transform
	var replacement := ImageTexture.create_from_image(original.get_image())
	var accepted: bool = rig.call(&"set_part_texture", &"head", replacement)
	var fitted := head.texture == replacement and neck.texture == neighbor and head.global_transform.is_equal_approx(registered)
	rig.call(&"set_part_texture", &"head", original)
	_expect(accepted and fitted, "A registered module can be replaced without moving or replacing its neighbors")


func _check_detachable_bracers(rig: Node2D, bones: Dictionary, parts: Dictionary) -> void:
	var near: Sprite2D = parts[&"near_bracer"]
	var far: Sprite2D = parts[&"far_bracer"]
	var forearm: Sprite2D = parts[&"near_forearm"]
	var hand: Sprite2D = parts[&"near_hand"]
	var bone: Bone2D = bones[&"NearForearm"]
	var before := bone.global_transform
	var removed: bool = rig.call(&"set_equipment_visible", &"near_bracer", false)
	var isolated := not near.visible and far.visible and forearm.visible and hand.visible
	var restored: bool = rig.call(&"set_equipment_visible", &"near_bracer", true)
	_expect(removed and isolated and restored and near.visible and bone.global_transform.is_equal_approx(before)
		and forearm.get_index() < near.get_index() and near.get_index() < hand.get_index(),
		"A bracer can be removed independently while its registered forearm and hand remain in place")


func _check_polish(rig: Node2D, bones: Dictionary) -> void:
	if not rig.has_method(&"polish_variant_count") or not rig.has_method(&"diagnostic_pose_count"):
		_expect(false, "The rig exposes the polish and diagnostic snapshots")
		return
	var variant_count: int = rig.call(&"polish_variant_count")
	var diagnostic_count: int = rig.call(&"diagnostic_pose_count")
	_expect(variant_count >= 3 and diagnostic_count >= 10,
		"Polish supplies A/B/C and the ten diagnostic snapshots", [variant_count, diagnostic_count])
	if variant_count < 3 or diagnostic_count < 10:
		return
	var variant_names: Array = []
	var heights := PackedFloat32Array()
	var knee_errors: Array = []
	var pose_errors: Array = []
	for variant in 3:
		rig.call(&"set_polish_variant", variant)
		var guard: Dictionary = rig.call(&"diagnostics")
		var name: Variant = guard.get("variant")
		if name != null and not variant_names.has(name):
			variant_names.append(name)
		heights.append(_lower_body_height(guard))
		var near := _knee_flexion(bones, "Near")
		var far := _knee_flexion(bones, "Far")
		if not _in_guard_range(near) or not _in_guard_range(far):
			knee_errors.append([name, near, far])
		if not _diagnostic_contacts(rig, guard, 0):
			pose_errors.append([name, "guard", "projected supports"])
		var reference := _limb_spans(rig, bones)
		var unique_poses: Array[Dictionary] = []
		for index in diagnostic_count:
			rig.call(&"set_diagnostic_pose", index)
			var view: Dictionary = rig.call(&"diagnostics")
			var joints: Dictionary = view.get("joints", {})
			if not joints.is_empty() and not unique_poses.has(joints):
				unique_poses.append(joints.duplicate())
			var issues := _diagnostic_issues(rig, bones, reference, view, variant, index)
			if view.get("variant") != name:
				issues.append("variant changed")
			if not issues.is_empty():
				pose_errors.append([name, index, issues])
		if unique_poses.size() != diagnostic_count:
			pose_errors.append([name, "distinct poses", unique_poses.size()])

	_expect(variant_names.size() == 3 and pose_errors.is_empty(),
		"Every polish variant keeps its own rigid skeleton, calibrated boots, supports, layers and sword grip across the diagnostic poses",
		[variant_names, pose_errors])
	_expect(knee_errors.is_empty(), "Each grounded Balanced Guard variant bends both knees between 10 and 30 degrees",
		knee_errors)
	var shorter := absf(heights[1] - APPROVED_WAIST_HEIGHT * 0.95) < 0.05
	shorter = shorter and absf(heights[2] - APPROVED_WAIST_HEIGHT * 0.90) < 0.05
	_expect(shorter, "The Compact and side-view variants shorten the approved waist-to-sole height by five and ten percent",
		[APPROVED_WAIST_HEIGHT, heights])
	_check_knee_studies(rig, bones)


func _diagnostic_issues(rig: Node2D, bones: Dictionary, reference: PackedFloat32Array,
		view: Dictionary, variant: int, index: int) -> Array[String]:
	var issues: Array[String] = []
	var links := _limb_spans(rig, bones)
	var reported_leg: Vector2 = view.get("legs", Vector2.INF)
	var actual_leg := Vector2(links[4], links[5]) if links.size() == LIMB_ENDS.size() else Vector2.ZERO
	if not _links_match(reference, links) or reported_leg.distance_to(actual_leg) > CONTACT_TOLERANCE:
		issues.append("limb spans")
	var near_boot := rig.call(&"get_part", &"near_foot") as Sprite2D
	var far_boot := rig.call(&"get_part", &"far_foot") as Sprite2D
	if not _same_boot_size(rig, near_boot, &"near_foot", variant) or not _same_boot_size(rig, far_boot, &"far_foot", variant):
		issues.append("boot texture or dimensions")
	if not _diagnostic_contacts(rig, view, index):
		issues.append("heel, toe or floor projection")
	var wrist: Bone2D = bones[&"NearHand"]
	var socket := wrist.get_node_or_null(^"WeaponSocket") as Marker2D
	var hand := rig.call(&"get_part", &"near_hand") as Sprite2D
	var weapon := rig.call(&"get_part", &"weapon") as Sprite2D
	var fingers := rig.call(&"get_part", &"near_fingers") as Sprite2D
	var has_grip_parts := hand != null and weapon != null and fingers != null
	var wraps_grip := has_grip_parts and hand.get_index() < weapon.get_index() and weapon.get_index() < fingers.get_index()
	if not _diagnostic_layers(rig, view) or not wraps_grip:
		issues.append("paint order")
	if not has_grip_parts or not _grip_matches(rig, socket, weapon, hand, view):
		issues.append("grip")
	return issues


func _same_boot_size(rig: Node2D, boot: Sprite2D, id: StringName, variant: int) -> bool:
	if boot == null or boot.texture == null:
		return false
	var transform := rig.global_transform.affine_inverse() * boot.global_transform
	var size := boot.get_rect().size * Vector2(transform.x.length(), transform.y.length())
	if boot.texture == BOOT_ART[id]:
		return size.distance_to(BOOT_SIZES[id]) <= CONTACT_TOLERANCE
	if variant != 2:
		return false
	# A side-on boot may expose less of the cuff. Its width and ankle depth still match.
	var original: Dictionary = ART.PARTS[id]
	var active := _module_spec(rig, id)
	var original_depth := _ankle_depth(original, original.units_per_px)
	var active_depth := _ankle_depth(active, transform.y.length())
	return absf(size.x - BOOT_SIZES[id].x) <= CONTACT_TOLERANCE and absf(active_depth - original_depth) <= CONTACT_TOLERANCE


func _ankle_depth(spec: Dictionary, scale_factor: float) -> float:
	var pivot: Vector2 = spec.get("pivot_px", Vector2.INF)
	var bottom := -INF
	for pixel: Vector2 in spec.get("sole_outline_px", []):
		bottom = maxf(bottom, pixel.y)
	return (bottom - pivot.y) * scale_factor


func _diagnostic_contacts(rig: Node2D, view: Dictionary, index: int) -> bool:
	var contacts := {}
	for item: Dictionary in view.get("contacts", []):
		var side: StringName = item.get("side", &"")
		if side not in [&"near", &"far"] or contacts.has(side):
			return false
		var id := StringName(str(side) + "_foot")
		var boot := rig.call(&"get_part", id) as Sprite2D
		var spec := _module_spec(rig, id)
		if boot == null or not _contact_registration(rig, boot, spec, item):
			return false
		var point: Vector2 = item.get("point", Vector2.INF)
		var plane: float = item.get("floor_y", INF)
		var bottom := _painted_sole_y(rig, boot, id)
		if not point.is_finite() or not is_finite(plane):
			return false
		if item.get("planted", false):
			if absf(point.y - plane) > CONTACT_TOLERANCE or absf(bottom - point.y) > CONTACT_TOLERANCE:
				return false
		contacts[side] = item
	if contacts.size() != 2:
		return false
	var near: Dictionary = contacts[&"near"]
	var far: Dictionary = contacts[&"far"]
	match index:
		0:
			return near.planted and far.planted and far.floor_y < near.floor_y - CONTACT_TOLERANCE
		1:
			return near.planted
		2:
			return near.planted and not far.planted
		3:
			return far.planted
		8:
			return not near.planted and not far.planted
	return true


func _contact_registration(rig: Node2D, boot: Sprite2D, spec: Dictionary, item: Dictionary) -> bool:
	var heel: Vector2 = item.get("heel", Vector2.INF)
	var toe: Vector2 = item.get("toe", Vector2.INF)
	var outline: Array = spec.get("sole_outline_px", [])
	if outline.is_empty():
		return false
	var heel_px: Vector2 = spec.get("heel_px", outline.front())
	var toe_px: Vector2 = spec.get("toe_px", outline.back())
	if not heel.is_finite() or not toe.is_finite() or not heel_px.is_finite() or not toe_px.is_finite():
		return false
	var painted_heel := rig.to_local(boot.to_global(boot.offset + heel_px))
	var painted_toe := rig.to_local(boot.to_global(boot.offset + toe_px))
	return (
		heel_px.x < toe_px.x and heel.distance_to(toe) > CONTACT_TOLERANCE
		and heel.distance_to(painted_heel) <= CONTACT_TOLERANCE and toe.distance_to(painted_toe) <= CONTACT_TOLERANCE
	)


func _diagnostic_layers(rig: Node2D, view: Dictionary) -> bool:
	var entries: Array = view.get("layers", [])
	var ids: Array[StringName] = []
	var previous_index := -1
	for entry: Dictionary in entries:
		var id: StringName = entry.get("id", &"")
		var part := rig.call(&"get_part", id) as Sprite2D
		if id.is_empty() or ids.has(id) or part == null or part.get_index() <= previous_index:
			return false
		ids.append(id)
		previous_index = part.get_index()
	return PART_IDS.all(func(id: StringName) -> bool:
		var part := rig.call(&"get_part", id) as Sprite2D
		return part != null and ids.has(part.name)
	)


func _lower_body_height(view: Dictionary) -> float:
	var joints: Dictionary = view.get("joints", {})
	var waist: Vector2 = joints.get("torso", Vector2.INF)
	return float(view.get("floor_y", 0.0)) - waist.y


func _knee_flexion(bones: Dictionary, side: String) -> float:
	var thigh: Bone2D = bones[StringName(side + "Thigh")]
	var shin: Bone2D = bones[StringName(side + "Shin")]
	var foot: Bone2D = bones[StringName(side + "Foot")]
	var down_thigh := shin.global_position - thigh.global_position
	var down_shin := foot.global_position - shin.global_position
	return absf(rad_to_deg(down_thigh.angle_to(down_shin)))


func _in_guard_range(degrees: float) -> bool:
	return degrees >= 10.0 - ANGLE_TOLERANCE and degrees <= 30.0 + ANGLE_TOLERANCE


func _check_knee_studies(rig: Node2D, bones: Dictionary) -> void:
	var count: int = rig.call(&"knee_study_count")
	var angles := PackedFloat32Array()
	for index in mini(count, 3):
		rig.call(&"set_knee_study", index)
		angles.append(_knee_flexion(bones, "Near"))
	var exact := angles.size() == 3
	for index in angles.size():
		exact = exact and absf(angles[index] - float(index + 1) * 10.0) <= ANGLE_TOLERANCE
	_expect(exact, "The near knee studies resolve to the authored 10, 20 and 30 degree bends", angles)
	rig.call(&"set_stance", 0)


func _depth(view: Dictionary, id: StringName) -> int:
	for entry: Dictionary in view.get("layers", []):
		if entry.get("id") == id:
			return entry.get("z", -1)
	return -1


func _expect(ok: bool, description: String, details: Variant = null) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL ", description, ": ", details)


func _finish() -> void:
	print("Ember Guard static rig: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)

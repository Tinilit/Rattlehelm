extends SceneTree

const SCENE_PATH := "res://actors/ember_guard/EmberGuard.tscn"
const ART := preload("res://actors/ember_guard/guard_art.gd")
const CONTACT_TOLERANCE := 0.02
const MAX_FAR_DEPTH := 2.4
const BONE_PARENTS := {
	&"Root": &"Skeleton",
	&"Body": &"Root",
	&"Pelvis": &"Body",
	&"Torso": &"Pelvis",
	&"Neck": &"Torso",
	&"Head": &"Neck",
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
	&"weapon", &"near_fingers",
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
		_expect(_moves_independently(bones[&"FarUpperArm"], bones[&"FarHand"], bones[&"NearHand"]),
			"Rotating the far arm leaves the near hand independent")
		_expect(_moves_independently(bones[&"NearThigh"], bones[&"NearFoot"], bones[&"FarFoot"]),
			"Rotating the near thigh leaves the far foot independent")
		_check_poses(rig, bones, parts)
		await _check_driven_paint(rig, bones[&"NearHand"], parts)
		_check_layer_override(rig, bones[&"FarForearm"], parts)
		_check_texture_swap(rig, parts)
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
	_expect(socket != null, "The real weapon socket is a child of the near hand bone")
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
	for pixel: Vector2 in ART.PARTS[id].sole_outline_px:
		bottom = maxf(bottom, rig.to_local(boot.to_global(boot.offset + pixel)).y)
	return bottom


func _grip_matches(rig: Node2D, socket: Marker2D, weapon: Sprite2D, hand: Sprite2D, view: Dictionary) -> bool:
	if socket == null:
		return false
	var sockets: Dictionary = view.get("sockets", {})
	var held_point := rig.to_local(socket.global_position)
	var weapon_point: Vector2 = sockets.get("weapon", Vector2.INF)
	var grip_point: Vector2 = sockets.get("grip", Vector2.INF)
	var palm_spec: Dictionary = ART.PARTS.get(&"near_hand", {})
	var palm_pixel: Vector2 = palm_spec.get("end_px", Vector2.INF)
	var weapon_spec: Dictionary = ART.PARTS.get(&"weapon", {})
	var tip_pixel: Vector2 = weapon_spec.get("end_px", Vector2.INF)
	var blade_axis := (weapon.to_global(weapon.offset + tip_pixel) - weapon.global_position).normalized()
	return (
		held_point.distance_to(grip_point) <= CONTACT_TOLERANCE
		and held_point.distance_to(weapon_point) <= CONTACT_TOLERANCE
		and weapon.global_position.distance_to(socket.global_position) <= CONTACT_TOLERANCE
		and hand.to_global(hand.offset + palm_pixel).distance_to(socket.global_position) <= CONTACT_TOLERANCE
		and blade_axis.dot(socket.global_transform.x.normalized()) > 0.999
	)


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
	var higher := _depth(before, &"torso") + 1
	var fixed_joint := forearm.global_transform
	var fixed_parent := forearm.get_parent()
	var fixed_art := art.global_transform
	var initially_before := art.get_index() < torso.get_index()
	var accepted: bool = rig.call(&"set_layer", &"far_forearm", higher)
	var changed: Dictionary = rig.call(&"diagnostics")
	var reordered := (
		initially_before and art.get_parent() == torso.get_parent()
		and art.get_index() > torso.get_index() and _depth(changed, &"far_forearm") == higher
	)
	var unchanged := (
		forearm.get_parent() == fixed_parent and forearm.global_transform.is_equal_approx(fixed_joint)
		and art.global_transform.is_equal_approx(fixed_art)
	)
	rig.call(&"set_layer", &"far_forearm", initial)
	_expect(accepted and reordered and unchanged,
		"Moving the painted forearm in front of the torso leaves its bone and transform unchanged")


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

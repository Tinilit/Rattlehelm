extends Skeleton2D
## Smith. Joint coordinates are measured on the 1536 × 1024 concept sheet.
## The motion controller supplies shared action targets in floor space. Each
## skeleton solves its own limbs and attaches the same hand and weapon sockets.

const UNIT := 0.38
const FACE_SCALE := 0.105
const ART := preload("res://actors/ember_guard/guard_art.gd")
const ARM := Vector2(65, 54) * UNIT
const LEG := Vector2(57.5, 55.75) * UNIT
const FLOOR := Vector2(158, 452)
const RETARGET_PELVIS := Vector2(1.8, 3.8)
const RETARGET_PELVIS_DEG := 2.0
const RETARGET_TORSO_DEG := -2.1
const RETARGET_FAR_GRIP := Vector2(13.0, -6.6)
const JOINTS := {
	&"root": FLOOR, &"body": FLOOR,
	&"pelvis": Vector2(158, 302), &"torso": Vector2(158, 263),
	&"neck": Vector2(158, 157), &"head": Vector2(155, 137),
	&"scarf_tail": Vector2(132, 154),
	&"near_upper_arm": Vector2(87, 174), &"near_forearm": Vector2(68, 236),
	&"near_hand": Vector2(74, 289), &"near_grip": Vector2(77, 310),
	&"far_upper_arm": Vector2(201, 176), &"far_forearm": Vector2(222, 237),
	&"far_hand": Vector2(255, 280), &"far_grip": Vector2(272, 293),
	&"near_thigh": Vector2(128, 302), &"near_shin": Vector2(120, 359),
	&"near_foot": Vector2(103, 412), &"far_thigh": Vector2(187, 302),
	&"far_shin": Vector2(197, 358), &"far_foot": Vector2(188, 413),
}
const TIPS := {
	&"near_upper_arm": &"near_forearm", &"near_forearm": &"near_hand", &"near_hand": &"near_grip",
	&"far_upper_arm": &"far_forearm", &"far_forearm": &"far_hand", &"far_hand": &"far_grip",
	&"near_thigh": &"near_shin", &"near_shin": &"near_foot",
	&"far_thigh": &"far_shin", &"far_shin": &"far_foot",
}
const PARTS := {
	&"pelvis": {
		texture = preload("res://actors/ember_guard/art/smith/pelvis.png"),
		units_per_px = UNIT, pivot_px = Vector2(63, 46), end_px = Vector2(63, 7),
		sockets_px = {near_hip = Vector2(33, 46), far_hip = Vector2(92, 46)},
		contact_outline_px = [Vector2(7, 37), Vector2(103, 13), Vector2(121, 74), Vector2(14, 77)],
	},
	&"belt": {
		texture = preload("res://actors/ember_guard/art/smith/belt.png"),
		units_per_px = UNIT, pivot_px = Vector2(86, 64),
	},
	&"torso": {
		texture = preload("res://actors/ember_guard/art/smith/torso.png"),
		units_per_px = UNIT, pivot_px = Vector2(70, 136), end_px = Vector2(70, 30),
		sockets_px = {near_shoulder = Vector2(-1, 47), far_shoulder = Vector2(113, 49), neck = Vector2(70, 30)},
		contact_outline_px = [Vector2(38, 8), Vector2(106, 15), Vector2(138, 68),
			Vector2(123, 133), Vector2(18, 133), Vector2(1, 69)],
	},
	&"neck": {
		texture = preload("res://actors/ember_guard/art/smith/neck.png"),
		units_per_px = UNIT, pivot_px = Vector2(40, 46), end_px = Vector2(37, 26),
	},
	&"head": {
		texture = preload("res://actors/ember_guard/art/smith/helm.png"),
		units_per_px = UNIT, pivot_px = Vector2(69, 117), end_px = Vector2(69, 56),
		contact_outline_px = [Vector2(5, 109), Vector2(6, 62), Vector2(17, 30), Vector2(37, 16),
			Vector2(64, 6), Vector2(90, 11), Vector2(114, 29), Vector2(123, 58),
			Vector2(124, 116), Vector2(99, 130)],
	},
	&"near_upper_arm": {
		texture = preload("res://actors/ember_guard/art/smith/near-upper-arm.png"),
		units_per_px = UNIT, pivot_px = Vector2(52, 49), end_px = Vector2(33, 111),
	},
	&"near_pauldron": {
		texture = preload("res://actors/ember_guard/art/smith/near-pauldron.png"),
		units_per_px = UNIT, pivot_px = Vector2(52, 49),
	},
	&"far_upper_arm": {
		texture = preload("res://actors/ember_guard/art/smith/far-upper-arm.png"),
		units_per_px = UNIT, pivot_px = Vector2(33, 34), end_px = Vector2(54, 95),
	},
	&"near_forearm": {
		texture = preload("res://actors/ember_guard/art/smith/near-forearm.png"),
		units_per_px = UNIT, pivot_px = Vector2(32, 26), end_px = Vector2(38, 79),
	},
	&"far_forearm": {
		texture = preload("res://actors/ember_guard/art/smith/far-forearm.png"),
		units_per_px = UNIT, pivot_px = Vector2(34, 29), end_px = Vector2(67, 72),
	},
	&"near_thigh": {
		texture = preload("res://actors/ember_guard/art/smith/near-thigh.png"),
		units_per_px = UNIT, pivot_px = Vector2(49, 28), end_px = Vector2(41, 85),
	},
	&"far_thigh": {
		texture = preload("res://actors/ember_guard/art/smith/far-thigh.png"),
		units_per_px = UNIT, pivot_px = Vector2(36, 28), end_px = Vector2(46, 84),
	},
	&"near_lower_leg": {
		texture = preload("res://actors/ember_guard/art/smith/near-lower-leg.png"),
		units_per_px = UNIT, pivot_px = Vector2(52, 24), end_px = Vector2(35, 77),
		level_cuff = true, heel_px = Vector2(6, 110), toe_px = Vector2(80, 115), sole_px = Vector2(62, 118),
		sole_outline_px = [Vector2(6, 110), Vector2(10, 113), Vector2(20, 115), Vector2(30, 117),
			Vector2(44, 118), Vector2(64, 118), Vector2(75, 117), Vector2(80, 115)],
		contact_outline_px = [Vector2(12, 19), Vector2(78, 28), Vector2(80, 114), Vector2(43, 117), Vector2(8, 109)],
	},
	&"far_lower_leg": {
		texture = preload("res://actors/ember_guard/art/smith/far-lower-leg.png"),
		units_per_px = UNIT, pivot_px = Vector2(43, 23), end_px = Vector2(34, 78),
		level_cuff = true, heel_px = Vector2(7, 107), toe_px = Vector2(95, 109), sole_px = Vector2(38, 112),
		sole_outline_px = [Vector2(7, 107), Vector2(10, 109), Vector2(30, 109), Vector2(41, 110),
			Vector2(50, 112), Vector2(85, 112), Vector2(90, 111), Vector2(95, 109)],
		contact_outline_px = [Vector2(11, 25), Vector2(71, 27), Vector2(95, 108), Vector2(38, 111), Vector2(8, 107)],
	},
}

# The linen shirt has twice the sampling density of the armored cutouts.
# Take in the shirt at the back so the sleeve forms the shoulder contour.
# Register the sockets in the fitted shirt, keeping the far arm and neck fixed.
const SHIRT_WIDTH := 0.90
const SHIRT_PIVOT := Vector2(156, 300)
const SHIRT_SHOULDER := Vector2(76, 125)
const SHIRT_INSET := (SHIRT_SHOULDER - SHIRT_PIVOT) * Vector2(SHIRT_WIDTH, 1) * (UNIT / 2) \
	- (JOINTS.near_upper_arm - JOINTS.torso) * UNIT
const SHIRT := {
	&"torso": {
		texture = preload("res://actors/ember_guard/art/smith/plain/torso.png"),
		units_per_px = UNIT / 2, width_scale = SHIRT_WIDTH, pivot_px = SHIRT_PIVOT, end_px = Vector2(156, 88),
		sockets_px = {near_shoulder = SHIRT_SHOULDER,
			far_shoulder = Vector2(SHIRT_PIVOT.x + 86 / SHIRT_WIDTH, 126), neck = Vector2(156, 88)},
		contact_outline_px = [Vector2(30, 85), Vector2(111, 30), Vector2(215, 30),
			Vector2(307, 89), Vector2(325, 150), Vector2(276, 292), Vector2(79, 292), Vector2(12, 179)],
	},
	&"near_upper_arm": {
		texture = preload("res://actors/ember_guard/art/smith/plain/near-upper-arm.png"),
		units_per_px = UNIT / 2, pivot_px = Vector2(82, 69), end_px = Vector2(82, 199),
	},
	&"far_upper_arm": {
		texture = preload("res://actors/ember_guard/art/smith/plain/far-upper-arm.png"),
		units_per_px = UNIT / 2, pivot_px = Vector2(68, 69), end_px = Vector2(68, 199),
	},
	&"near_forearm": {
		texture = preload("res://actors/ember_guard/art/smith/plain/near-forearm.png"),
		units_per_px = UNIT / 2, pivot_px = Vector2(51, 35), end_px = Vector2(55, 143),
	},
	&"far_forearm": {
		texture = preload("res://actors/ember_guard/art/smith/plain/far-forearm.png"),
		units_per_px = UNIT / 2, pivot_px = Vector2(47, 35), end_px = Vector2(41, 143),
	},
}
const TROUSERS := {
	&"pelvis": preload("res://actors/ember_guard/art/smith/plain/pelvis.png"),
	&"near_thigh": preload("res://actors/ember_guard/art/smith/plain/near-thigh.png"),
	&"far_thigh": preload("res://actors/ember_guard/art/smith/plain/far-thigh.png"),
	&"near_lower_leg": preload("res://actors/ember_guard/art/smith/plain/near-lower-leg.png"),
	&"far_lower_leg": preload("res://actors/ember_guard/art/smith/plain/far-lower-leg.png"),
}
const BELT := preload("res://actors/ember_guard/art/smith/plain/belt.png")

var bones: Dictionary[StringName, Bone2D] = {}


static func outfit(cuirass: bool, leggings: bool, forge_helm: bool) -> Dictionary:
	var parts := PARTS.duplicate()
	if not cuirass:
		parts.merge(SHIRT, true)
		parts.erase(&"near_pauldron")
		parts.neck = PARTS.neck.merged({&"texture": null}, true)
		parts.belt = PARTS.belt.merged({&"texture": BELT}, true)
	if not leggings:
		for id: StringName in TROUSERS:
			parts[id] = PARTS[id].merged({&"texture": TROUSERS[id]}, true)
	if not forge_helm:
		parts.head = ART.PARTS.head.merged({&"units_per_px": FACE_SCALE}, true)
	return parts


func _init(links: Array) -> void:
	name = "SmithSkeleton"
	_add_joint(&"root", &"")
	for link: Array in links:
		_add_joint(link[1], link[0])


func _rest_frame(id: StringName) -> Transform2D:
	var point: Vector2 = JOINTS[id]
	var angle := point.angle_to_point(JOINTS[TIPS[id]]) if TIPS.has(id) else 0.0
	return Transform2D(angle, (point - FLOOR) * UNIT)


func _add_joint(id: StringName, parent: StringName) -> void:
	var bone := Bone2D.new()
	bone.name = String(id).to_pascal_case()
	bone.set_autocalculate_length_and_angle(false)
	bone.length = (JOINTS[id] as Vector2).distance_to(JOINTS[TIPS[id]]) * UNIT if TIPS.has(id) else 1.0
	var base := Transform2D.IDENTITY if parent.is_empty() else _rest_frame(parent)
	bone.rest = base.affine_inverse() * _rest_frame(id)
	bone.transform = bone.rest
	bones[id] = bone
	if parent.is_empty():
		add_child(bone)
	else:
		bones[parent].add_child(bone)


static func retarget(source: Dictionary, wearing_shirt: bool) -> Dictionary:
	# Translate the shared compact pose relative to Smith's taller breastplate.
	# Foot tracks stay in floor space. The weapon solver uses the new shoulders.
	var pose := source.duplicate()
	pose.pelvis += RETARGET_PELVIS
	pose.pelvis_deg += RETARGET_PELVIS_DEG
	pose.torso_deg += RETARGET_TORSO_DEG
	if not pose.has(&"hands_free"):
		var carry := Vector2(-2.6, -3.0)
		if wearing_shirt:
			# Translate the whole relaxed arm with the shoulder so it keeps its bend.
			carry += SHIRT_INSET.rotated(deg_to_rad(pose.torso_deg))
		pose.near_grip += carry * float(pose.get(&"near_wrist_alignment", 0.0))
		pose.far_grip += RETARGET_FAR_GRIP * float(pose.get(&"far_wrist_alignment", 0.0))
	return pose

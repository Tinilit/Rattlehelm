extends Skeleton2D
## Smith. Joint coordinates are measured on the 1536 × 1024 concept sheet.
## The motion controller supplies shared action targets in floor space. Each
## skeleton solves its own limbs and attaches the same hand and weapon sockets.

const UNIT := 0.38
const FACE_SCALE := 0.105
const ART := preload("res://actors/ember_guard/guard_art.gd")
const ARMOR := preload("res://actors/ember_guard/guard_armor_equipment.gd")
const LEGS := preload("res://actors/ember_guard/guard_leg_equipment.gd")
const LEG_FIT := preload("res://actors/ember_guard/smith_leg_fit.gd")
const GUNS := preload("res://actors/ember_guard/guard_firearms.gd")
const BLADES := preload("res://actors/ember_guard/guard_two_handed.gd")
const ARM := Vector2(65, 54) * UNIT
const LEG := Vector2(57.5, 55.75) * UNIT
const FLOOR := Vector2(158, 452)
const RETARGET_PELVIS := Vector2(1.8, 3.8)
const RETARGET_PELVIS_DEG := 2.0
const RETARGET_TORSO_DEG := -2.1
const RETARGET_NEAR_GRIP := Vector2(-2.6, -3.0)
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
		# Keep the original far arm painting, split at the overlapping cuff.
		texture = preload("res://actors/ember_guard/art/smith/far-sleeve.tres"),
		units_per_px = UNIT, pivot_px = Vector2(33, -18), end_px = Vector2(54, 43),
	},
	&"far_pauldron": {
		texture = preload("res://actors/ember_guard/art/smith/far-pauldron.tres"),
		units_per_px = UNIT, pivot_px = Vector2(33, 34),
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
	&"belt": {
		# The tied sash covers both thigh sockets. It belongs
		# to the shirt, so changing boots leaves it on the pelvis.
		texture = preload("res://actors/ember_guard/art/smith/plain/belt.png"),
		units_per_px = 0.125, pivot_px = Vector2(256, 184),
	},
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

# Modular suits share canvases. Match the top of the painted
# collar to Forge while keeping the hem tucked behind the belt.
const CHEST_SCALE := Vector2(0.136, 0.154)
const CHEST_PIVOT := Vector2(214, 337)
# Fit each tunic's raised collar under the same jaw. Only the paint
# between the belt and collar changes height, never the neck or face.
const TUNIC_HEIGHT := {&"hauberk": 0.167, &"scale": 0.153, &"blacksteel": 0.175}
# Tuck the sleeve head under the mantle even with the elbow above the neck.
# Its painted cuff ends at the elbow, independently of the cap's overhang.
const SLEEVES := {
	&"near_upper_arm": {pivot_px = Vector2(174, 119), end_px = Vector2(126, 406), width_scale = 1.24},
	&"far_upper_arm": {pivot_px = Vector2(112, 95), end_px = Vector2(95, 398), width_scale = 1.50},
}
# Elbow and cuff center in each overlay's source pixels.
const NEAR_CUFFS := {
	&"hauberk": {elbow = Vector2(98, 65), cuff = Vector2(189, 320)},
	&"scale": {elbow = Vector2(115, 58), cuff = Vector2(229, 303)},
}
const LEAF_CAPS := {
	&"near_pauldron": {pivot_px = Vector2(158, 178), units_per_px = 0.10, width_scale = 1.10},
	&"far_pauldron": {pivot_px = Vector2(99, 112), units_per_px = 0.096, width_scale = 1.32},
}
const FUR_CAPS := {
	&"near_pauldron": {pivot_px = Vector2(158, 159), units_per_px = 0.114, width_scale = 1.09},
	&"far_pauldron": {pivot_px = Vector2(99, 102), units_per_px = 0.107, width_scale = 1.32},
}
# The tops of the three shells start at very different heights on their
# canvases. Fit each pair to the sleeve, leaving the ear and cheek free.
const TUNIC_CAPS := {
	&"hauberk": {
		&"near_pauldron": {pivot_px = Vector2(133, 243), units_per_px = 0.103, width_scale = 1.00},
		&"far_pauldron": {pivot_px = Vector2(87, 222), units_per_px = 0.096, width_scale = 1.32},
	},
	&"scale": {
		&"near_pauldron": {pivot_px = Vector2(166, 175), units_per_px = 0.102, width_scale = 1.12},
		&"far_pauldron": {pivot_px = Vector2(93, 172), units_per_px = 0.095, width_scale = 1.32},
	},
	&"blacksteel": {
		&"near_pauldron": {pivot_px = Vector2(154, 241), units_per_px = 0.112, width_scale = 1.10},
		&"far_pauldron": {pivot_px = Vector2(91, 233), units_per_px = 0.096, width_scale = 1.32},
	},
}

var bones: Dictionary[StringName, Bone2D] = {}
var pauldrons: Dictionary[StringName, Pauldron] = {}


class Pauldron:
	# The mount and upper arm are siblings on the chest. Only the shoulder
	# socket is shared. The elbow can push the plate up but never invert it.
	var mount: RemoteTransform2D
	var paint: Sprite2D
	var rest: Transform2D
	var socket: Vector2
	var target: Vector2
	var pressure := Vector2.INF

	func _init(anchor: RemoteTransform2D, sprite: Sprite2D, spec: Dictionary) -> void:
		mount = anchor
		paint = sprite
		rest = Transform2D.IDENTITY.scaled(Vector2(spec.get(&"width_scale", 1.0), 1.0) * spec.units_per_px)

	func place(arm: Bone2D) -> void:
		socket = arm.position
		var swing := arm.transform.x
		target = Vector2(swing.x, smoothstep(-0.95, 0.4, -swing.y))
		if not pressure.is_finite():
			pressure = target
		_fit()

	func advance(step: float, snap: bool) -> void:
		if pressure == target:
			return
		# Take the load promptly and settle more slowly after the arm drops.
		var tau := 0.045 if target.y > pressure.y else 0.115
		pressure = target if snap else pressure.lerp(target, 1.0 - exp(-step / tau))
		if pressure.is_equal_approx(target):
			pressure = target
		_fit()

	func _fit() -> void:
		var frame := rest.rotated(-deg_to_rad(6.0) * pressure.x)
		frame.origin = socket + Vector2(0.0, -2.4 * pressure.y)
		mount.transform = frame
		paint.global_transform = mount.global_transform


# Fit the shell around the bridge of the nose in unpadded head pixels.
# Widen the horns behind the head without moving the face or its sockets.
static func helmet_fit(id: StringName) -> Transform2D:
	var brow := Vector2(325, 150)
	var size: Vector2
	var drop: float
	var slope := 0.0
	match id:
		&"hauberk_helmet":
			# Lift the rim above the brows. The chin seam sits 260 px
			# below this anchor, so lengthen the mail to keep it in place.
			size = Vector2(1.10, 1.18)
			drop = -36.0
		&"scale_helmet":
			size = Vector2(1.09, 1.10)
			drop = 0.0
		&"blacksteel_helmet":
			size = Vector2(1.09, 1.06)
			drop = 0.0
		&"grove_helmet":
			size = Vector2(1.10, 1.08)
			drop = 9.0
		&"frostfang_helmet":
			size = Vector2(1.12, 1.20)
			drop = 14.0
		&"bone_helmet":
			# Bring the cheek guard towards the jaw under the swept horns.
			size = Vector2(1.25, 1.17)
			slope = 0.24
			brow.x = 292.0
			drop = 10.0
		_:
			return Transform2D.IDENTITY
	var fit := Transform2D(Vector2(size.x, 0), Vector2(slope, size.y), Vector2.ZERO)
	fit.origin = brow - fit * brow + Vector2.DOWN * drop
	return fit


static func outfit(armor: StringName, legs: StringName, helmet: StringName) -> Dictionary:
	var parts := PARTS.duplicate()
	if armor == ARMOR.DEFAULT_ID:
		parts.merge(SHIRT, true)
		parts.erase(&"near_pauldron")
		parts.erase(&"far_pauldron")
		parts.neck = PARTS.neck.merged({&"texture": null}, true)
	elif armor != &"forge":
		_fit_armor(parts, armor)
	if legs == LEGS.DEFAULT_ID:
		for id: StringName in TROUSERS:
			parts[id] = PARTS[id].merged({&"texture": TROUSERS[id]}, true)
	elif legs != &"forge":
		LEG_FIT.apply(parts, legs)
	if helmet != &"forge_helmet":
		parts.head = ART.PARTS.head.merged({&"units_per_px": FACE_SCALE}, true)
	return parts


static func _fit_armor(parts: Dictionary, armor: StringName) -> void:
	# Register the catalog paintings on the armored Smith's waist, shoulders
	# and neck. Changing the breastplate must not move either weapon socket.
	var textures: Dictionary = ARMOR.SETS[armor]
	var chest_scale := Vector2(CHEST_SCALE.x, TUNIC_HEIGHT.get(armor, CHEST_SCALE.y))
	var chest := ART.PARTS.torso.merged({
		texture = textures.torso, pivot_px = CHEST_PIVOT, units_per_px = chest_scale.y,
		width_scale = chest_scale.x / chest_scale.y, sockets_px = {},
	}, true)
	for socket: StringName in PARTS.torso.sockets_px:
		var offset: Vector2 = PARTS.torso.sockets_px[socket] - PARTS.torso.pivot_px
		chest.sockets_px[socket] = chest.pivot_px + offset * UNIT / chest_scale
	chest.end_px = chest.sockets_px.neck
	parts.torso = chest
	# Each of these cuirasses already includes its own raised collar.
	# Keep the neck bone for the head, without painting Forge's collar over it.
	parts.neck = PARTS.neck.merged({&"texture": null}, true)
	parts.belt = ART.PARTS.belt.merged({
		texture = ARMOR.WAIST.texture_for(armor, false, true), units_per_px = 0.102, pivot_px = Vector2(307, 222),
	}, true)
	# Fit each cuff to the sleeve and the skirt to Smith's knee line.
	var cuff_width := 1.22
	match armor:
		&"hauberk":
			cuff_width = 1.72
			parts.belt.units_per_px = 0.146
			parts.belt.pivot_px = Vector2(307, 171)
		&"scale":
			cuff_width = 1.46
			parts.belt.units_per_px = 0.130
			parts.belt.pivot_px = Vector2(307, 223)
		&"blacksteel":
			cuff_width = 1.70
			parts.belt.units_per_px = 0.135
			parts.belt.pivot_px = Vector2(307, 204)
	for id: StringName in ARMOR.PARTS:
		if id == &"torso":
			continue
		if not textures.has(id):
			parts.erase(id)
			continue
		var source := &"far_upper_arm" if id == &"far_pauldron" else id
		parts[id] = ART.PARTS[source].merged({texture = textures[id]}, true)
	if NEAR_CUFFS.has(armor):
		# Align the cuff to the forearm before applying Smith's sleeve width.
		var marks: Dictionary = NEAR_CUFFS[armor]
		var painted: Vector2 = marks.cuff - marks.elbow
		var axis: Vector2 = parts.near_forearm.end_px - parts.near_forearm.pivot_px
		parts.near_bracer.pivot_px = marks.elbow
		parts.near_bracer.fit = Transform2D(painted.angle_to(axis), Vector2.ZERO)
	var caps := FUR_CAPS if armor in [&"frostfang", &"bone"] else LEAF_CAPS
	if TUNIC_HEIGHT.has(armor):
		caps = TUNIC_CAPS[armor]
	for side: String in ["near", "far"]:
		parts[side + "_upper_arm"].merge(SLEEVES[side + "_upper_arm"], true)
		if parts.has(side + "_pauldron"):
			parts[side + "_pauldron"].merge(caps[side + "_pauldron"], true)
		parts[side + "_forearm"].width_scale = cuff_width
	if armor == &"blacksteel":
		# Keep the sleeve's squared top inside the plate at full elbow lift.
		parts.near_upper_arm.merge({pivot_px = Vector2(185, 84), width_scale = 1.36}, true)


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
		var item: StringName = pose.get(&"near_item", &"")
		var carry := RETARGET_NEAR_GRIP
		if wearing_shirt:
			# Translate the whole relaxed arm with the shoulder so it keeps its bend.
			carry += SHIRT_INSET.rotated(deg_to_rad(pose.torso_deg))
		elif not item.is_empty() and not pose.has(&"two_hand_hilt"):
			# Reach around the cuirass only when bringing the weapon forward.
			# Leave the free arm and lowered carry at the broad resting shoulder.
			var forward := 1.0 - float(pose.get(&"near_wrist_alignment", 0.0))
			if GUNS.ITEMS.has(item):
				forward = pose.get(&"near_pistol_weight", 0.0)
			pose.near_shoulder_shift = 4.0 * forward
		pose.near_grip += carry * float(pose.get(&"near_wrist_alignment", 0.0))
		pose.far_grip += RETARGET_FAR_GRIP * float(pose.get(&"far_wrist_alignment", 0.0))
	return pose


static func fit_hilt(pose: Dictionary, item: StringName, target: Vector2, wearing_shirt: bool) -> Vector2:
	# Seat the stock higher against Smith's chest. The two contacts, reload
	# marks and muzzle still move with the same rigid prop.
	if GUNS.is_long_gun(item):
		return target + Vector2(-2.0, -3.5)
	if BLADES.ITEMS.has(item):
		# Turn the broad armored shoulders in as the hands meet in front.
		var reach := smoothstep(0.0, 36.0, target.x)
		target.x -= 7.0 * reach
		if not wearing_shirt:
			pose.near_shoulder_shift = 6.0 * reach
			pose.far_shoulder_shift = -4.0 * reach
	return target

extends Skeleton2D
## Independent bind poses. Each uses the same named attack, hit and
## dismemberment sockets as the other actors, with its own joint positions.

const Lich := preload("res://actors/undead/raven_lich.gd")
# The lich has its own spawn roll, outside the five regular zombie skins.
const IDS := [&"zombie_19", &"zombie_17", &"zombie_10", &"zombie_01", &"zombie_03"]
# Proportions in ground units. "body" is width and belt-to-collar length.
# A positive drag trails the near boot, a negative one trails the far boot.
const FIT := {
	Lich.ID: Lich.FIT,
	&"zombie_19": {id = 19, body = Vector2(60, 44), arm = Vector2(28, 25), leg = Vector2(28, 28),
		head = 45.0, hips = 13.0, hem = 37.0, lean = 12.0, drag = 0.0, pace = 1.04, reach = 60.0, carry = -60.0, claw = -3.0},
	&"zombie_17": {id = 17, body = Vector2(49, 42), arm = Vector2(26, 25), leg = Vector2(27, 27),
		head = 43.0, hips = 11.0, hem = 42.0, lean = 16.0, drag = -0.94, pace = 0.80, reach = 48.0, carry = -62.0, claw = -13.0},
	&"zombie_10": {id = 10, body = Vector2(56, 44), arm = Vector2(27, 26), leg = Vector2(29, 28),
		head = 46.0, hips = 12.0, hem = 37.0, lean = 9.0, drag = 0.0, pace = 0.99, reach = 71.0, carry = -11.0, claw = -16.0},
	&"zombie_01": {id = 1, body = Vector2(50, 41), arm = Vector2(26, 24), leg = Vector2(26, 27),
		head = 43.0, hips = 11.0, hem = 28.0, lean = 19.0, drag = 0.89, pace = 0.86, reach = 55.0, carry = -52.0, claw = -6.0},
	&"zombie_03": {id = 3, body = Vector2(55, 42), arm = Vector2(27, 24), leg = Vector2(27, 27),
		head = 43.0, hips = 12.0, hem = 33.0, lean = 14.0, drag = 0.0, pace = 1.09, reach = 55.0, carry = -66.0, claw = -13.0},
}
const TIPS := {
	&"near_upper_arm": &"near_forearm", &"near_forearm": &"near_hand", &"near_hand": &"near_grip",
	&"far_upper_arm": &"far_forearm", &"far_forearm": &"far_hand", &"far_hand": &"far_grip",
	&"near_thigh": &"near_shin", &"near_shin": &"near_foot",
	&"far_thigh": &"far_shin", &"far_shin": &"far_foot",
}

static var _kits: Dictionary[StringName, Dictionary] = {}
var bones: Dictionary[StringName, Bone2D] = {}
var kind: StringName
var fit: Dictionary
var parts: Dictionary
var hands: Dictionary
var weapon: Dictionary
var cast_weight := 0.0
var raven: Lich


func _init(id: StringName, links: Array) -> void:
	kind = id
	fit = FIT[id]
	name = "UndeadSkeleton"
	var joints := _rest_joints(fit)
	_add_joint(joints, &"root", &"")
	for link: Array in links:
		_add_joint(joints, link[1], link[0])
	if not _kits.has(id):
		_kits[id] = _read_kit(fit)
	parts = _kits[id].parts
	hands = _kits[id].hands
	weapon = _kits[id].weapon


func perch_on(staff: Sprite2D) -> void:
	if not raven:
		raven = Lich.new(_kits[kind].crow)
		staff.add_child(raven)


func spell_origin() -> Vector2:
	return raven.spell_origin()


static func _rest_joints(f: Dictionary) -> Dictionary:
	var leg: Vector2 = f.leg
	var arm: Vector2 = f.arm
	var body: Vector2 = f.body
	var hip := Vector2(0, -leg.x - leg.y - 10)
	var waist := hip + Vector2.UP * 10.0
	var neck := waist + Vector2(2, -body.y)
	var joints := {root = Vector2.ZERO, body = Vector2.ZERO, pelvis = hip, torso = waist,
		neck = neck, head = neck + Vector2(2, -2), scarf_tail = neck}
	for sign_x in [-1, 1]:
		var prefix := "near_" if sign_x < 0 else "far_"
		var thigh := hip + Vector2(sign_x * f.hips, 0)
		var shoulder := waist + Vector2(sign_x * body.x * 0.39, -body.y + 8)
		joints[prefix + "thigh"] = thigh
		joints[prefix + "shin"] = thigh + Vector2.DOWN * leg.x
		joints[prefix + "foot"] = thigh + Vector2.DOWN * (leg.x + leg.y)
		joints[prefix + "upper_arm"] = shoulder
		joints[prefix + "forearm"] = shoulder + Vector2.DOWN * arm.x
		joints[prefix + "hand"] = shoulder + Vector2.DOWN * (arm.x + arm.y)
		joints[prefix + "grip"] = shoulder + Vector2.DOWN * (arm.x + arm.y + 8.0)
	return joints


static func _frame(joints: Dictionary, id: StringName) -> Transform2D:
	var point: Vector2 = joints[id]
	return Transform2D(point.angle_to_point(joints[TIPS[id]]) if TIPS.has(id) else 0.0, point)


func _add_joint(joints: Dictionary, id: StringName, parent: StringName) -> void:
	var bone := Bone2D.new()
	bone.name = String(id).to_pascal_case()
	bone.set_autocalculate_length_and_angle(false)
	bone.length = (joints[id] as Vector2).distance_to(joints[TIPS[id]]) if TIPS.has(id) else 1.0
	var basis := Transform2D.IDENTITY if parent.is_empty() else _frame(joints, parent)
	bone.rest = basis.affine_inverse() * _frame(joints, id)
	bone.transform = bone.rest
	bones[id] = bone
	if parent.is_empty():
		add_child(bone)
	else:
		bones[parent].add_child(bone)


static func _module(texture: Texture2D, pivot: Vector2, end: Vector2, length: float) -> Dictionary:
	var size := texture.get_size()
	var units := length / ((end - pivot) * size).length()
	return {texture = texture, pivot_px = pivot * size, end_px = end * size, units_per_px = units,
		contact_outline_px = [size * Vector2(0.17, 0.16), size * Vector2(0.50, 0.01),
			size * Vector2(0.83, 0.16), size * Vector2(0.96, 0.58), size * Vector2(0.79, 0.94),
			size * Vector2(0.21, 0.94), size * Vector2(0.04, 0.58)]}


static func _link(texture: Texture2D, a: Vector2, b: Vector2, length: float, width: float) -> Dictionary:
	var link := _module(texture, a, b, length)
	link.width_scale = width / (texture.get_width() * link.units_per_px)
	return link


static func _hands(near: Dictionary, far: Dictionary) -> Dictionary:
	for palm in [near, far]:
		palm.grip_axis_offset_deg = -81.8
		palm.grip_px = palm.end_px
		palm.palm_center_px = palm.end_px
	return {near = {palm = near}, far = {palm = far}}


static func _read_kit(f: Dictionary) -> Dictionary:
	var lich: bool = f.id == Lich.FIT.id
	var art := Lich.read_sheet() if lich else {}
	if not lich:
		for module in ["torso", "head", "skirt", "arm", "forearm", "hand", "reach", "thigh", "shin", "boot", "pauldron", "sword"]:
			art[module] = load("res://content/undead/%d/%s.png" % [f.id, module])
	var torso := _link(art.torso, Vector2(0.5, 0.95), Vector2(0.5, 0.10), f.body.y, f.body.x)
	var size: Vector2 = art.torso.get_size()
	torso.sockets_px = {near_shoulder = size * Vector2(0.11, 0.25),
		far_shoulder = size * Vector2(0.89, 0.25), neck = size * Vector2(0.55, 0.10)}
	# The tunic overlaps both thigh tops, with a short joint to the belt.
	var skirt := _module(art.skirt, Vector2(0.5, 0.36), Vector2(0.5, 0.12), f.hem * 0.24)
	var belt := Vector2(art.skirt.get_width() * 0.5, 0.12 * art.skirt.get_height())
	skirt.end_px = belt
	skirt.pivot_px = belt + Vector2(0, 10.0 / skirt.units_per_px)
	skirt.width_scale = (f.body.x + 6.0) / (art.skirt.get_width() * skirt.units_per_px)
	skirt.sockets_px = {near_hip = skirt.pivot_px - Vector2(f.hips / (skirt.units_per_px * skirt.width_scale), 0),
		far_hip = skirt.pivot_px + Vector2(f.hips / (skirt.units_per_px * skirt.width_scale), 0)}
	var head := _module(art.head, Vector2(0.44, 0.88), Vector2(0.44, 0.28), f.head * 0.60)
	var arm := _link(art.arm, Vector2(0.5, 0.19), Vector2(0.5, 0.83), f.arm.x, f.body.x * 0.41)
	var forearm := _link(art.forearm, Vector2(0.50, 0.17), Vector2(0.50, 0.88), f.arm.y, f.body.x * 0.35)
	var thigh := _link(art.thigh, Vector2(0.5, 0.13), Vector2(0.5, 0.80), f.leg.x, f.body.x * 0.47)
	var shin := _module(art.shin, Vector2(0.5, 0.14), Vector2(0.5, 0.84), f.leg.y)
	var ankle: Vector2 = shin.end_px
	var px: float = 1.0 / shin.units_per_px
	shin.boot = art.boot
	shin.boot_size = Vector2(30, 21)
	shin.heel_px = ankle + Vector2(-9, 9) * px
	shin.toe_px = ankle + Vector2(19, 9) * px
	shin.sole_px = ankle + Vector2(4, 10) * px
	shin.sole_outline_px = [shin.heel_px, shin.sole_px, shin.toe_px]
	shin.contact_outline_px.append_array(shin.sole_outline_px)
	var cap := _module(art.arm if lich else art.pauldron, Vector2(0.54, 0.35), Vector2(0.54, 0.85), 14.0)
	var parts := {torso = torso, head = head, pelvis = skirt,
		neck = {texture = null, pivot_px = Vector2.ZERO, end_px = Vector2(2, -2), units_per_px = 1.0},
		near_thigh = thigh, far_thigh = thigh, near_lower_leg = shin, far_lower_leg = shin,
		near_upper_arm = arm, far_upper_arm = arm, near_forearm = forearm, far_forearm = forearm,
		near_pauldron = cap, far_pauldron = cap}
	if lich:
		# The lower hood overlaps the mantle even at maximum casting lean.
		parts.head = _module(art.head, Vector2(0.47, 0.69), Vector2(0.47, 0.09), f.head * 0.60)
		var mantle := _module(art.arm, Vector2(0.47, 0.20), Vector2(0.47, 0.84), 34.0)
		parts.near_pauldron = mantle
		parts.far_pauldron = mantle
		shin.boot_size = Vector2(33, 22)
		var sleeve := _module(art.forearm, Vector2(0.19, 0.17), Vector2(0.78, 0.74), f.arm.y)
		parts.near_forearm = sleeve
		parts.far_forearm = sleeve
		var claw := _module(art.reach, Vector2(0.11, 0.66), Vector2(0.38, 0.59), 8.0)
		var fist := _module(art.hand, Vector2(0.17, 0.66), Vector2(0.57, 0.50), 8.0)
		return {parts = parts, hands = _hands(claw, fist), crow = art.crow,
			weapon = {texture = art.staff, pivot_px = Lich.STAFF_GRIP, end_px = Lich.STAFF_GRIP + Vector2.UP * 300,
				units_per_px = Lich.STAFF_SCALE}}
	var hand := _module(art.hand, Vector2(0.50, 0.10), Vector2(0.50, 0.57), 8.0)
	if f.id == 10:
		hand = _module(art.hand, Vector2(0.12, 0.57), Vector2(0.64, 0.44), 8.0)
	var reach := _module(art.reach, Vector2(0.11, 0.56), Vector2(0.48, 0.52), 8.0)
	var weapon := _module(art.sword, Vector2(0.5, 0.85), Vector2(0.5, 0.01), f.reach)
	if f.id == 10:
		weapon = _module(art.sword, Vector2(0.5, 0.63), Vector2(0.5, 0.01), f.reach)
	if f.id == 17:
		hand.chain = true
		weapon = _module(art.sword, Vector2(0.5, 0.055), Vector2(0.5, 0.96), f.reach)
	return {parts = parts, hands = _hands(hand, reach), weapon = weapon}


func shamble(pose: Dictionary, phase: float, moving: bool) -> void:
	var swing := sin(phase * TAU)
	var weight := sin(phase * TAU * 2.0 - 0.6)
	var drag: float = fit.drag
	if moving:
		# One damaged leg still swings through its planted contact, but its
		# toe barely clears the ground. The opposite heel takes the weight.
		pose.near_sole.y *= 0.67 - maxf(0, drag) * 0.66
		pose.far_sole.y = -2.2 + (pose.far_sole.y + 2.2) * (0.67 + minf(0, drag) * 0.66)
		pose.near_foot_deg *= 0.75 - maxf(0, drag) * 0.60
		pose.far_foot_deg *= 0.75 + minf(0, drag) * 0.60
	pose.fit_standing_knees = false
	var lean: float = fit.lean + weight * (2.4 if moving else 1.2) + drag * swing * 3.0
	pose.torso_deg = lean
	pose.head_deg = 6.0 + 3.0 * sin(phase * TAU + 0.4) + drag * swing * 3.0
	pose.pelvis.y = -fit.leg.x - fit.leg.y - 8.5 + weight * (1.9 if moving else 0.7)
	pose.pelvis_deg = swing * 3.0 + drag * 3.0
	var waist: Vector2 = pose.pelvis + Vector2.UP.rotated(deg_to_rad(pose.pelvis_deg)) * 10.0
	var near := waist + Vector2(-fit.body.x * 0.39, 8 - fit.body.y).rotated(deg_to_rad(lean))
	var far := waist + Vector2(fit.body.x * 0.39, 8 - fit.body.y).rotated(deg_to_rad(lean))
	pose.arm_follow = Vector2.ONE
	if raven:
		raven.cast_pose(pose, near, far, swing, weight, cast_weight)
		return
	var span: float = fit.arm.x + fit.arm.y + 8.0
	pose.near_grip = near + Vector2(span - 7.5 + swing * 2.1, 20 + weight * 4)
	pose.far_grip = far + Vector2(span - 4.0 - swing * 1.6, fit.claw - weight * 4)
	pose.near_weapon_deg = fit.carry + swing * 6.0
	pose.far_hand_deg = 20.0 + swing * 8.0
	pose.far_wrist_alignment = 0.13

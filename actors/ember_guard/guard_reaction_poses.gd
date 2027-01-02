extends RefCounted
## Authored damage acting for the existing Skeleton2D. World impulse and elevation
## belong to the controller. Pose coordinates are in facing-local actor space.

const ART := preload("res://actors/ember_guard/guard_art.gd")
const ARM := Vector3(23.0, 22.0, 8.0)
const LEG := Vector2(26.0, 25.0) * 0.889
const SHAFT_FROM_PALM := -81.8
const SIDES: Array[StringName] = [&"near", &"far"]

# The heel slips, the arms counterbalance in opposite directions, then
# the knees kick out as the shoulders drop below the edge.
const PLUNGE := [
	[0.00, Vector2(0, -54), Vector4(1, 8, 14, 20), Vector3(53, 100, 3), Vector3(76, 118, 12), Vector3(105, 77, 69), Vector3(43, -6, -9), 6.0],
	[0.18, Vector2(1, -49), Vector4(9, 21, 24, 37), Vector3(22, 96, -7), Vector3(93, 131, 32), Vector3(148, 161, 153), Vector3(8, -50, -56), 13.0],
	[0.36, Vector2(0, -54), Vector4(-5, -14, -8, -9), Vector3(91, 129, 26), Vector3(29, 74, -21), Vector3(179, 231, 237), Vector3(-32, -77, -83), 29.0],
	[0.55, Vector2(0, -52), Vector4(-14, -19, -23, -28), Vector3(10, 69, -32), Vector3(88, 121, 14), Vector3(215, 261, 253), Vector3(5, -43, -53), 46.0],
	[0.74, Vector2(0, -56), Vector4(6, 9, 0, -14), Vector3(60, 126, 25), Vector3(36, 80, -11), Vector3(169, 221, 226), Vector3(-48, -80, -82), 66.0],
	[1.00, Vector2(0, -55), Vector4(1, -6, -12, -28), Vector3(50, 99, 10), Vector3(86, 126, 34), Vector3(217, 259, 265), Vector3(-60, -89, -94), 89.0],
]


static func plunge(base: Dictionary, time: float) -> Dictionary:
	var pose := _fallen(base, _key(PLUNGE, time), &"pain" if time >= 0.24 else &"effort")
	pose.support = &"air"
	pose.ground_fit = 0.0
	pose.hands_free = true
	pose.near_empty_style = &"support"
	pose.far_empty_style = &"support"
	return pose

# Recoil keys: phase, pelvis travel/compression, signed body angles, then wrist response.
# Body angles are pelvis/chest/neck/head. Wrist response is extension, drop, grip turn.
const HIT := [
	[0.00, Vector2.ZERO, Vector4.ZERO, Vector3.ZERO],
	[0.16, Vector2(2.1, 1.6), Vector4(3, 16, 4, 4), Vector3(2, -1, 6)],
	[0.32, Vector2(3.4, 2.7), Vector4(6, 20, 13, 19), Vector3(5, 2, 15)],
	[0.52, Vector2(2.0, 1.7), Vector4(3, 13, 10, 14), Vector3(3, 3, 11)],
	[0.76, Vector2(-0.4, 0.7), Vector4(-1, -3, 0, 2), Vector3(1, 1, -3)],
	[1.00, Vector2.ZERO, Vector4.ZERO, Vector3.ZERO],
]
const STAGGER := [
	[0.00, Vector2.ZERO, Vector4.ZERO, Vector3.ZERO],
	[0.11, Vector2(3.6, 2.2), Vector4(5, 23, 6, 5), Vector3(4, -2, 9)],
	[0.28, Vector2(7.4, 4.4), Vector4(12, 31, 15, 25), Vector3(7, 3, 25)],
	[0.48, Vector2(4.8, 6.2), Vector4(9, 20, 8, 15), Vector3(3, 9, 15)],
	[0.66, Vector2(2.6, 5.2), Vector4(3, 5, 1, 4), Vector3(0, 7, 3)],
	[0.83, Vector2(-0.8, 1.6), Vector4(-2, -5, -2, -3), Vector3(-1, 2, -3)],
	[1.00, Vector2.ZERO, Vector4.ZERO, Vector3.ZERO],
]
const SLIDE := [
	[0.00, Vector2.ZERO, Vector4.ZERO, Vector3.ZERO],
	[0.12, Vector2(5.2, 3.7), Vector4(10, 31, 9, 10), Vector3(8, -3, 17)],
	[0.31, Vector2(9.5, 6.8), Vector4(14, 39, 22, 28), Vector3(10, 3, 31)],
	[0.55, Vector2(7.0, 8.3), Vector4(10, 22, 10, 20), Vector3(5, 11, 16)],
	[0.73, Vector2(3.1, 4.6), Vector4(3, 4, 1, 5), Vector3(0, 4, 0)],
	[1.00, Vector2.ZERO, Vector4.ZERO, Vector3.ZERO],
]
const STUMBLE := [
	[0.00, Vector2.ZERO, Vector4.ZERO, Vector3.ZERO],
	[0.065, Vector2(1.0, 3.0), Vector4(6, 28, 2, 7), Vector3(-8, -5, 13)],
	[0.16, Vector2(2.0, 6.0), Vector4(5, 20, 1, 2), Vector3(-6, -3, 10)],
	[0.29, Vector2(-2.0, 4.0), Vector4(-3, 5, 1, 0), Vector3(3, -4, -6)],
	[0.43, Vector2(1.5, 6.0), Vector4(3, 11, 0, 1), Vector3(-3, 4, 6)],
	[0.59, Vector2(-1.0, 4.0), Vector4(-3, -6, 0, -1), Vector3(2, 2, -5)],
	[0.80, Vector2(0.0, 2.0), Vector4(1, 2, 0, 0), Vector3(0, 1, 1)],
	[1.00, Vector2.ZERO, Vector4.ZERO, Vector3.ZERO],
]

# Fall keys: time, pelvis position, body turns, near/far leg turns, near/far
# arm turns, scarf. Each limb specifies actual joint directions, in degrees.
const LAUNCH := [
	[0.16, Vector2(-1, -53), Vector4(-12, -24, -12, -11), Vector3(54, 108, 5), Vector3(69, 125, 16), Vector3(76, 24, 35), Vector3(78, -28, -6), 12.0],
	[0.36, Vector2(-1, -37), Vector4(-34, -47, -31, -31), Vector3(6, 110, 23), Vector3(24, 135, 32), Vector3(119, 28, 48), Vector3(51, -39, -22), 19.0],
	[0.57, Vector2(-1, -28), Vector4(-54, -60, -52, -45), Vector3(-15, 84, -5), Vector3(-34, 79, 8), Vector3(52, -5, 38), Vector3(19, -23, 8), 13.0],
	[0.78, Vector2(0, -23), Vector4(-71, -77, -71, -62), Vector3(-18, 45, -32), Vector3(-33, 31, -36), Vector3(2, 36, 58), Vector3(-7, 27, 44), -2.0],
	[1.00, Vector2(0, -21), Vector4(-83, -86, -79, -75), Vector3(-19, 29, -56), Vector3(-29, 4, -68), Vector3(-24, 20, 52), Vector3(2, 39, 50), -11.0],
]
const REST := [1.00, Vector2(0, -20), Vector4(-85, -88, -87, -88), Vector3(-9, 12, -73), Vector3(-24, -4, -80), Vector3(-35, 23, 51), Vector3(9, 38, 48), -4.0]
const SETTLE := [
	[0.00, Vector2(0, -21), Vector4(-83, -86, -79, -75), Vector3(-19, 29, -56), Vector3(-29, 4, -68), Vector3(-24, 20, 52), Vector3(2, 39, 50), -11.0],
	[0.13, Vector2(0, -18), Vector4(-90, -95, -81, -67), Vector3(-27, 33, -69), Vector3(-37, 12, -73), Vector3(-34, 8, 35), Vector3(-14, 17, 33), -24.0],
	[0.32, Vector2(0, -21), Vector4(-81, -87, -94, -92), Vector3(-12, 22, -66), Vector3(-28, -2, -84), Vector3(-25, 29, 60), Vector3(4, 42, 53), 2.0],
	[0.57, Vector2(0, -20), Vector4(-86, -89, -86, -86), Vector3(-9, 14, -72), Vector3(-24, -5, -79), Vector3(-38, 20, 49), Vector3(10, 37, 46), -6.0],
	REST,
]
const DEAD := [1.00, Vector2(0, -20), Vector4(-91, -92, -96, -97), Vector3(1, 9, -59), Vector3(8, 15, -64), Vector3(-51, 29, 62), Vector3(4, 18, 58), -4.0]

# Keep the chest steady while the hammer rebounds. Then the knees draw
# up, the upper back arches and the helmet falls back between contractions.
const LAST_BREATH := 1.96
const IMPALED := [
	[0.09, REST[1], REST[2], REST[3], REST[4], REST[5], REST[6], REST[7]],
	[0.19, Vector2(1, -21), Vector4(-77, -75, -67, -64), Vector3(-45, 29, -50), Vector3(-29, 10, -71), Vector3(-53, -8, 26), Vector3(-18, 2, 27), -12.0],
	[0.26, Vector2(0, -20), Vector4(-82, -80, -82, -92), Vector3(-28, 25, -57), Vector3(-37, 14, -74), Vector3(-55, 5, 36), Vector3(-14, 10, 38), -8.0],
	[0.32, Vector2(1, -20), Vector4(-75, -73, -70, -72), Vector3(-36, 22, -61), Vector3(-45, 26, -59), Vector3(-51, -3, 28), Vector3(-20, 4, 31), -11.0],
	[0.44, Vector2(0, -20), Vector4(-90, -92, -94, -99), Vector3(-10, 10, -78), Vector3(-21, 0, -82), Vector3(-37, 20, 54), Vector3(6, 30, 46), -4.0],
	[0.52, Vector2(0, -20), Vector4(-81, -81, -73, -78), Vector3(-29, 19, -61), Vector3(-14, 5, -72), Vector3(-49, 7, 39), Vector3(-7, 12, 31), -8.0],
	[0.62, Vector2(0, -20), Vector4(-89, -90, -96, -98), Vector3(-7, 12, -63), Vector3(-10, 10, -74), Vector3(-44, 25, 59), Vector3(4, 23, 52), -4.0],
	[0.67, Vector2(0, -20), Vector4(-87, -86, -89, -88), Vector3(-12, 13, -68), Vector3(-18, 12, -66), Vector3(-47, 18, 49), Vector3(-2, 17, 43), -6.0],
	[0.80, DEAD[1], DEAD[2], DEAD[3], DEAD[4], DEAD[5], DEAD[6], DEAD[7]],
	DEAD,
]

# Recovery first gathers the knees and rolls onto the hips. From the brace key,
# authored sole targets keep the body supported while the shoulder comes forward.
const GATHER := [1.00, Vector2(-2, -17), Vector4(-64, -67, -55, -47), Vector3(-46, 39, -46), Vector3(-41, 35, -40), Vector3(-12, 8, 45), Vector3(42, 33, 50), -5.0]
const PALM_RISE := [
	[0.29, Vector2(-13, -22), Vector4(-53, -81, -51, -34), Vector3(-9, -17, 33), Vector3(70, 21, 42), -6.0],
	[0.36, Vector2(-12, -22), Vector4(-45, -77, -45, -27), Vector3(-2, -15, 32), Vector3(73, 12, 43), -3.0],
	[0.42, Vector2(-9, -22), Vector4(-28, -74, -32, -19), Vector3(13, -11, 36), Vector3(91, 34, 25), 8.0],
	[0.50, Vector2(-6, -27), Vector4(-15, -13, -5, -2), Vector3(37, -15, 29), Vector3(97, 13, 7), 14.0],
	[0.62, Vector2(-2.5, -44), Vector4(-8, 19, 10, 7), Vector3(69, -12, 24), Vector3(102, -17, -23), -13.0],
	[0.81, Vector2(-1, -55), Vector4(-6, 12, 4, 2), Vector3(70, -6, 21), Vector3(98, -30, -28), -4.0],
]
const ROLL_RISE := [
	[0.25, Vector2(-12, -22), Vector4(-50, -67, -43, -27), Vector3(-12, -23, 39), Vector3(29, 19, 43), -5.0],
	[0.32, Vector2(-9, -23.5), Vector4(-38, -53, -29, -18), Vector3(16, -16, 34), Vector3(36, 18, 32), -3.0],
	[0.40, Vector2(-5, -28), Vector4(-20, -28, -12, -7), Vector3(35, -10, 31), Vector3(44, 13, 25), 8.0],
	[0.51, Vector2(0, -36), Vector4(-11, 20, 8, 4), Vector3(64, -10, 25), Vector3(68, 0, 18), 11.0],
	[0.64, Vector2(-2, -47), Vector4(-7, 18, 8, 6), Vector3(72, -12, 23), Vector3(78, -10, 14), -11.0],
	[0.81, Vector2(-1, -55), Vector4(-6, 12, 4, 2), Vector3(70, -6, 21), Vector3(78, -9, 13), -4.0],
]
const PALM_OPEN := 0.23
const PALM_PLANT := 0.30
const PALM_RELEASE := 0.417
const PALM_LIFTED := 0.479
const PALM_CLOSE := 0.55
const NEAR_BRACE_RELEASE := [
	[0.417, Vector3(-3, 59, 28)],
	[0.467, Vector3(11, 53, 30)],
	[0.505, Vector3(32, 32, 28)],
	[0.565, Vector3(62, -12, 21)],
]
# Lowest painted support pixel at each authored wrist pitch, with its calibrated
# offset from GripPoint in actor units. Pin the painted hand, not the wrist joint.
const SUPPORT_PALMS := {
	&"near": [Vector2(613, 645), 22.0, Vector2(-2.350266, 4.529881), Vector2(-24.0, 0.0)],
	&"far": [Vector2(760, 513), 47.0, Vector2(0.355946, 4.844220), Vector2(-40.0, 0.0)],
}


static func sample(state: StringName, normalized_t: float, base_pose: Dictionary,
		local_direction: float, intensity: float) -> Dictionary:
	var t := clampf(normalized_t, 0.0, 1.0)
	var direction := -1.0 if local_direction <= 0.0 else 1.0
	var strength := clampf(intensity, 0.35, 1.12)
	var base := base_pose.duplicate(true)
	base[&"expression"] = &"neutral"
	base[&"ground_fit"] = 0.0
	match state:
		&"hit_reaction": return _recoil(base, HIT, t, direction, strength, 0.0)
		&"stagger": return _recoil(base, STAGGER, t, direction, strength, 1.0)
		&"ground_knockback": return _recoil(base, SLIDE, t, direction, strength, 1.36)
		&"stumbling_back": return _stumble(base, t, direction, strength)
		&"airborne_knockback": return _air(base, t, direction, strength)
		&"airborne_landing": return _land_upright(base, t, direction, strength)
		&"knockdown": return _fallen(base, _key(SETTLE, t), &"pain" if t < 0.44 else &"closed")
		&"grounded": return _fallen(base, REST, &"closed")
		&"impaled": return _fallen(base, _key(IMPALED, maxf(t, IMPALED[0][0])), &"closed")
		&"get_up": return _get_up(base, t)
		&"dying":
			if t < 0.70:
				return _air(base, t / 0.70, direction, strength)
			var settle := (t - 0.70) / 0.30
			var frame := _key(SETTLE, settle)
			var body := _fallen(base, _mix(frame, DEAD, smoothstep(0.40, 1.0, settle)), &"closed" if settle > 0.37 else &"pain")
			return _relax_empty_hands(body) if settle > 0.86 else body
		&"dead": return _relax_empty_hands(_fallen(base, DEAD, &"closed"))
	return base


## Keep the authored legs, impact and landing. Time the reflex independently
## of the fall so an already grounded victim can still reach across the chest.
static func apply_execution(pose: Dictionary, cut: StringName, elapsed: float, phase: float, down: bool) -> void:
	pose[&"hands_free"] = true
	pose[&"near_empty_style"] = &"support"
	pose[&"far_empty_style"] = &"support"
	var reflex := _hump(_between(elapsed, 0.0, 0.34))
	var settle := _between(phase, 0.70, 1.0)
	if cut == &"arm":
		pose.torso_deg += 13.0 * reflex
		pose.head_deg += 24.0 * reflex
		var chest := float(pose.torso_deg)
		var reach := _between(elapsed, 0.015, 0.17)
		var draw_in := _between(elapsed, 0.17, 0.36)
		# Derive both arm targets from the same elbow in the rotating chest
		# frame. The hidden lower arm only specifies the upper arm's bend.
		var upper := chest + 83.0 - 24.0 * draw_in + 8.0 * settle
		_arm_from_angles(pose, &"near", Vector3(upper, chest, chest))
		var elbow := _shoulder(pose, &"near") + _span(upper, ARM.x)
		var outside := _shoulder(pose, &"far") + _span(chest + 68.0, 37.0)
		pose.far_grip = outside.lerp(elbow, reach)
		pose.far_hand_deg = chest + lerpf(125.0, 174.0, reach)
		pose[&"far_arm_bend"] = -1.0
		if reach >= 0.92:
			pose.far_empty_style = &"closed"
	else:
		pose.torso_deg += (7.0 if down else -12.0) * reflex
		# The shoulders snap back, arms open out, then go slack on impact.
		var drop := _between(phase, 0.26, 0.78)
		var near := Vector3(102, 39, 52) + Vector3(27, 28, 35) * reflex
		var far := Vector3(54, -25, -12) - Vector3(43, 1, 18) * reflex
		near = near.lerp(Vector3(201, 164, 146), drop) + Vector3(-8, 5, 31) * settle
		if down:
			# Sweep the arm off the chest in an arc, keeping the wrist clear
			# of the floor and the shoulder as the hand travels to the side.
			near = (REST[5] as Vector3).lerp(near - Vector3.ONE * 360.0, _between(elapsed, 0.0, 0.33))
		far = far.lerp(Vector3(9, 44, 53), drop)
		_arm_from_angles(pose, &"near", near)
		_arm_from_angles(pose, &"far", far + Vector3(8, -19, -6) * settle)


static func _recoil(base: Dictionary, track: Array, t: float, direction: float, intensity: float, step_strength: float) -> Dictionary:
	if t <= 0.0 or t >= 1.0:
		return base
	var frame := _key(track, t)
	var offset := (frame[1] as Vector2) * Vector2(direction, 1) * intensity
	var turns := (frame[2] as Vector4) * direction * intensity
	var follow := (frame[3] as Vector3) * intensity
	var pose := base.duplicate(true)
	pose.pelvis = (base.pelvis as Vector2) + offset
	pose.pelvis_deg = float(base.pelvis_deg) + turns.x
	pose.torso_deg = float(base.torso_deg) + turns.y
	pose.neck_deg = float(base.neck_deg) + turns.z
	pose.head_deg = float(base.head_deg) + turns.w
	pose[&"scarf_tail_deg"] = -turns.z * 1.25
	pose[&"fit_standing_knees"] = false
	pose[&"expression"] = &"pain" if t < 0.62 else &"effort"
	for side: StringName in SIDES:
		var near := side == &"near"
		var grip: Vector2 = base[_id(side, "grip")]
		var arm_follow := Vector2(direction * follow.x, follow.y) * (0.42 if near else 0.66)
		pose[_id(side, "grip")] = grip + _shoulder(pose, side) - _shoulder(base, side) + arm_follow
		pose[_id(side, "hand_deg")] = float(base[_id(side, "hand_deg")]) + direction * follow.z * (1.0 if near else -0.55)
		var blade := _item_angle(base, side) + direction * follow.z * (1.0 if near else -0.55)
		pose[_id(side, "weapon_deg")] = blade
		if near:
			pose.weapon_deg = blade
	if step_strength > 0.0:
		var catch_side := &"near" if direction < 0.0 else &"far"
		var sole: Vector2 = base[_id(catch_side, "sole")]
		var step := _between(t, 0.16, 0.44)
		var gather := _between(t, 0.72, 0.98)
		var lift := 5.5 * _hump(step) + 3.4 * _hump(gather)
		var reach := 11.5 * (step - gather) * direction
		_foot_target(pose, catch_side, sole + Vector2(reach, -lift) * step_strength, direction * lift, lift < 0.001)
	return pose


static func _stumble(base: Dictionary, t: float, direction: float, strength: float) -> Dictionary:
	var pose := _recoil(base, STUMBLE, t, direction, strength, 0.0)
	if pose.has(&"two_hand_hilt"):
		var follow: Vector3 = _key(STUMBLE, t)[3] * strength
		var shoulder_travel := (_shoulder(pose, &"near") - _shoulder(base, &"near") +
			_shoulder(pose, &"far") - _shoulder(base, &"far")) * 0.5
		pose.two_hand_hilt = (base.two_hand_hilt as Vector2) + shoulder_travel * 0.72 + Vector2(direction * follow.x, follow.y) * 0.5
		pose.two_hand_deg = float(base.two_hand_deg) + direction * follow.z * 0.45
	return pose


static func _air(base: Dictionary, t: float, direction: float, intensity: float) -> Dictionary:
	if t <= 0.0:
		return base
	var frame := _key(LAUNCH, t)
	if direction > 0.0 and t < 0.68:
		# A hit from behind first pitches the chest forward. The tucked feet then
		# overtake the torso and the final fall shares the controlled back landing.
		var transfer := 1.0 - _between(t, 0.16, 0.68)
		frame[1] = (frame[1] as Vector2) + Vector2(3.0, 2.0) * transfer
		frame[2] = (frame[2] as Vector4) + Vector4(29.0, 51.0, 30.0, 30.0) * transfer
		frame[3] = (frame[3] as Vector3) + Vector3(18.0, 4.0, -10.0) * transfer
		frame[4] = (frame[4] as Vector3) + Vector3(17.0, 1.0, -10.0) * transfer
	var pose := _fallen(base, frame, &"pain")
	pose[&"support"] = "air"
	if t < 0.16:
		var from := _recoil(base, SLIDE, t * 0.70, direction, intensity, 0.0)
		pose = _blend(from, pose, _between(t, 0.0, 0.16))
	return pose


static func _land_upright(base: Dictionary, t: float, direction: float, intensity: float) -> Dictionary:
	if t >= 1.0:
		return base
	var tucked := _air(base, 0.43, direction, intensity)
	var compression := _recoil(base, STAGGER, 0.55, direction, intensity, 0.0)
	if t < 0.63:
		var landing := _blend(tucked, compression, _between(t, 0.0, 0.63))
		landing[&"near_planted"] = false
		landing[&"far_planted"] = false
		landing[&"support"] = "air"
		return landing
	return _blend(compression, base, _between(t, 0.63, 1.0))


static func _fallen(base: Dictionary, frame: Array, expression: StringName) -> Dictionary:
	var pose := base.duplicate(true)
	_set_body(pose, frame[1], frame[2], frame[7], expression)
	pose[&"ground_on_art"] = true
	pose[&"ground_fit"] = 1.0
	pose[&"support"] = "back"
	for index: int in SIDES.size():
		var side := SIDES[index]
		_foot_from_angles(pose, side, frame[3 + index])
		var arm: Vector3 = frame[5 + index]
		if side == &"far" and _armed(base, &"near") and _armed(base, &"far"):
			arm.z -= 23.0 * _between(-float(pose.torso_deg), 45.0, 76.0)
		_arm_from_angles(pose, side, arm)
	return pose


static func _get_up(base: Dictionary, t: float) -> Dictionary:
	if t <= 0.18:
		return _fallen(base, _mix(REST, GATHER, _between(t, 0.0, 0.18)), &"closed" if t < 0.085 else &"effort")
	if t >= 1.0:
		return base
	var brace := _support_side(base)
	var both_armed := brace.is_empty()
	var frame := _key(ROLL_RISE if both_armed else PALM_RISE, t)
	var pose := base.duplicate(true)
	_set_body(pose, frame[1], frame[2], frame[5], &"effort")
	var gather := _fallen(base, GATHER, &"effort")
	for index: int in SIDES.size():
		var side: StringName = SIDES[index]
		var arm: Vector3 = frame[3 + index]
		if side == &"far" and _armed(base, &"far") and not both_armed:
			arm = arm.lerp(Vector3(80.0, -12.0, 13.0), _between(t, 0.48, 0.68))
		elif side == &"near" and _armed(base, &"near"):
			arm.z += 5.0 * _between(t, 0.49, 0.61) * (1.0 - _between(t, 0.66, 0.77))
		if side == &"near" and brace == &"near" and t >= PALM_RELEASE and t < 0.59:
			arm = (_key(NEAR_BRACE_RELEASE, t)[1] as Vector3).lerp(arm, _between(t, 0.55, 0.59))
		_arm_from_angles(pose, side, arm)
		if side == &"near" and brace == &"near" and t < PALM_RELEASE:
			pose[&"near_arm_bend"] = -1.0
	var enters_at := 0.25 if both_armed else 0.29
	if t < enters_at:
		pose = _blend(gather, pose, _between(t, 0.18, enters_at))
	elif t > 0.81:
		pose = _blend(pose, base, _between(t, 0.81, 1.0))
	var ground_release := 0.285 if both_armed else PALM_PLANT
	pose[&"ground_fit"] = 1.0 - _between(t, 0.20, ground_release)
	pose[&"ground_on_art"] = pose.ground_fit > 0.0001
	for side: StringName in SIDES:
		_recovery_foot(pose, base, gather, side, t, both_armed)
	if not both_armed:
		_recovery_palm(pose, brace, t)
	pose[&"support"] = "back" if t < 0.30 else ("near" if t > 0.88 else "far")
	return pose


static func _recovery_foot(pose: Dictionary, base: Dictionary, gather: Dictionary,
		side: StringName, t: float, both_armed: bool) -> void:
	var near := side == &"near"
	var ready: Vector2 = base[_id(side, "sole")]
	var catch_at := (0.355 if near else 0.29) if both_armed else (0.409 if near else 0.347)
	var first_plant := Vector2(9.0 if near else 24.0, ready.y)
	var step := _between(t, 0.675 if near else 0.855, 0.865 if near else 0.965)
	var plant := _between(t, 0.18, catch_at)
	var sole: Vector2
	var pitch := 0.0
	if t < catch_at:
		sole = (gather[_id(side, "sole")] as Vector2).lerp(first_plant, plant)
		sole.y -= 2.3 * _hump(plant)
		pitch = lerpf(float(gather[_id(side, "foot_deg")]), 0.0, plant)
	else:
		sole = first_plant.lerp(ready, step)
		sole.y -= _hump(step) * (4.3 if near else 2.5)
		pitch = -_hump(step) * 7.0
	_foot_target(pose, side, sole, pitch, t >= catch_at and (step <= 0.0 or step >= 1.0))


static func _support_side(base: Dictionary) -> StringName:
	if not _armed(base, &"far"):
		return &"far"
	return &"near" if not _armed(base, &"near") else &""


static func _recovery_palm(pose: Dictionary, side: StringName, t: float) -> void:
	if t <= PALM_OPEN or t >= PALM_CLOSE:
		return
	var info: Array = SUPPORT_PALMS[side]
	var grip := (info[3] as Vector2) - (info[2] as Vector2)
	var lift := _between(t, PALM_OPEN, PALM_PLANT) * (1.0 - _between(t, PALM_RELEASE, PALM_LIFTED))
	pose[_id(side, "empty_style")] = &"support"
	pose[_id(side, "grip")] = (pose[_id(side, "grip")] as Vector2).lerp(grip, lift)
	pose[_id(side, "hand_deg")] = lerpf(float(pose[_id(side, "hand_deg")]), info[1], lift)
	if t >= PALM_PLANT and t <= PALM_RELEASE:
		pose[&"support_hand"] = side
		pose[&"support_hand_px"] = info[0]
		pose[&"support_hand_anchor"] = info[3]


static func _relax_empty_hands(pose: Dictionary) -> Dictionary:
	for side: StringName in SIDES:
		if not _armed(pose, side):
			pose[_id(side, "empty_style")] = &"support"
	return pose


static func _set_body(pose: Dictionary, pelvis: Vector2, turns: Vector4, scarf: float, expression: StringName) -> void:
	pose.pelvis = pelvis
	pose.pelvis_deg = turns.x
	pose.torso_deg = turns.y
	pose.neck_deg = turns.z
	pose.head_deg = turns.w
	pose[&"scarf_tail_deg"] = scarf
	pose[&"fit_standing_knees"] = false
	pose[&"expression"] = expression


static func _foot_from_angles(pose: Dictionary, side: StringName, angles: Vector3) -> void:
	var pelvis_spec: Dictionary = ART.PARTS[&"pelvis"]
	var hip := (pose.pelvis as Vector2) + _socket(pelvis_spec, _id(side, "hip")).rotated(deg_to_rad(pose.pelvis_deg))
	var ankle := hip + _span(angles.x, LEG.x) + _span(angles.y, LEG.y)
	var spec: Dictionary = ART.PARTS[_id(side, "lower_leg")]
	var pitch := deg_to_rad(angles.z)
	var center: Vector2 = ((spec.sole_px as Vector2) - (spec.end_px as Vector2)).rotated(pitch)
	var bottom := -INF
	for sample_px: Vector2 in spec.sole_outline_px:
		bottom = maxf(bottom, (sample_px - (spec.end_px as Vector2)).rotated(pitch).y)
	_foot_target(pose, side, ankle + Vector2(center.x, bottom) * float(spec.units_per_px), angles.z, false)
	pose[_id(side, "leg_bend")] = _bend(angles.x, angles.y)


static func _foot_target(pose: Dictionary, side: StringName, sole: Vector2, pitch: float, planted: bool) -> void:
	pose[_id(side, "sole")] = sole
	pose[_id(side, "foot_deg")] = pitch
	pose[_id(side, "planted")] = planted


static func _arm_from_angles(pose: Dictionary, side: StringName, angles: Vector3) -> void:
	var hand := _shoulder(pose, side) + _span(angles.x, ARM.x) + _span(angles.y, ARM.y) + _span(angles.z, ARM.z)
	pose[_id(side, "grip")] = hand
	pose[_id(side, "hand_deg")] = angles.z
	pose[_id(side, "arm_bend")] = _bend(angles.x, angles.y)
	var blade := angles.z + SHAFT_FROM_PALM
	pose[_id(side, "weapon_deg")] = blade
	if side == &"near":
		pose.weapon_deg = blade


static func _blend(from: Dictionary, to: Dictionary, amount: float) -> Dictionary:
	if amount <= 0.0:
		return from.duplicate(true)
	if amount >= 1.0:
		return to.duplicate(true)
	var pose := to.duplicate(true)
	for field: StringName in [&"pelvis", &"near_sole", &"far_sole", &"near_grip", &"far_grip"]:
		pose[field] = (from[field] as Vector2).lerp(to[field], amount)
	for field: StringName in [&"pelvis_deg", &"torso_deg", &"neck_deg", &"head_deg", &"scarf_tail_deg",
			&"near_foot_deg", &"far_foot_deg", &"near_hand_deg", &"far_hand_deg", &"weapon_deg", &"near_weapon_deg", &"far_weapon_deg"]:
		var initial := deg_to_rad(float(from.get(field, 0.0)))
		var target := deg_to_rad(float(to.get(field, 0.0)))
		pose[field] = rad_to_deg(lerp_angle(initial, target, amount))
	for side: StringName in SIDES:
		var contact := _id(side, "planted")
		pose[contact] = bool(from.get(contact, true)) and bool(to.get(contact, true))
	pose[&"ground_fit"] = lerpf(float(from.get(&"ground_fit", 0.0)), float(to.get(&"ground_fit", 0.0)), amount)
	pose[&"ground_on_art"] = pose.ground_fit > 0.0001
	pose[&"fit_standing_knees"] = false
	return pose


static func _key(track: Array, t: float) -> Array:
	for index: int in range(1, track.size()):
		var next: Array = track[index]
		if t <= float(next[0]):
			var previous: Array = track[index - 1]
			var progress := clampf(inverse_lerp(float(previous[0]), float(next[0]), t), 0.0, 1.0)
			return _mix(previous, next, lerpf(progress, smoothstep(0.0, 1.0, progress), 0.52))
	return (track.back() as Array).duplicate()


static func _mix(from: Array, to: Array, weight: float) -> Array:
	var frame := from.duplicate()
	for index: int in frame.size():
		var value: Variant = from[index]
		if value is Vector2 or value is Vector3 or value is Vector4:
			frame[index] = value.lerp(to[index], weight)
		else:
			frame[index] = lerpf(float(value), float(to[index]), weight)
	return frame


static func _item_angle(pose: Dictionary, side: StringName) -> float:
	return float(pose.get(_id(side, "weapon_deg"), pose.weapon_deg))


static func _armed(pose: Dictionary, side: StringName) -> bool:
	return not StringName(pose.get(_id(side, "item"), &"")).is_empty()


static func _span(degrees: float, length: float) -> Vector2:
	return Vector2.from_angle(deg_to_rad(degrees)) * length


static func _bend(upper: float, lower: float) -> float:
	return -1.0 if angle_difference(deg_to_rad(upper), deg_to_rad(lower)) > 0.0 else 1.0


static func _socket(spec: Dictionary, id: StringName) -> Vector2:
	return (spec.sockets_px[id] - spec.pivot_px) * float(spec.units_per_px)


static func _shoulder(pose: Dictionary, side: StringName) -> Vector2:
	var pelvis_spec: Dictionary = ART.PARTS[&"pelvis"]
	var waist_offset: Vector2 = (pelvis_spec.end_px - pelvis_spec.pivot_px) * float(pelvis_spec.units_per_px)
	var waist := (pose.pelvis as Vector2) + waist_offset.rotated(deg_to_rad(pose.pelvis_deg))
	return waist + _socket(ART.PARTS[&"torso"], _id(side, "shoulder")).rotated(deg_to_rad(pose.torso_deg))


static func _between(value: float, start: float, end: float) -> float:
	return smoothstep(start, end, value)


static func _hump(progress: float) -> float:
	return 4.0 * progress * (1.0 - progress)


static func _id(side: StringName, suffix: String) -> StringName:
	return StringName(str(side) + "_" + suffix)

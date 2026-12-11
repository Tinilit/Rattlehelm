extends RefCounted
## Authored right-facing attack poses for the Ember Guard rig.
## Keys pose the full body against fixed soles. Joint rotations determine the
## wrist target, so the grip travels with the arm's actual two-link reach.

const ART := preload("res://actors/ember_guard/guard_art.gd")
const UPPER := 23.0
const LOWER := 22.0
const HAND := 8.0
const GRIP_AXIS := -81.8

# Duration, active, combo, trail, movement release and chain entry in seconds.
# The far arm and other weapon profiles scale these time marks together.
const TIMING := {
	&"horizontal": [0.46, Vector2(0.146, 0.226), Vector2(0.197, 0.344), Vector2(0.137, 0.249), 0.347, 0.289],
	&"reverse": [0.40, Vector2(0.106, 0.182), Vector2(0.161, 0.293), Vector2(0.097, 0.205), 0.299, 0.247],
	&"overhead": [0.54, Vector2(0.203, 0.287), Vector2(0.275, 0.406), Vector2(0.189, 0.310), 0.421, 0.382],
	&"thrust": [0.35, Vector2(0.104, 0.163), Vector2(0.141, 0.251), Vector2(0.101, 0.167), 0.253, 0.215],
}
const FAR_TEMPO := {&"horizontal": 1.04, &"reverse": 1.05, &"overhead": 1.035, &"thrust": 0.98}
const DAGGER_TEMPO := {&"horizontal": 0.82, &"reverse": 0.80, &"overhead": 0.88, &"thrust": 0.79}
const AXE_TEMPO := {&"horizontal": 1.22, &"reverse": 1.18, &"overhead": 1.28, &"thrust": 1.18}

# Each row describes phase, hip offset, body turns (pelvis, chest, neck, head),
# striking arm (upper, forearm, wrist-to-palm), supporting arm, and scarf turn.
# Joint angles are in actor space. Positive rotation points down on screen.
const NEAR_KEYS := {
	&"horizontal": [
		[0.15, Vector2(-5.5, 1.8), Vector4(-5, -11, 1, -1), Vector3(111, 5, -18), Vector3(91, -34, -28), 8.0],
		[0.25, Vector2(-7.1, 3.2), Vector4(-10, -17, 2, -5), Vector3(137, -10, -39), Vector3(97, -43, -37), 21.0],
		[0.326, Vector2(-0.8, 2.0), Vector4(0, -2, 4, -2), Vector3(87, 25, 45), Vector3(105, -37, -27), 19.0],
		[0.414, Vector2(7.5, 3.3), Vector4(10, 16, 3, 5), Vector3(65, 34, 64), Vector3(121, -24, -17), -8.0],
		[0.500, Vector2(9.4, 5.1), Vector4(14, 21, 4, 9), Vector3(83, 49, 83), Vector3(133, -15, -13), -27.0],
		[0.629, Vector2(8.2, 5.7), Vector4(11, 16, 1, 7), Vector3(113, 69, 106), Vector3(125, -33, -26), -18.0],
		[0.775, Vector2(3.3, 3.0), Vector4(5, 6, -1, 2), Vector3(100, 41, 58), Vector3(108, -38, -30), 2.0],
	],
	&"reverse": [
		[0.12, Vector2(8.0, 5.5), Vector4(11, 16, 1, 7), Vector3(113, 69, 106), Vector3(125, -33, -26), -18.0],
		[0.235, Vector2(8.3, 5.6), Vector4(12, 15, 2, 6), Vector3(108, 60, 96), Vector3(122, -28, -24), -22.0],
		[0.329, Vector2(6.2, 3.4), Vector4(5, 7, 2, 3), Vector3(65, 26, 48), Vector3(108, -38, -28), -12.0],
		[0.457, Vector2(0.7, 1.7), Vector4(-5, -5, -2, -4), Vector3(39, -10, 13), Vector3(90, -43, -37), 12.0],
		[0.618, Vector2(-4.6, 0.9), Vector4(-10, -15, -4, -8), Vector3(19, -30, 3), Vector3(83, -46, -38), 28.0],
		[0.781, Vector2(-2.2, 1.6), Vector4(-5, -6, -1, -3), Vector3(40, -15, 10), Vector3(90, -42, -33), 12.0],
	],
	&"overhead": [
		[0.15, Vector2(-4.7, 2.5), Vector4(-5, -9, -1, -4), Vector3(34, -42, -17), Vector3(96, -46, -35), 10.0],
		[0.342, Vector2(-6.8, 3.4), Vector4(-10, -17, -6, -13), Vector3(-55, -19, -13), Vector3(115, -51, -43), 24.0],
		[0.409, Vector2(-3.0, 2.2), Vector4(-3, -11, -4, -8), Vector3(-43, -12, -3), Vector3(111, -42, -35), 19.0],
		[0.474, Vector2(7.3, 4.5), Vector4(10, 15, 3, 5), Vector3(31, -2, 37), Vector3(120, -29, -22), -9.0],
		[0.543, Vector2(9.8, 7.4), Vector4(15, 24, 7, 13), Vector3(77, 39, 83), Vector3(130, -14, -11), -32.0],
		[0.708, Vector2(8.1, 8.0), Vector4(13, 20, 6, 11), Vector3(108, 68, 112), Vector3(129, -26, -21), -27.0],
		[0.837, Vector2(4.0, 4.3), Vector4(6, 10, 3, 5), Vector3(95, 47, 68), Vector3(112, -32, -25), 0.0],
	],
	&"thrust": [
		[0.198, Vector2(-7.1, 3.0), Vector4(-8, -16, -1, -4), Vector3(129, 27, 68), Vector3(106, -42, -34), 15.0],
		[0.283, Vector2(-2.5, 2.7), Vector4(-3, -7, 1, -1), Vector3(95, 29, 69), Vector3(119, -36, -29), 12.0],
		[0.334, Vector2(5.7, 3.4), Vector4(5, 10, 2, 3), Vector3(58, 29, 75), Vector3(129, -22, -19), -4.0],
		[0.399, Vector2(11.2, 4.6), Vector4(13, 19, 3, 6), Vector3(39, 28, 74), Vector3(137, -18, -13), -22.0],
		[0.463, Vector2(11.0, 5.2), Vector4(13, 18, 4, 8), Vector3(42, 30, 75), Vector3(134, -20, -16), -26.0],
		[0.553, Vector2(8.8, 5.3), Vector4(9, 13, 4, 7), Vector3(61, 41, 77), Vector3(124, -25, -21), -17.0],
		[0.682, Vector2(3.7, 2.9), Vector4(4, 5, 2, 3), Vector3(88, 35, 67), Vector3(110, -32, -27), -2.0],
		[0.810, Vector2(1.3, 1.5), Vector4(1, 2, 0, 1), Vector3(92, 21, 43), Vector3(104, -38, -27), 5.0],
	],
}
const FAR_KEYS := {
	&"horizontal": [
		[0.14, Vector2(-4.1, 1.3), Vector4(-4, -8, 0, -1), Vector3(101, -2, -19), Vector3(88, -38, -27), 7.0],
		[0.242, Vector2(-6.1, 2.9), Vector4(-8, -15, 1, -4), Vector3(124, -13, -37), Vector3(95, -44, -33), 18.0],
		[0.324, Vector2(-0.4, 1.6), Vector4(0, -2, 2, -1), Vector3(87, 20, 42), Vector3(100, -41, -30), 16.0],
		[0.405, Vector2(6.0, 2.8), Vector4(8, 12, 4, 5), Vector3(60, 29, 59), Vector3(118, -37, -31), -7.0],
		[0.493, Vector2(8.3, 4.3), Vector4(12, 17, 3, 8), Vector3(74, 42, 78), Vector3(123, -33, -26), -24.0],
		[0.629, Vector2(6.9, 5.0), Vector4(10, 14, 0, 6), Vector3(103, 61, 101), Vector3(117, -41, -33), -16.0],
		[0.779, Vector2(3.0, 2.6), Vector4(5, 6, -2, 2), Vector3(96, 31, 54), Vector3(100, -42, -31), 4.0],
	],
	&"reverse": [
		[0.13, Vector2(6.9, 5.0), Vector4(10, 14, 0, 6), Vector3(103, 61, 101), Vector3(117, -41, -33), -16.0],
		[0.231, Vector2(7.0, 5.4), Vector4(11, 13, 1, 5), Vector3(100, 55, 91), Vector3(119, -35, -28), -20.0],
		[0.326, Vector2(5.6, 3.0), Vector4(4, 6, 2, 3), Vector3(63, 23, 48), Vector3(111, -39, -31), -9.0],
		[0.457, Vector2(0.5, 1.5), Vector4(-5, -6, -1, -4), Vector3(42, -15, 1), Vector3(88, -43, -35), 13.0],
		[0.620, Vector2(-4.9, 0.6), Vector4(-11, -14, -4, -7), Vector3(28, -43, -24), Vector3(84, -48, -38), 25.0],
		[0.775, Vector2(-2.0, 1.4), Vector4(-5, -7, -2, -3), Vector3(51, -32, -12), Vector3(96, -43, -32), 11.0],
	],
	&"overhead": [
		[0.15, Vector2(-3.9, 2.2), Vector4(-4, -8, -2, -4), Vector3(24, -62, -41), Vector3(100, -44, -34), 10.0],
		[0.347, Vector2(-6.3, 2.9), Vector4(-9, -16, -4, -11), Vector3(-75, -30, -18), Vector3(113, -49, -39), 21.0],
		[0.408, Vector2(-3.3, 2.0), Vector4(-3, -10, -3, -7), Vector3(-42, -29, -11), Vector3(108, -44, -34), 17.0],
		[0.475, Vector2(5.8, 3.9), Vector4(9, 13, 3, 5), Vector3(31, -6, 32), Vector3(124, -30, -25), -7.0],
		[0.542, Vector2(9.5, 6.8), Vector4(14, 22, 6, 11), Vector3(72, 32, 76), Vector3(132, -23, -20), -27.0],
		[0.707, Vector2(7.4, 7.7), Vector4(12, 18, 5, 10), Vector3(101, 61, 106), Vector3(126, -29, -24), -25.0],
		[0.833, Vector2(3.5, 4.0), Vector4(6, 8, 2, 5), Vector3(95, 41, 63), Vector3(112, -38, -30), 1.0],
	],
	&"thrust": [
		[0.198, Vector2(-6.3, 2.7), Vector4(-7, -14, -1, -4), Vector3(130, 22, 59), Vector3(102, -45, -36), 14.0],
		[0.283, Vector2(-2.1, 2.5), Vector4(-3, -6, 0, -1), Vector3(93, 24, 63), Vector3(113, -43, -33), 10.0],
		[0.334, Vector2(4.6, 3.1), Vector4(5, 8, 2, 2), Vector3(53, 26, 72), Vector3(128, -32, -27), -4.0],
		[0.395, Vector2(9.9, 4.2), Vector4(11, 16, 3, 5), Vector3(36, 24, 70), Vector3(133, -29, -23), -18.0],
		[0.464, Vector2(9.6, 4.6), Vector4(11, 16, 4, 7), Vector3(39, 26, 72), Vector3(129, -32, -26), -24.0],
		[0.552, Vector2(7.7, 4.7), Vector4(8, 11, 3, 6), Vector3(57, 35, 73), Vector3(119, -35, -28), -15.0],
		[0.680, Vector2(3.2, 2.8), Vector4(3, 4, 1, 3), Vector3(84, 29, 59), Vector3(111, -43, -30), -2.0],
		[0.804, Vector2(1.2, 1.5), Vector4(1, 2, 0, 1), Vector3(91, 17, 41), Vector3(106, -44, -32), 4.0],
	],
}


static func profile(attack: StringName, side: StringName, weapon_profile: StringName = &"sword") -> Dictionary:
	if not TIMING.has(attack) or side not in [&"near", &"far"]:
		return {}
	var timing: Array = TIMING[attack]
	var tempo := float(FAR_TEMPO[attack]) if side == &"far" else 1.0
	var weapon := _weapon_kind(weapon_profile)
	if weapon == &"axe" and attack == &"thrust":
		return {}
	if weapon == &"dagger":
		tempo *= float(DAGGER_TEMPO[attack])
	elif weapon == &"axe":
		tempo *= float(AXE_TEMPO[attack])
	var active: Vector2 = timing[1] * tempo
	return {
		&"duration": float(timing[0]) * tempo,
		&"startup": active.x,
		&"active": active,
		&"combo": timing[2] * tempo,
		&"trail": timing[3] * tempo,
		&"release": float(timing[4]) * tempo,
		&"chain_at": float(timing[5]) * tempo,
	}


static func sample(attack: StringName, side: StringName, time: float, base: Dictionary, weapon_profile: StringName = &"sword") -> Dictionary:
	var result := base.duplicate(true)
	var windows := profile(attack, side, weapon_profile)
	if windows.is_empty() or time <= 0.0 or time >= float(windows.duration):
		return result

	var phase := time / float(windows.duration)
	var opposite := &"far" if side == &"near" else &"near"
	var initial_strike := _base_arm(base, side)
	var initial_support := _base_arm(base, opposite)
	var rest := [0.0, Vector2.ZERO, Vector4.ZERO, initial_strike, initial_support, 0.0]
	var keys: Array = (NEAR_KEYS if side == &"near" else FAR_KEYS)[attack]
	var finish := rest.duplicate()
	finish[0] = 1.0
	var previous := rest
	var next := finish
	for key: Array in keys:
		if phase < float(key[0]):
			next = key
			break
		previous = key

	var weight := inverse_lerp(float(previous[0]), float(next[0]), phase)
	var easing := 1.0 if previous == rest or next == finish else 0.26
	weight = lerpf(weight, smoothstep(0.0, 1.0, weight), easing)
	var pelvis := (previous[1] as Vector2).lerp(next[1], weight)
	var turns := (previous[2] as Vector4).lerp(next[2], weight)
	var strike := (previous[3] as Vector3).lerp(next[3], weight)
	var support := (previous[4] as Vector3).lerp(next[4], weight)
	var scarf := lerpf(float(previous[5]), float(next[5]), weight)
	var weapon := _weapon_kind(weapon_profile)
	var winding := smoothstep(0.0, 0.24, phase) * (1.0 - smoothstep(0.28, 0.48, phase))
	var power := smoothstep(0.23, 0.41, phase) * (1.0 - smoothstep(0.60, 0.94, phase))
	match weapon:
		&"dagger":
			if attack == &"thrust":
				pelvis += Vector2(0.45, 0.5) * power
				turns.y += power
				strike += Vector3(-2.0, -1.0, -4.0) * power
			else:
				pelvis += Vector2(2.0, -0.8) * power
				turns.y += 2.2 * power
				strike += Vector3(-7.0, 1.5, -4.0) * power
		&"axe":
			pelvis += Vector2(-1.7, 0.9) * winding + Vector2(1.3, 1.9) * power
			turns.y += -4.5 * winding + 3.2 * power
			turns.w += 2.1 * power
			strike += Vector3(2.0, 4.0, 7.0) * power
			scarf -= 5.0 * power

	result[&"pelvis"] = (base.pelvis as Vector2) + pelvis
	result[&"pelvis_deg"] = float(base.pelvis_deg) + turns.x
	result[&"torso_deg"] = float(base.torso_deg) + turns.y
	result[&"neck_deg"] = float(base.neck_deg) + turns.z
	result[&"head_deg"] = float(base.head_deg) + turns.w
	result[&"scarf_tail_deg"] = float(base.get(&"scarf_tail_deg", 0.0)) + scarf
	result[&"fit_standing_knees"] = false
	result[&"attack_phase"] = phase
	result[&"attack_side"] = side
	var active: Vector2 = windows.active
	if time >= active.x - 0.035 and time <= float(windows.chain_at) + 0.025:
		result[&"expression"] = &"effort"
	if not StringName(base.get(_id(opposite, &"item"), &"")).is_empty():
		support = initial_support.lerp(support, 0.40)
	_write_arm(result, side, strike)
	_write_arm(result, opposite, support)
	if (attack == &"overhead" and phase > 0.16 and phase < 0.435) \
			or (attack == &"horizontal" and phase > 0.17 and phase < 0.30):
		_windup_layers(result, side)
	return result


static func _weapon_kind(weapon_profile: StringName) -> StringName:
	match weapon_profile:
		&"dagger", &"short": return &"dagger"
		&"axe", &"heavy": return &"axe"
		_: return &"sword"


static func _id(side: StringName, channel: StringName) -> StringName:
	return StringName("%s_%s" % [side, channel])


static func _shoulder(pose: Dictionary, side: StringName) -> Vector2:
	var hips: Dictionary = ART.PARTS[&"pelvis"]
	var chest: Dictionary = ART.PROFILE_PARTS[&"torso"] if pose.get(&"profile", false) else ART.PARTS[&"torso"]
	var waist_local := (hips.end_px as Vector2) - (hips.pivot_px as Vector2)
	var shoulder_local: Vector2 = chest.sockets_px[_id(side, &"shoulder")] - chest.pivot_px
	return (pose.pelvis as Vector2) \
		+ (waist_local * float(hips.units_per_px)).rotated(deg_to_rad(pose.pelvis_deg)) \
		+ (shoulder_local * float(chest.units_per_px)).rotated(deg_to_rad(pose.torso_deg))


static func _base_arm(pose: Dictionary, side: StringName) -> Vector3:
	var hand := float(pose[_id(side, &"hand_deg")])
	if not StringName(pose.get(_id(side, &"item"), &"")).is_empty():
		hand = float(pose.get(_id(side, &"weapon_deg"), pose.get(&"weapon_deg", hand + GRIP_AXIS))) - GRIP_AXIS
	var wrist := (pose[_id(side, &"grip")] as Vector2) - Vector2.from_angle(deg_to_rad(hand)) * HAND
	var aim := wrist - _shoulder(pose, side)
	var span := clampf(aim.length(), 11.7, UPPER + LOWER - 0.025)
	var bend := float(pose.get(_id(side, &"arm_bend"), 1.0))
	var elbow := aim.angle() + bend * acos(clampf((UPPER * UPPER + span * span - LOWER * LOWER) / (2.0 * UPPER * span), -1.0, 1.0))
	var forearm := (Vector2.from_angle(aim.angle()) * span - Vector2.from_angle(elbow) * UPPER).angle()
	return Vector3(rad_to_deg(elbow), rad_to_deg(forearm), hand)


static func _write_arm(pose: Dictionary, side: StringName, angles: Vector3) -> void:
	var hand := clampf(angles.z, angles.y - 47.0, angles.y + 47.0)
	var upper := Vector2.from_angle(deg_to_rad(angles.x)) * UPPER
	var forearm := Vector2.from_angle(deg_to_rad(angles.y)) * LOWER
	var palm := Vector2.from_angle(deg_to_rad(hand)) * HAND
	pose[_id(side, &"grip")] = _shoulder(pose, side) + upper + forearm + palm
	pose[_id(side, &"hand_deg")] = hand
	pose[_id(side, &"weapon_deg")] = hand + GRIP_AXIS
	pose[_id(side, &"arm_bend")] = 1.0 if angles.x >= angles.y else -1.0


static func _windup_layers(pose: Dictionary, side: StringName) -> void:
	var layers: Dictionary = pose.get(&"layers", {}).duplicate()
	if side == &"near":
		layers.merge({
			&"near_upper_arm": 52, &"near_pauldron": 53,
			&"near_forearm": 54, &"near_bracer": 56, &"near_hand": 57,
		}, true)
	else:
		layers.merge({
			&"far_forearm": 51, &"far_bracer": 53, &"far_hand": 56,
		}, true)
	pose[&"layers"] = layers

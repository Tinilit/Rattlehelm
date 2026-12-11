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
		[0.24, Vector2(-4.7, 1.8), Vector4(-6, -13, 1, -2), Vector3(134, 4, -33), Vector3(100, -38, -30), 12.0],
		[0.326, Vector2(-0.6, 1.0), Vector4(-1, -3, 2, 0), Vector3(85, 29, 49), Vector3(96, -35, -23), 16.0],
		[0.414, Vector2(5.9, 2.8), Vector4(8, 13, 4, 4), Vector3(74, 37, 61), Vector3(113, -31, -20), -5.0],
		[0.500, Vector2(7.6, 3.7), Vector4(11, 17, 2, 5), Vector3(92, 53, 83), Vector3(125, -28, -18), -22.0],
		[0.629, Vector2(6.1, 4.0), Vector4(9, 14, 0, 3), Vector3(117, 70, 106), Vector3(121, -37, -25), -13.0],
		[0.765, Vector2(3.0, 2.6), Vector4(4, 7, 0, 1), Vector3(100, 42, 58), Vector3(108, -38, -30), 3.0],
	],
	&"reverse": [
		[0.19, Vector2(3.8, 3.6), Vector4(7, 8, 1, 4), Vector3(119, 67, 99), Vector3(113, -36, -22), -11.0],
		[0.277, Vector2(4.5, 3.1), Vector4(8, 9, 2, 3), Vector3(86, 51, 71), Vector3(115, -29, -23), -16.0],
		[0.358, Vector2(4.0, 1.9), Vector4(3, 3, 1, 1), Vector3(62, 22, 40), Vector3(99, -35, -27), -9.0],
		[0.459, Vector2(2.1, 0.6), Vector4(-3, -2, -1, -3), Vector3(48, -8, 17), Vector3(88, -38, -31), 12.0],
		[0.618, Vector2(-1.9, 0.2), Vector4(-6, -10, -3, -6), Vector3(22, -30, 0), Vector3(83, -45, -37), 23.0],
		[0.768, Vector2(-0.8, 1.2), Vector4(-3, -4, -1, -2), Vector3(42, -16, 9), Vector3(90, -42, -33), 10.0],
	],
	&"overhead": [
		[0.19, Vector2(-2.1, 0.9), Vector4(-4, -6, -1, -3), Vector3(28, -43, -15), Vector3(99, -41, -31), 9.0],
		[0.348, Vector2(-3.8, 1.4), Vector4(-7, -11, -5, -9), Vector3(-44, -12, -14), Vector3(109, -45, -36), 17.0],
		[0.408, Vector2(-1.5, 1.3), Vector4(-2, -5, -3, -4), Vector3(-34, -4, -7), Vector3(102, -42, -32), 15.0],
		[0.474, Vector2(5.9, 3.0), Vector4(8, 13, 2, 3), Vector3(37, -5, 31), Vector3(117, -28, -22), -8.0],
		[0.543, Vector2(7.8, 5.8), Vector4(13, 20, 6, 9), Vector3(79, 36, 77), Vector3(127, -16, -12), -26.0],
		[0.708, Vector2(6.2, 6.1), Vector4(11, 16, 6, 8), Vector3(110, 68, 110), Vector3(129, -30, -20), -21.0],
		[0.825, Vector2(3.4, 3.5), Vector4(5, 8, 3, 3), Vector3(95, 48, 68), Vector3(112, -32, -25), 1.0],
	],
	&"thrust": [
		[0.22, Vector2(-3.6, 1.5), Vector4(-3, -8, 0, -2), Vector3(117, 37, 63), Vector3(103, -38, -27), 10.0],
		[0.310, Vector2(2.4, 2.1), Vector4(3, 4, 1, 1), Vector3(84, 45, 75), Vector3(121, -26, -17), 5.0],
		[0.403, Vector2(9.3, 3.0), Vector4(10, 14, 3, 4), Vector3(57, 41, 81), Vector3(129, -18, -14), -16.0],
		[0.508, Vector2(8.5, 3.4), Vector4(9, 13, 3, 4), Vector3(62, 43, 78), Vector3(123, -25, -21), -21.0],
		[0.614, Vector2(4.7, 2.3), Vector4(4, 6, 1, 2), Vector3(85, 47, 74), Vector3(109, -31, -24), -7.0],
		[0.755, Vector2(1.6, 1.2), Vector4(1, 2, 0, 0), Vector3(92, 22, 43), Vector3(104, -38, -27), 4.0],
	],
}
const FAR_KEYS := {
	&"horizontal": [
		[0.23, Vector2(-4.1, 0.9), Vector4(-5, -10, -1, -3), Vector3(112, -7, -23), Vector3(91, -39, -26), 11.0],
		[0.323, Vector2(-0.2, 0.7), Vector4(0, -4, 0, 0), Vector3(91, 24, 42), Vector3(96, -42, -29), 14.0],
		[0.407, Vector2(4.5, 2.0), Vector4(6, 9, 3, 3), Vector3(67, 29, 55), Vector3(113, -42, -31), -6.0],
		[0.492, Vector2(6.9, 2.8), Vector4(9, 13, 1, 4), Vector3(80, 43, 78), Vector3(115, -38, -28), -19.0],
		[0.629, Vector2(5.1, 3.6), Vector4(7, 11, 0, 3), Vector3(106, 60, 96), Vector3(111, -45, -35), -12.0],
		[0.769, Vector2(2.5, 2.2), Vector4(3, 6, 0, 1), Vector3(98, 31, 55), Vector3(99, -41, -32), 4.0],
	],
	&"reverse": [
		[0.18, Vector2(3.9, 3.4), Vector4(6, 8, 1, 3), Vector3(109, 59, 93), Vector3(106, -43, -29), -10.0],
		[0.279, Vector2(4.1, 2.8), Vector4(6, 9, 2, 3), Vector3(83, 44, 68), Vector3(113, -38, -29), -14.0],
		[0.350, Vector2(3.2, 1.8), Vector4(2, 3, 1, 0), Vector3(62, 17, 38), Vector3(100, -39, -27), -6.0],
		[0.458, Vector2(1.5, 0.6), Vector4(-3, -4, -1, -4), Vector3(50, -15, -5), Vector3(81, -41, -34), 12.0],
		[0.618, Vector2(-2.2, 0.0), Vector4(-7, -10, -3, -5), Vector3(36, -49, -45), Vector3(81, -46, -36), 20.0],
		[0.770, Vector2(-0.9, 1.3), Vector4(-3, -5, -2, -2), Vector3(56, -34, -21), Vector3(95, -44, -33), 10.0],
	],
	&"overhead": [
		[0.17, Vector2(-1.7, 0.7), Vector4(-3, -6, -2, -4), Vector3(27, -67, -45), Vector3(102, -45, -32), 9.0],
		[0.349, Vector2(-4.4, 1.3), Vector4(-7, -12, -5, -8), Vector3(-69, -24, -18), Vector3(113, -44, -33), 15.0],
		[0.407, Vector2(-1.7, 1.1), Vector4(-2, -5, -3, -4), Vector3(-32, -18, -14), Vector3(106, -44, -34), 14.0],
		[0.475, Vector2(4.1, 2.8), Vector4(7, 10, 2, 3), Vector3(38, -7, 27), Vector3(121, -31, -26), -7.0],
		[0.542, Vector2(7.4, 5.1), Vector4(12, 17, 6, 7), Vector3(75, 33, 71), Vector3(130, -26, -24), -23.0],
		[0.707, Vector2(5.8, 5.8), Vector4(10, 14, 5, 7), Vector3(103, 62, 103), Vector3(124, -33, -26), -20.0],
		[0.827, Vector2(2.8, 3.3), Vector4(5, 6, 2, 3), Vector3(95, 41, 62), Vector3(112, -38, -30), 2.0],
	],
	&"thrust": [
		[0.21, Vector2(-3.3, 1.5), Vector4(-4, -7, -1, -2), Vector3(123, 24, 51), Vector3(102, -43, -33), 9.0],
		[0.309, Vector2(1.2, 1.8), Vector4(3, 3, 1, 1), Vector3(88, 35, 66), Vector3(113, -38, -29), 4.0],
		[0.400, Vector2(8.2, 2.7), Vector4(9, 12, 2, 3), Vector3(52, 34, 76), Vector3(124, -33, -25), -14.0],
		[0.509, Vector2(7.8, 3.2), Vector4(9, 11, 2, 3), Vector3(57, 37, 73), Vector3(119, -36, -27), -19.0],
		[0.615, Vector2(4.2, 2.1), Vector4(4, 5, 1, 1), Vector3(83, 38, 68), Vector3(109, -40, -30), -7.0],
		[0.753, Vector2(1.4, 1.2), Vector4(1, 2, 0, 0), Vector3(93, 16, 39), Vector3(106, -44, -32), 3.0],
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
	if not StringName(base.get(_id(opposite, &"item"), &"")).is_empty():
		support = initial_support.lerp(support, 0.40)
	_write_arm(result, side, strike)
	_write_arm(result, opposite, support)
	if attack == &"overhead" and phase > 0.16 and phase < 0.435:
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

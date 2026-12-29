extends RefCounted
## Authored right-facing attack poses for the Ember Guard rig.
## Keys pose the full body against fixed soles. Joint rotations determine the
## wrist target, so the grip travels with the arm's actual two-link reach.

const ART := preload("res://actors/ember_guard/guard_art.gd")
const UPPER := 23.0
const LOWER := 22.0
const HAND := 8.0
const GRIP_AXIS := -81.8

# Original key clock: duration, active, combo, trail, movement release and
# chain entry, all in seconds. The same warp retimes these marks and the keys.
const TIMING := {
	&"horizontal": [0.46, Vector2(0.146, 0.226), Vector2(0.197, 0.344), Vector2(0.137, 0.249), 0.347, 0.289],
	&"reverse": [0.40, Vector2(0.106, 0.182), Vector2(0.161, 0.293), Vector2(0.097, 0.205), 0.299, 0.247],
	&"overhead": [0.54, Vector2(0.203, 0.287), Vector2(0.275, 0.406), Vector2(0.189, 0.310), 0.421, 0.382],
	&"thrust": [0.35, Vector2(0.104, 0.163), Vector2(0.141, 0.251), Vector2(0.101, 0.167), 0.253, 0.215],
}
# The cuts retain the blade speed between the windup and the active end.
# Thrust also gives the forward extension more time.
const PACING := {
	&"horizontal": {"duration": 0.550, "windup_end": 0.115, "windup_extra": 0.041, "follow_extra": 0.025},
	&"reverse": {"duration": 0.480, "windup_end": 0.092, "windup_extra": 0.033, "follow_extra": 0.024},
	&"overhead": {"duration": 0.650, "windup_end": 0.183, "windup_extra": 0.055, "follow_extra": 0.032},
	&"thrust": {"duration": 0.500, "windup_end": 0.064, "windup_extra": 0.050, "strike_extra": 0.020, "follow_extra": 0.028},
}
const FAR_TEMPO := {&"horizontal": 1.04, &"reverse": 1.05, &"overhead": 1.035, &"thrust": 0.98}
const DAGGER_TEMPO := {&"horizontal": 0.82, &"reverse": 0.80, &"overhead": 0.96, &"thrust": 0.79}
const HEAVY_TEMPO := {&"horizontal": 1.22, &"reverse": 1.18, &"overhead": 1.28, &"thrust": 1.18}
const BLUNT_TEMPO := {&"horizontal": 1.07, &"reverse": 1.03, &"overhead": 1.12}
const FAR_WINDUP := {&"horizontal": Vector2(0.092, 0.286), &"overhead": Vector2(0.087, 0.402)}
const FAR_WINDUP_DEPTHS := {&"far_forearm": 53, &"far_bracer": 54, &"far_hand": 56}

# Each row describes phase, hip offset, body turns (pelvis, chest, neck, head),
# striking arm (upper, forearm, wrist-to-palm), supporting arm, and scarf turn.
# Joint angles are in actor space. Positive rotation points down on screen.
const NEAR_KEYS := {
	&"horizontal": [
		[0.143, Vector2(-6.0, 2.9), Vector4(-6, -12, 1, -1), Vector3(114, 2, -25), Vector3(88, -38, -31), 11.0],
		[0.249, Vector2(-8.8, 5.0), Vector4(-13, -21, 2, -7), Vector3(137, -10, -43), Vector3(89, -53, -46), 29.0],
		[0.326, Vector2(-1.8, 3.4), Vector4(-1, -4, 4, -3), Vector3(91, 27, 44), Vector3(106, -41, -32), 25.0],
		[0.408, Vector2(8.7, 3.5), Vector4(13, 20, 5, 7), Vector3(58, 32, 65), Vector3(123, -21, -14), -11.0],
		[0.499, Vector2(11.5, 5.8), Vector4(15, 25, 5, 11), Vector3(79, 46, 85), Vector3(138, -16, -12), -34.0],
		[0.629, Vector2(10.5, 6.8), Vector4(13, 21, 3, 9), Vector3(112, 74, 111), Vector3(128, -34, -27), -23.0],
		[0.779, Vector2(4.0, 4.0), Vector4(5, 8, 0, 4), Vector3(100, 44, 61), Vector3(110, -39, -31), 0.0],
	],
	&"reverse": [
		[0.121, Vector2(10.3, 6.6), Vector4(13, 21, 3, 9), Vector3(112, 73, 111), Vector3(128, -34, -27), -22.0],
		[0.228, Vector2(9.1, 7.2), Vector4(10, 14, 2, 7), Vector3(116, 63, 101), Vector3(119, -43, -36), -25.0],
		[0.328, Vector2(5.9, 4.6), Vector4(4, 6, 1, 3), Vector3(69, 24, 48), Vector3(103, -44, -37), -13.0],
		[0.457, Vector2(-0.8, 1.8), Vector4(-5, -6, -3, -6), Vector3(34, -13, 11), Vector3(91, -52, -46), 18.0],
		[0.618, Vector2(-6.6, 1.5), Vector4(-13, -18, -5, -11), Vector3(13, -24, 5), Vector3(85, -61, -47), 35.0],
		[0.792, Vector2(-2.9, 2.6), Vector4(-6, -8, -2, -5), Vector3(40, -11, 15), Vector3(94, -48, -37), 15.0],
	],
	&"overhead": [
		[0.13, Vector2(-4.5, 2.6), Vector4(-6, -11, -2, -2), Vector3(57, -46, -26), Vector3(106, -45, -35), 13.0],
		[0.237, Vector2(-7.1, 2.0), Vector4(-10, -17, -3, -6), Vector3(-17, -98, -54), Vector3(115, -54, -43), 23.0],
		[0.338, Vector2(-7.4, 1.1), Vector4(-10, -18, -3, 7), Vector3(-114, -124, -77), Vector3(121, -56, -47), 29.0],
		[0.365, Vector2(-2.7, 1.3), Vector4(-4, -9, -2, 2), Vector3(-91, -116, -70), Vector3(117, -47, -40), 27.0],
		[0.435, Vector2(5.1, 4.8), Vector4(8, 9, 0, 0), Vector3(-20, -57, -19), Vector3(119, -42, -34), 3.0],
		[0.484, Vector2(11.0, 7.0), Vector4(14, 22, 5, 9), Vector3(36, -7, 37), Vector3(133, -26, -24), -24.0],
		[0.548, Vector2(13.0, 9.0), Vector4(18, 30, 8, 15), Vector3(76, 40, 85), Vector3(138, -12, -9), -36.0],
		[0.658, Vector2(11.9, 9.5), Vector4(16, 28, 8, 15), Vector3(103, 70, 114), Vector3(137, -21, -15), -30.0],
		[0.785, Vector2(6.3, 6.5), Vector4(8, 16, 5, 9), Vector3(102, 58, 94), Vector3(124, -27, -23), -13.0],
		[0.890, Vector2(2.8, 3.0), Vector4(3, 5, 1, 4), Vector3(93, 36, 59), Vector3(108, -39, -31), 6.0],
	],
	&"thrust": [
		[0.181, Vector2(-8.5, 3.8), Vector4(-11, -18, -2, -5), Vector3(139, 22, 68), Vector3(106, -42, -34), 18.0],
		[0.265, Vector2(-3.7, 3.2), Vector4(-5, -9, 0, -2), Vector3(112, 26, 70), Vector3(117, -35, -28), 14.0],
		[0.326, Vector2(6.6, 3.8), Vector4(6, 12, 2, 3), Vector3(55, 29, 75), Vector3(132, -42, -34), -6.0],
		[0.400, Vector2(14.1, 5.5), Vector4(15, 22, 3, 8), Vector3(38, 27, 73), Vector3(137, -38, -32), -27.0],
		[0.459, Vector2(13.9, 5.7), Vector4(15, 21, 4, 9), Vector3(40, 28, 74), Vector3(135, -39, -32), -31.0],
		[0.550, Vector2(10.8, 6.0), Vector4(10, 16, 4, 8), Vector3(63, 41, 75), Vector3(128, -41, -34), -22.0],
		[0.681, Vector2(4.5, 3.7), Vector4(5, 6, 2, 4), Vector3(91, 35, 67), Vector3(110, -34, -26), -3.0],
		[0.815, Vector2(1.5, 1.5), Vector4(1, 2, 0, 1), Vector3(92, 21, 43), Vector3(104, -38, -27), 6.0],
	],
}
const FAR_KEYS := {
	&"horizontal": [
		[0.137, Vector2(-4.8, 2.3), Vector4(-5, -9, 0, -2), Vector3(105, -6, -23), Vector3(88, -40, -30), 9.0],
		[0.244, Vector2(-7.6, 4.0), Vector4(-11, -18, 1, -6), Vector3(131, -14, -44), Vector3(92, -50, -40), 24.0],
		[0.323, Vector2(-1.2, 2.8), Vector4(-1, -3, 3, -2), Vector3(90, 19, 39), Vector3(104, -45, -34), 20.0],
		[0.401, Vector2(7.1, 3.0), Vector4(10, 15, 4, 7), Vector3(55, 25, 61), Vector3(120, -36, -29), -8.0],
		[0.492, Vector2(10.4, 5.2), Vector4(14, 21, 4, 10), Vector3(72, 43, 80), Vector3(130, -34, -29), -28.0],
		[0.629, Vector2(9.0, 6.2), Vector4(12, 18, 2, 8), Vector3(104, 63, 106), Vector3(121, -41, -35), -21.0],
		[0.781, Vector2(3.7, 3.5), Vector4(5, 8, -1, 3), Vector3(98, 34, 57), Vector3(100, -43, -32), 1.0],
	],
	&"reverse": [
		[0.139, Vector2(8.4, 5.5), Vector4(11, 17, 2, 7), Vector3(100, 59, 104), Vector3(121, -41, -35), -20.0],
		[0.229, Vector2(8.3, 6.7), Vector4(10, 13, 2, 7), Vector3(104, 57, 96), Vector3(115, -44, -35), -25.0],
		[0.329, Vector2(4.9, 4.2), Vector4(4, 5, 1, 2), Vector3(62, 21, 47), Vector3(99, -48, -37), -13.0],
		[0.457, Vector2(-0.6, 1.8), Vector4(-6, -7, -3, -6), Vector3(36, -18, -4), Vector3(88, -54, -43), 17.0],
		[0.622, Vector2(-7.0, 1.1), Vector4(-12, -16, -5, -10), Vector3(22, -40, -30), Vector3(82, -60, -46), 31.0],
		[0.788, Vector2(-2.5, 2.2), Vector4(-6, -7, -3, -4), Vector3(50, -29, -10), Vector3(91, -46, -36), 13.0],
	],
	&"overhead": [
		[0.142, Vector2(-3.8, 2.4), Vector4(-5, -8, -2, -2), Vector3(45, -60, -38), Vector3(104, -42, -34), 11.0],
		[0.244, Vector2(-6.6, 1.6), Vector4(-9, -16, -4, -7), Vector3(-27, -98, -57), Vector3(117, -47, -40), 21.0],
		[0.347, Vector2(-6.4, 0.7), Vector4(-10, -17, -4, -11), Vector3(-78, -101, -62), Vector3(121, -53, -45), 25.0],
		[0.389, Vector2(-1.9, 1.9), Vector4(-4, -9, -3, -6), Vector3(-65, -90, -51), Vector3(116, -48, -41), 23.0],
		[0.438, Vector2(4.5, 4.2), Vector4(7, 7, 0, 0), Vector3(-19, -52, -14), Vector3(121, -43, -34), 1.0],
		[0.492, Vector2(9.5, 6.9), Vector4(13, 20, 5, 8), Vector3(34, -2, 38), Vector3(138, -36, -29), -21.0],
		[0.548, Vector2(11.6, 8.7), Vector4(17, 27, 7, 13), Vector3(72, 36, 79), Vector3(142, -29, -20), -31.0],
		[0.667, Vector2(10.8, 9.2), Vector4(14, 24, 7, 14), Vector3(104, 63, 106), Vector3(135, -38, -30), -25.0],
		[0.795, Vector2(5.8, 6.0), Vector4(7, 12, 4, 7), Vector3(102, 52, 89), Vector3(124, -40, -30), -9.0],
		[0.892, Vector2(2.3, 2.8), Vector4(3, 5, 1, 4), Vector3(92, 32, 55), Vector3(107, -43, -33), 4.0],
	],
	&"thrust": [
		[0.179, Vector2(-7.3, 3.2), Vector4(-8, -16, -1, -5), Vector3(138, 17, 59), Vector3(105, -47, -36), 16.0],
		[0.263, Vector2(-3.0, 3.0), Vector4(-3, -8, 0, -2), Vector3(108, 23, 66), Vector3(116, -43, -34), 12.0],
		[0.326, Vector2(5.3, 3.5), Vector4(5, 11, 2, 3), Vector3(53, 26, 72), Vector3(129, -31, -24), -6.0],
		[0.396, Vector2(12.5, 4.8), Vector4(12, 19, 3, 7), Vector3(35, 23, 69), Vector3(135, -29, -21), -24.0],
		[0.465, Vector2(12.3, 5.1), Vector4(12, 19, 4, 8), Vector3(38, 25, 71), Vector3(132, -31, -25), -28.0],
		[0.550, Vector2(9.9, 5.7), Vector4(9, 14, 3, 7), Vector3(59, 35, 72), Vector3(120, -36, -27), -19.0],
		[0.683, Vector2(4.0, 3.5), Vector4(4, 5, 1, 4), Vector3(85, 28, 59), Vector3(109, -43, -30), -3.0],
		[0.811, Vector2(1.5, 1.5), Vector4(1, 2, 0, 1), Vector3(90, 18, 40), Vector3(106, -43, -33), 4.0],
	],
}


static func profile(attack: StringName, side: StringName, weapon_profile: StringName = &"sword",
		item_tempo: float = 1.0) -> Dictionary:
	if not TIMING.has(attack) or side not in [&"near", &"far"] \
			or not is_finite(item_tempo) or item_tempo <= 0.0:
		return {}
	var timing: Array = TIMING[attack]
	var side_tempo := float(FAR_TEMPO[attack]) if side == &"far" else 1.0
	var tempo := item_tempo * side_tempo
	var weapon := _weapon_kind(weapon_profile)
	if weapon in [&"heavy", &"blunt"] and attack == &"thrust":
		return {}
	if weapon == &"dagger":
		tempo *= float(DAGGER_TEMPO[attack])
		# Even a short blade must clear the crest and turn the shoulder
		# before the forward cut, particularly after a low reverse slash.
		if attack == &"overhead":
			tempo = maxf(tempo, 0.955 * side_tempo)
	elif weapon == &"heavy":
		tempo *= float(HEAVY_TEMPO[attack])
	elif weapon == &"blunt":
		tempo *= float(BLUNT_TEMPO[attack])
	var clock := _clock_points(attack)
	var active := _retime_window(timing[1], clock) * tempo
	return {
		&"duration": clock.back().y * tempo,
		&"startup": active.x,
		&"active": active,
		&"combo": _retime_window(timing[2], clock) * tempo,
		&"trail": _retime_window(timing[3], clock) * tempo,
		&"release": _retime(timing[4], clock, false) * tempo,
		&"chain_at": _retime(timing[5], clock, false) * tempo,
	}


static func authored_phase(attack: StringName, seconds: float, duration: float) -> float:
	if not PACING.has(attack) or not is_finite(seconds) or not is_finite(duration) or duration <= 0.0:
		return 0.0
	var clock := _clock_points(attack)
	var end: Vector2 = clock.back()
	var elapsed := clampf(seconds / duration, 0.0, 1.0) * end.y
	return _retime(elapsed, clock, true) / end.x


static func time_at_phase(attack: StringName, phase: float, duration: float) -> float:
	if not PACING.has(attack) or not is_finite(phase) or not is_finite(duration) or duration <= 0.0:
		return 0.0
	var clock := _clock_points(attack)
	var end: Vector2 = clock.back()
	return _retime(clampf(phase, 0.0, 1.0) * end.x, clock, false) / end.y * duration


static func _clock_points(attack: StringName) -> Array[Vector2]:
	var timing: Array = TIMING[attack]
	var pace: Dictionary = PACING[attack]
	var windup: float = pace.windup_end
	var through_strike: float = timing[1].y
	var through_follow: float = timing[5]
	var windup_extra: float = pace.windup_extra
	var strike_offset := windup_extra + float(pace.get(&"strike_extra", 0.0))
	return [
		Vector2.ZERO,
		Vector2(windup, windup + windup_extra),
		Vector2(through_strike, through_strike + strike_offset),
		Vector2(through_follow, through_follow + strike_offset + float(pace.follow_extra)),
		Vector2(timing[0], pace.duration),
	]


static func _retime_window(window: Vector2, clock: Array[Vector2]) -> Vector2:
	return Vector2(_retime(window.x, clock, false), _retime(window.y, clock, false))


static func _retime(seconds: float, clock: Array[Vector2], to_authored: bool) -> float:
	var source := 1 if to_authored else 0
	var target := 1 - source
	for index in range(1, clock.size()):
		var before: Vector2 = clock[index - 1]
		var after: Vector2 = clock[index]
		if seconds <= after[source]:
			return remap(seconds, before[source], after[source], before[target], after[target])
	return clock.back()[target]


static func sample(attack: StringName, side: StringName, time: float, base: Dictionary,
		weapon_profile: StringName = &"sword", item_tempo: float = 1.0, airborne: bool = false) -> Dictionary:
	var result := base.duplicate(true)
	var windows := profile(attack, side, weapon_profile, item_tempo)
	if windows.is_empty():
		return result
	result[&"attack_side"] = side
	# Return the whole far grip behind the coat as the blade leaves contact,
	# before the elbow folds back across the body or movement cuts recovery short.
	if side == &"far" and time > windows.active.y:
		result[&"layers"] = EmberGuard.FAR_RESERVE_DEPTHS
	if time <= 0.0 or time >= float(windows.duration):
		return result

	var phase := authored_phase(attack, time, windows.duration)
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
		&"heavy":
			pelvis += Vector2(-1.7, 0.9) * winding + Vector2(1.3, 1.9) * power
			turns.y += -4.5 * winding + 3.2 * power
			turns.w += 2.1 * power
			strike += Vector3(2.0, 4.0, 7.0) * power
			scarf -= 5.0 * power
		&"blunt":
			pelvis += Vector2(-0.8, 0.6) * winding + Vector2(0.6, 0.6) * power
			turns.y += -2.8 * winding + 1.6 * power
			strike += Vector3(0.0, 2.0, 4.0) * power

	if not airborne:
		result[&"pelvis"] = (base.pelvis as Vector2) + pelvis
		result[&"pelvis_deg"] = float(base.pelvis_deg) + turns.x
		result[&"fit_standing_knees"] = false
	result[&"torso_deg"] = float(base.torso_deg) + turns.y
	result[&"neck_deg"] = float(base.neck_deg) + turns.z
	result[&"head_deg"] = float(base.head_deg) + turns.w
	result[&"scarf_tail_deg"] = float(base.get(&"scarf_tail_deg", 0.0)) + scarf
	result[&"attack_phase"] = phase
	result[_id(side, &"wrist_alignment")] = 0.0
	var active: Vector2 = windows.active
	if time >= active.x - 0.035 and time <= float(windows.chain_at) + 0.025:
		result[&"expression"] = &"effort"
	if not StringName(base.get(_id(opposite, &"item"), &"")).is_empty():
		support = initial_support.lerp(support, 0.40)
		if side == &"near" or attack in [&"horizontal", &"thrust"]:
			support = _reserve_arm(attack, opposite, support, phase)
	_write_arm(result, side, strike)
	_write_arm(result, opposite, support)
	if not airborne:
		if attack == &"thrust" or attack == &"overhead":
			_place_lead_step(result, attack, side, phase)
		else:
			var forward := phase > 0.33 if attack == &"horizontal" else phase < 0.40
			result[&"support"] = &"far" if forward and phase < 0.78 else &"near"
	_attack_layers(result, attack, side, phase)
	return result


static func _weapon_kind(weapon_profile: StringName) -> StringName:
	match weapon_profile:
		&"dagger", &"short": return &"dagger"
		&"heavy": return &"heavy"
		&"blunt": return &"blunt"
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
	var grip_axis := float(pose.get(_id(side, &"grip_axis_deg"), GRIP_AXIS))
	if not StringName(pose.get(_id(side, &"item"), &"")).is_empty():
		hand = float(pose.get(_id(side, &"weapon_deg"), pose.get(&"weapon_deg", hand + grip_axis))) - grip_axis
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
	pose[_id(side, &"weapon_deg")] = hand + float(pose.get(_id(side, &"grip_axis_deg"), GRIP_AXIS))
	pose[_id(side, &"arm_bend")] = 1.0 if angles.x >= angles.y else -1.0


static func _place_lead_step(pose: Dictionary, attack: StringName, side: StringName, phase: float) -> void:
	# The marked lead sole stays on one rail through contact. Its approach
	# and recovery are separate small steps, with the rear sole kept down.
	var thrust := attack == &"thrust"
	var advance: Vector2 = Vector2(0.162, 0.296) if thrust else Vector2(0.249, 0.380)
	var recover: Vector2 = Vector2(0.573, 0.713) if thrust else Vector2(0.600, 0.706)
	var distance := 9.6 if thrust else 7.1
	if side == &"far":
		distance *= 0.88
		advance -= Vector2(0.004, 0.006)
	var outbound := clampf(inverse_lerp(advance.x, advance.y, phase), 0.0, 1.0)
	var inbound := clampf(inverse_lerp(recover.x, recover.y, phase), 0.0, 1.0)
	var shift := distance * (smoothstep(0.0, 1.0, outbound) - smoothstep(0.0, 1.0, inbound))
	var rise := 4.0 * outbound * (1.0 - outbound)
	var fall := 4.0 * inbound * (1.0 - inbound)
	var lift := rise * (4.2 if thrust else 4.4) + fall * 2.5
	pose[&"far_sole"] = (pose.far_sole as Vector2) + Vector2(shift, -lift)
	pose[&"far_foot_deg"] = rise * -7.0 + fall * 4.0
	pose[&"far_planted"] = lift <= 0.0001
	pose[&"support"] = &"far" if phase >= advance.y and phase <= recover.x else &"near"


static func _reserve_arm(attack: StringName, reserve: StringName, arm: Vector3, phase: float) -> Vector3:
	# The supporting point stays outside the active sweep. Keep the far
	# point high for low cuts, and carry it low for rising or overhead cuts.
	var tuck := Vector3(156.0, 134.0, 160.0)
	if reserve == &"far":
		tuck = Vector3(93.0, 65.0, 108.0) if attack in [&"reverse", &"overhead"] \
			else Vector3(27.0, -75.0, -40.0)
	var reach := smoothstep(0.0, 0.21, phase) * (1.0 - smoothstep(0.78, 0.99, phase))
	return arm.lerp(tuck, reach * 0.92)


static func _attack_layers(pose: Dictionary, attack: StringName, side: StringName, phase: float) -> void:
	if side != &"far":
		return
	# The far striking arm can pass behind the head while it winds up.
	var windup: Vector2 = FAR_WINDUP.get(attack, Vector2.ZERO)
	if phase >= windup.x and phase < windup.y:
		var layers: Dictionary = pose.get(&"layers", {}).duplicate()
		layers.merge(FAR_WINDUP_DEPTHS, true)
		pose[&"layers"] = layers

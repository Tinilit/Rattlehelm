extends RefCounted

const JUMP_DURATION := 0.79
const JUMP_TAKEOFF := 0.10
const JUMP_FLIGHT := 0.55

const REST := {
	&"torso": 0.0,
	&"head": 0.0,
	&"arm_screen_left": 0.0,
	&"arm_screen_right": 0.0,
	&"leg_screen_left": 0.0,
	&"leg_screen_right": 0.0,
	&"shift": Vector2.ZERO,
	&"left_shift": Vector2.ZERO,
	&"right_shift": Vector2.ZERO,
	&"height": 0.0,
	&"contacts": Vector2.ONE,
	&"blade_behind": false,
}

const JUMP := [
	[0.0, {}],
	[0.083, {&"torso": 3.5, &"head": -1.0, &"arm_screen_left": 8.0,
		&"arm_screen_right": 6.0, &"shift": Vector2(-0.5, 1.4),
		&"left_shift": Vector2(0.0, -1.1), &"right_shift": Vector2(0.0, -1.4)}],
	[JUMP_TAKEOFF / JUMP_DURATION, {&"torso": 2.0, &"head": -2.0,
		&"arm_screen_left": 2.0, &"arm_screen_right": -9.0,
		&"leg_screen_left": 5.0, &"leg_screen_right": -4.0}],
	[0.30, {&"torso": -3.0, &"head": -3.0, &"arm_screen_left": 13.0,
		&"arm_screen_right": -24.0, &"leg_screen_left": 16.0, &"leg_screen_right": -19.0,
		&"right_shift": Vector2(1.0, -1.4), &"left_shift": Vector2(-0.7, -0.6)}],
	[0.479, {&"torso": -6.0, &"head": 1.0, &"arm_screen_left": 16.0,
		&"arm_screen_right": -28.0, &"leg_screen_left": 20.0, &"leg_screen_right": -16.0,
		&"right_shift": Vector2(1.3, -1.0), &"left_shift": Vector2(-1.1, -0.7)}],
	[0.67, {&"torso": 2.0, &"head": 2.0, &"arm_screen_left": 5.0,
		&"arm_screen_right": -16.0, &"leg_screen_left": 10.0, &"leg_screen_right": -9.0}],
	[(JUMP_TAKEOFF + JUMP_FLIGHT) / JUMP_DURATION, {&"torso": 3.0, &"head": 1.0,
		&"arm_screen_left": 1.0, &"arm_screen_right": -7.0,
		&"leg_screen_left": 1.0, &"leg_screen_right": -2.0}],
	[0.889, {&"torso": 5.0, &"head": 5.0, &"arm_screen_left": 8.0,
		&"arm_screen_right": 8.0, &"shift": Vector2(1.1, 2.1),
		&"left_shift": Vector2(0.0, -2.0), &"right_shift": Vector2(0.0, -2.2)}],
	[1.0, {}],
]

const ATTACK := [
	[0.0, {}],
	[0.115, {&"torso": -1.7, &"head": 1.0, &"arm_screen_left": -4.0,
		&"arm_screen_right": -17.0, &"leg_screen_left": 1.0, &"shift": Vector2(-1.0, 0.0)}],
	[0.278, {&"torso": -4.3, &"head": 2.6, &"arm_screen_left": -10.0,
		&"arm_screen_right": -48.0, &"leg_screen_left": 3.0, &"leg_screen_right": 1.5,
		&"shift": Vector2(-3.2, 0.0)}],
	[0.310, {&"torso": -3.6, &"head": 2.1, &"arm_screen_left": -8.0,
		&"arm_screen_right": -45.0, &"leg_screen_left": 3.0, &"leg_screen_right": 1.5,
		&"shift": Vector2(-2.9, 0.0)}],
	[0.501, {&"torso": 8.6, &"head": -4.5, &"arm_screen_left": 14.0,
		&"arm_screen_right": 39.0, &"leg_screen_left": -4.0, &"leg_screen_right": -7.0,
		&"shift": Vector2(6.8, 0.0)}],
	[0.620, {&"torso": 9.6, &"head": -2.1, &"arm_screen_left": 17.0,
		&"arm_screen_right": 48.0, &"leg_screen_left": -4.6, &"leg_screen_right": -8.8,
		&"shift": Vector2(7.7, 0.0)}],
	[0.816, {&"torso": 3.1, &"head": -0.8, &"arm_screen_left": 6.0,
		&"arm_screen_right": 24.0, &"leg_screen_left": -2.0, &"leg_screen_right": -3.0,
		&"shift": Vector2(3.2, 0.0)}],
	[1.0, {}],
]

# Left arm rotations start from the equipped off-hand guard.
const OFFHAND_ATTACK := [
	[0.0, {}],
	[0.13, {&"torso": -2.5, &"head": 1.2, &"arm_screen_left": -28.0,
		&"arm_screen_right": 2.0, &"leg_screen_left": 3.0, &"leg_screen_right": 1.0,
		&"shift": Vector2(-2.2, 0.0)}],
	[0.27, {&"torso": -6.4, &"head": 3.7, &"arm_screen_left": -72.0,
		&"arm_screen_right": 6.2, &"leg_screen_left": 7.0, &"leg_screen_right": 3.4,
		&"shift": Vector2(-4.4, 0.0)}],
	[0.32, {&"torso": -4.5, &"head": 3.1, &"arm_screen_left": -69.0,
		&"arm_screen_right": 4.4, &"leg_screen_left": 6.0, &"leg_screen_right": 2.3,
		&"shift": Vector2(-3.4, 0.0)}],
	[0.501, {&"torso": 18.5, &"head": -7.0, &"arm_screen_left": -16.0,
		&"arm_screen_right": -17.7, &"leg_screen_left": 8.0, &"leg_screen_right": -18.5,
		&"left_shift": Vector2(0.4, 1.7), &"right_shift": Vector2(0.0, -0.8),
		&"shift": Vector2(19.0, 0.0)}],
	[0.620, {&"torso": 20.0, &"head": -6.4, &"arm_screen_left": -4.0,
		&"arm_screen_right": -18.3, &"leg_screen_left": 7.0, &"leg_screen_right": -20.0,
		&"left_shift": Vector2(0.4, 1.9), &"right_shift": Vector2(0.0, -1.0),
		&"shift": Vector2(20.0, 0.0)}],
	[0.71, {&"torso": 14.8, &"head": -4.1, &"arm_screen_left": 7.0,
		&"arm_screen_right": -13.7, &"leg_screen_left": 7.0, &"leg_screen_right": -13.8,
		&"left_shift": Vector2(0.3, 1.35), &"right_shift": Vector2(0.0, -0.5),
		&"shift": Vector2(14.1, 0.0)}],
	[0.85, {&"torso": 5.2, &"head": -2.0, &"arm_screen_left": 5.2,
		&"arm_screen_right": -4.7, &"leg_screen_left": 2.1, &"leg_screen_right": -5.0,
		&"shift": Vector2(5.4, 0.0)}],
	[1.0, {}],
]

const HURT := [
	[0.0, {}],
	[0.154, {&"torso": -8.5, &"head": -4.2, &"arm_screen_left": 17.0,
		&"arm_screen_right": 22.0, &"leg_screen_left": 5.0, &"leg_screen_right": 8.0,
		&"shift": Vector2(-4.0, 0.0)}],
	[0.270, {&"torso": -10.1, &"head": -7.0, &"arm_screen_left": 22.0,
		&"arm_screen_right": 26.0, &"leg_screen_left": 7.0, &"leg_screen_right": 9.0,
		&"shift": Vector2(-6.4, 0.0)}],
	[0.400, {&"torso": -8.8, &"head": -6.2, &"arm_screen_left": 17.0,
		&"arm_screen_right": 23.0, &"leg_screen_left": 5.0, &"leg_screen_right": 8.0,
		&"shift": Vector2(-5.9, 0.0)}],
	[0.715, {&"torso": -2.5, &"head": -2.9, &"arm_screen_left": 5.0,
		&"arm_screen_right": 8.5, &"leg_screen_left": 1.5, &"leg_screen_right": 3.0,
		&"shift": Vector2(-1.7, 0.0)}],
	[1.0, {}],
]

const DIE := [
	[0.0, {}],
	[0.145, {&"torso": 5.5, &"head": -2.5, &"arm_screen_left": 4.0,
		&"arm_screen_right": 13.0, &"leg_screen_left": 2.0, &"leg_screen_right": -2.0,
		&"shift": Vector2(1.0, 0.0)}],
	[0.257, {&"torso": 15.0, &"head": 0.5, &"arm_screen_left": 7.0,
		&"arm_screen_right": 45.0, &"leg_screen_left": 8.0, &"leg_screen_right": 0.0,
		&"shift": Vector2(3.9, 0.0)}],
	[0.438, {&"torso": 39.0, &"head": 4.0, &"arm_screen_left": 9.0,
		&"arm_screen_right": 96.0, &"leg_screen_left": 12.0, &"leg_screen_right": 5.0,
		&"shift": Vector2(12.5, 0.0)}],
	[0.571, {&"torso": 61.0, &"head": 4.0, &"arm_screen_left": 1.0,
		&"arm_screen_right": 112.0, &"leg_screen_left": 14.0, &"leg_screen_right": 13.0,
		&"shift": Vector2(20.7, 0.0), &"contacts": Vector2.ZERO}],
	[0.772, {&"torso": 88.0, &"head": 0.0, &"arm_screen_left": -18.0,
		&"arm_screen_right": 118.0, &"leg_screen_left": 6.0, &"leg_screen_right": 14.0,
		&"shift": Vector2(30.0, 0.0), &"contacts": Vector2.ZERO}],
	[0.908, {&"torso": 93.0, &"head": -3.4, &"arm_screen_left": -22.0,
		&"arm_screen_right": 114.0, &"leg_screen_left": -2.0, &"leg_screen_right": 10.5,
		&"shift": Vector2(32.4, 0.0), &"contacts": Vector2.ZERO}],
	[1.0, {&"torso": 93.0, &"head": -3.4, &"arm_screen_left": -22.0,
		&"arm_screen_right": 114.0, &"leg_screen_left": -2.0, &"leg_screen_right": 10.5,
		&"shift": Vector2(32.4, 0.0), &"contacts": Vector2.ZERO}],
]

const CLIPS := {
	&"jump": JUMP,
	&"attack": ATTACK,
	&"offhand_attack": OFFHAND_ATTACK,
	&"hurt": HURT,
	&"die": DIE,
}


func pose_at(clip: StringName, phase: float) -> Dictionary:
	var keys: Array = CLIPS.get(clip, [])
	if keys.is_empty():
		return REST.duplicate()

	return _sample(keys, clampf(phase, 0.0, 1.0))


func _sample(keys: Array, progress: float) -> Dictionary:
	var result := REST.duplicate()
	for index in range(1, keys.size()):
		var current: Array = keys[index]
		var end := float(current[0])
		if progress > end:
			continue
		var previous: Array = keys[index - 1]
		var start := float(previous[0])
		var amount := smoothstep(start, end, progress)
		var from_pose: Dictionary = previous[1]
		var to_pose: Dictionary = current[1]
		for channel: StringName in REST:
			var default_value: Variant = REST[channel]
			var from_value: Variant = from_pose.get(channel, default_value)
			var to_value: Variant = to_pose.get(channel, default_value)
			if default_value is Vector2:
				result[channel] = (from_value as Vector2).lerp(to_value as Vector2, amount)
			elif default_value is float:
				result[channel] = lerpf(float(from_value), float(to_value), amount)
			else:
				result[channel] = to_value if amount >= 0.5 else from_value
		break
	return result

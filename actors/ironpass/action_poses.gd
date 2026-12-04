extends RefCounted

const ART := preload("res://actors/ironpass/ironpass_art.gd")
const KNIFE_TIMING := preload("res://actors/combat/knife_throw_timing.gd")
const JUMP_DURATION := 0.79
const JUMP_TAKEOFF := 0.10
const JUMP_FLIGHT := 0.55
const KNIFE_SETTLE_TICK := 18
const KNIFE_GRIP_HEIGHT := -110.0
const KNIFE_READY_GRIP := Vector2(8.0, KNIFE_GRIP_HEIGHT)
const KNIFE_RETRACTED_GRIP := Vector2(-58.0, KNIFE_GRIP_HEIGHT)
const KNIFE_RELEASE_GRIP := Vector2(34.0, KNIFE_GRIP_HEIGHT)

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
	&"knife_angle": -32.0,
	&"knife_crouch": 0.0,
	&"offhand_extension": 0.0,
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

const SHIELD_BASH := [
	[0.0, {}],
	[0.16, {&"torso": -3.0, &"head": 1.5, &"arm_screen_left": 14.0,
		&"arm_screen_right": 2.2, &"leg_screen_left": 3.0,
		&"shift": Vector2(-2.7, 0.0)}],
	[0.31, {&"torso": -5.8, &"head": 3.0, &"arm_screen_left": 20.0,
		&"arm_screen_right": 4.4, &"leg_screen_left": 6.0, &"leg_screen_right": 2.0,
		&"shift": Vector2(-4.4, 0.0)}],
	[0.501, {&"torso": 13.0, &"head": -5.0, &"arm_screen_left": -56.0,
		&"arm_screen_right": -10.0, &"leg_screen_left": 6.0, &"leg_screen_right": -12.0,
		&"left_shift": Vector2(0.3, 1.1), &"right_shift": Vector2(0.0, -1.2),
		&"shift": Vector2(15.5, 0.0)}],
	[0.620, {&"torso": 14.2, &"head": -5.8, &"arm_screen_left": -48.0,
		&"arm_screen_right": -11.4, &"leg_screen_left": 6.5, &"leg_screen_right": -13.0,
		&"left_shift": Vector2(0.3, 1.2), &"right_shift": Vector2(0.0, -1.6),
		&"shift": Vector2(15.3, 0.0)}],
	[0.80, {&"torso": 6.0, &"head": -2.1, &"arm_screen_left": -22.0,
		&"arm_screen_right": -4.5, &"leg_screen_left": 4.0, &"leg_screen_right": -5.0,
		&"shift": Vector2(6.0, 0.0)}],
	[1.0, {}],
]

const KNIFE := [
	[0.0, {}],
	[float(KNIFE_TIMING.READY_TICK) / KNIFE_TIMING.DURATION, {&"torso": -1.8, &"head": 1.0,
		&"arm_screen_right": 1.5, &"leg_screen_left": 2.0, &"knife_angle": -5.0,
		&"shift": Vector2(-1.2, 0.0)}],
	[6.0 / KNIFE_TIMING.DURATION, {&"torso": -4.5, &"head": 2.3,
		&"arm_screen_right": 3.5, &"leg_screen_left": 5.0, &"leg_screen_right": 0.8,
		&"knife_angle": -8.0, &"knife_crouch": 3.5, &"shift": Vector2(-3.0, 0.0)}],
	[float(KNIFE_TIMING.RETRACT_TICK) / KNIFE_TIMING.DURATION, {&"torso": -7.0, &"head": 4.0,
		&"arm_screen_right": 5.3, &"leg_screen_left": 8.0, &"leg_screen_right": 2.5,
		&"knife_angle": -10.0, &"shift": Vector2(-4.0, 0.0)}],
	[11.0 / KNIFE_TIMING.DURATION, {&"torso": -1.0, &"head": 1.5,
		&"arm_screen_right": 1.0, &"leg_screen_left": 7.0, &"leg_screen_right": -3.0,
		&"knife_angle": -5.0, &"knife_crouch": 4.4, &"shift": Vector2(1.3, 0.0)}],
	[12.0 / KNIFE_TIMING.DURATION, {&"torso": 7.5, &"head": -2.8,
		&"arm_screen_right": -5.5, &"leg_screen_left": 7.0, &"leg_screen_right": -9.5,
		&"knife_angle": -2.0, &"knife_crouch": 2.0, &"shift": Vector2(6.8, 0.0)}],
	[float(KNIFE_TIMING.RELEASE_TICK) / KNIFE_TIMING.DURATION, {&"torso": 14.0, &"head": -5.2,
		&"arm_screen_left": -35.0, &"arm_screen_right": -10.5, &"leg_screen_left": 8.5,
		&"leg_screen_right": -15.0, &"knife_angle": 0.0, &"shift": Vector2(12.2, 0.0),
		&"left_shift": Vector2(0.2, 1.2), &"right_shift": Vector2(0.0, -1.3)}],
	[16.0 / KNIFE_TIMING.DURATION, {&"torso": 16.0, &"head": -6.0, &"arm_screen_left": -22.0,
		&"arm_screen_right": -12.5, &"leg_screen_left": 10.0, &"leg_screen_right": -17.0,
		&"shift": Vector2(13.0, 0.0),
		&"left_shift": Vector2(0.3, 1.4), &"right_shift": Vector2(0.0, -1.8)}],
	[20.0 / KNIFE_TIMING.DURATION, {&"torso": 10.0, &"head": -3.9, &"arm_screen_left": 8.0,
		&"arm_screen_right": -7.5, &"leg_screen_left": 7.0, &"leg_screen_right": -11.5,
		&"shift": Vector2(7.4, 0.0), &"right_shift": Vector2(0.0, -0.8)}],
	[0.876, {&"torso": 2.0, &"head": -0.8, &"arm_screen_left": 3.5,
		&"arm_screen_right": -1.4, &"leg_screen_left": 2.0, &"leg_screen_right": -2.1,
		&"shift": Vector2(1.8, 0.0)}],
	[1.0, {}],
]

const HURT := [
	[0.0, {}],
	[0.115, {&"torso": -10.0, &"head": -5.0, &"arm_screen_left": 15.0,
		&"arm_screen_right": 20.0, &"leg_screen_left": 6.0, &"leg_screen_right": -6.0,
		&"shift": Vector2(-1.5, 0.0)}],
	[0.245, {&"torso": -13.0, &"head": -8.0, &"arm_screen_left": 23.0,
		&"arm_screen_right": 27.0, &"leg_screen_left": 25.0, &"leg_screen_right": -5.0,
		&"shift": Vector2(-4.0, 0.0)}],
	[0.410, {&"torso": -10.0, &"head": -5.5, &"arm_screen_left": 17.0,
		&"arm_screen_right": 23.0, &"leg_screen_left": 27.0, &"leg_screen_right": 0.0,
		&"shift": Vector2(-4.6, 0.0)}],
	[0.575, {&"torso": -8.0, &"head": -4.0, &"arm_screen_left": 12.0,
		&"arm_screen_right": 15.0, &"leg_screen_left": 16.0, &"leg_screen_right": 20.0,
		&"shift": Vector2(-3.3, 0.0)}],
	[0.745, {&"torso": -5.0, &"head": -2.0, &"arm_screen_left": 7.0,
		&"arm_screen_right": 8.0, &"leg_screen_left": 9.0, &"leg_screen_right": 24.0,
		&"shift": Vector2(-2.0, 0.0)}],
	[0.885, {&"torso": -2.0, &"head": -1.0, &"arm_screen_left": 3.0,
		&"arm_screen_right": 4.0, &"leg_screen_left": 2.0, &"leg_screen_right": 9.0}],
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
	&"offhand_bash": SHIELD_BASH,
	&"knife": KNIFE,
	&"hurt": HURT,
	&"die": DIE,
}


func pose_at(clip: StringName, phase: float) -> Dictionary:
	var keys: Array = CLIPS.get(clip, [])
	if keys.is_empty():
		return REST.duplicate()

	return _sample(keys, clampf(phase, 0.0, 1.0))


func knife_pose(tick: float) -> Dictionary:
	var pose := pose_at(&"knife", tick / KNIFE_TIMING.DURATION)
	# Bring the shoulder below the track while the elbow folds, with both soles grounded.
	var hip_tuck := Vector2(0.0, -pose[&"knife_crouch"]).rotated(-deg_to_rad(pose[&"torso"]))
	pose[&"left_base"] = hip_tuck
	pose[&"right_base"] = hip_tuck
	return pose


func knife_grip_at(tick: float, resting_grip: Vector2) -> Vector2:
	if tick < KNIFE_TIMING.READY_TICK:
		return resting_grip.lerp(KNIFE_READY_GRIP, smoothstep(0.0, KNIFE_TIMING.READY_TICK, tick))
	if tick <= KNIFE_TIMING.RETRACT_TICK:
		return KNIFE_READY_GRIP.lerp(
			KNIFE_RETRACTED_GRIP, smoothstep(KNIFE_TIMING.READY_TICK, KNIFE_TIMING.RETRACT_TICK, tick)
		)
	if tick <= KNIFE_TIMING.RELEASE_TICK:
		var drive := inverse_lerp(KNIFE_TIMING.RETRACT_TICK, KNIFE_TIMING.RELEASE_TICK, tick)
		return KNIFE_RETRACTED_GRIP.lerp(KNIFE_RELEASE_GRIP, drive * sqrt(drive))
	return KNIFE_RELEASE_GRIP.lerp(
		resting_grip, smoothstep(KNIFE_TIMING.RELEASE_TICK, KNIFE_SETTLE_TICK, tick)
	)


func hurt_pose(progress: float, recoil_direction: float, grounded: bool) -> Dictionary:
	var phase := clampf(progress, 0.0, 1.0)
	var pose := pose_at(&"hurt", phase)
	var forward := recoil_direction > 0.0
	if forward:
		pose[&"torso"] = -pose[&"torso"]
		pose[&"head"] = -pose[&"head"]
		pose[&"shift"] = Vector2(-pose[&"shift"].x, pose[&"shift"].y)
		var rear_angle: float = pose[&"leg_screen_left"]
		pose[&"leg_screen_left"] = -pose[&"leg_screen_right"]
		pose[&"leg_screen_right"] = -rear_angle
	if not grounded or is_zero_approx(recoil_direction):
		pose[&"leg_screen_left"] *= 0.35
		pose[&"leg_screen_right"] *= 0.35
		return pose

	var first := 17.0 * smoothstep(0.09, 0.23, phase) * (1.0 - smoothstep(0.30, 0.43, phase))
	var second := 11.0 * smoothstep(0.41, 0.57, phase) * (1.0 - smoothstep(0.63, 0.77, phase))
	var up := Vector2.UP.rotated(-deg_to_rad(pose[&"torso"]))
	pose[&"left_base"] = up * (second if forward else first)
	pose[&"right_base"] = up * (first if forward else second)
	return pose


func offhand_sword_pose(phase: float, blade_mount: float, guard: float) -> Dictionary:
	var p := clampf(phase, 0.0, 1.0)
	var pose := pose_at(&"attack", p)
	var sweep := smoothstep(0.0, 0.18, p) * (1.0 - smoothstep(0.79, 1.0, p))
	var drive := smoothstep(0.31, 0.50, p) * (1.0 - smoothstep(0.65, 0.97, p))
	var reach := smoothstep(0.37, 0.50, p) * (1.0 - smoothstep(0.64, 0.89, p))
	var main_angle := deg_to_rad(pose[&"arm_screen_right"])
	pose[&"arm_screen_left"] = lerpf(guard, pose[&"arm_screen_right"] - blade_mount, sweep)
	pose[&"arm_screen_right"] = -0.74 * float(pose[&"torso"]) + 2.4 * sin(PI * p) - 24.0 * drive
	var torso_angle := deg_to_rad(pose[&"torso"])
	var lunge := Vector2(36.0, 9.0) * drive
	# Tuck both hips up together so the planted soles lower the torso into the lunge.
	var crouch := Vector2(0.0, -lunge.y).rotated(-torso_angle)
	pose[&"shift"] += Vector2(lunge.x, 0.0)
	pose[&"left_base"] = crouch
	pose[&"right_base"] = crouch
	if reach == 0.0:
		return pose

	var arm_angle := deg_to_rad(pose[&"arm_screen_left"])
	var main_shoulder: Vector2 = ART.PARTS[&"arm_screen_right"][3]
	var near_shoulder: Vector2 = ART.PARTS[&"arm_screen_left"][3]
	var main_grip: Vector2 = ART.PARTS[&"weapon"][3]
	var near_grip: Vector2 = ART.PARTS[&"shield"][3]
	var main_wrist := main_shoulder + main_grip.rotated(main_angle)
	# Aim the actual wrist at the main-hand grip after accounting for the torso's travel.
	var grip_target := main_wrist - near_shoulder - lunge.rotated(-torso_angle)
	var wrist := near_grip.rotated(arm_angle).lerp(grip_target, reach)
	var extended_grip := near_grip
	extended_grip.y = sqrt(maxf(0.0, wrist.length_squared() - near_grip.x ** 2))
	var reached_angle := wrist.angle() - extended_grip.angle()
	pose[&"arm_screen_left"] = rad_to_deg(reached_angle)
	pose[&"offhand_extension"] = extended_grip.y - near_grip.y
	# The wrist turns independently so the blade keeps the original strike angle.
	var blade_angle := lerp_angle(arm_angle + deg_to_rad(blade_mount), main_angle, reach)
	pose[&"offhand_mount"] = rad_to_deg(angle_difference(reached_angle, blade_angle))
	return pose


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

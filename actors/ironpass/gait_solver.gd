extends RefCounted

const LEFT_HIP := Vector2(-10.75, 8)
const RIGHT_HIP := Vector2(17.75, 8)
const HIP_SHIFT_LIMIT := 2.8
const FLOOR_Y := 59.49

# Near the center of the grounded boot's sole, in drawn pivot-relative units.
const FOOT_LANDMARK := Vector2(7.98, 49.97)
const SOLE_OUTLINE: Array[Vector2] = [
	Vector2(-15.20, 47.50), Vector2(-15.01, 47.88), Vector2(-14.44, 48.45),
	Vector2(-12.16, 49.21), Vector2(-10.26, 49.59), Vector2(-8.93, 49.78),
	Vector2(1.71, 51.11), Vector2(5.32, 51.49), Vector2(11.02, 51.49),
	Vector2(13.68, 51.30), Vector2(17.10, 50.92), Vector2(19.57, 50.54),
	Vector2(22.42, 49.97), Vector2(23.56, 49.59), Vector2(24.13, 49.02),
]


func pose_at(profile: Dictionary, phase: float, running: bool) -> Dictionary:
	var p := fposmod(phase, 1.0)
	var other := fposmod(p + 0.5, 1.0)
	var duration := maxf(0.01, float(profile.get(&"duration", 0.50 if running else 0.80)))
	var duty := clampf(float(profile.get(&"duty", 0.42 if running else 0.58)), 0.25, 0.75)
	var stride := maxf(0.0, float(profile.get(&"stride", 30.0 if running else 17.0)))
	var recovery := clampf(float(profile.get(&"recovery", 0.5)), 0.0, 1.0)
	var lift := maxf(0.0, float(profile.get(&"lift", 7.0 if running else 4.0)))
	var gap := maxf(0.0, 0.5 - duty)
	var transition := minf(0.035, gap * 0.25) if gap > 0.0 else 0.035
	var half_spacing := 0.5 * float(profile.get(&"spacing", 0.0))
	var rear_hip_advance := float(profile.get(&"rear_hip_advance", 0.0))
	var forward_lean := float(profile.get(&"lean", 10.0 if running else 0.8))
	var left_base := _base_delta(LEFT_HIP, -half_spacing + rear_hip_advance, forward_lean if running else 0.0)
	var right_base := _base_delta(RIGHT_HIP, half_spacing, forward_lean if running else 0.0)
	var left_hip := LEFT_HIP + left_base
	var right_hip := RIGHT_HIP + right_base
	var step_wave := cos(2.0 * TAU * p)
	var lean := forward_lean + (1.0 if running else 0.48) * step_wave
	var axis := deg_to_rad(lean)

	var left_track := _foot_track(p, duty, stride, recovery, lift)
	var right_track := _foot_track(other, duty, stride, recovery, lift)
	var angles := Vector2(_foot_angle(left_hip, left_track.x, axis), _foot_angle(right_hip, right_track.x, axis))
	var left_bottom := left_hip.rotated(axis).y + _sole_bottom(angles.x)
	var right_bottom := right_hip.rotated(axis).y + _sole_bottom(angles.y)
	var ground_offsets := Vector2(FLOOR_Y - left_bottom, FLOOR_Y - right_bottom)
	var clearances := Vector2(left_track.y, right_track.y)
	var contacts := Vector2(_contact(p, duty, transition), _contact(other, duty, transition))
	var body_y := _body_offset(ground_offsets, clearances, contacts, float(profile.get(&"bob", 0.6)) * step_wave)
	var offsets := (ground_offsets - clearances - Vector2.ONE * body_y).clamp(
		-Vector2.ONE * HIP_SHIFT_LIMIT, Vector2.ONE * HIP_SHIFT_LIMIT
	)
	return {
		&"torso": lean,
		&"head": -0.62 * lean + (1.3 if running else 0.65) * sin(TAU * p - 0.2),
		&"arm_screen_left": float(profile.get(&"left_arm", 9.0)) * cos(TAU * (p - 0.04)),
		&"arm_screen_right": float(profile.get(&"sword_low", 0.0))
			+ float(profile.get(&"right_arm", 12.0)) * cos(TAU * (other - 0.045)),
		&"leg_screen_left": rad_to_deg(angles.x) - lean,
		&"leg_screen_right": rad_to_deg(angles.y) - lean,
		&"left_base": left_base,
		&"right_base": right_base,
		&"left_shift": Vector2(0.0, offsets.x).rotated(-axis),
		&"right_shift": Vector2(0.0, offsets.y).rotated(-axis),
		&"shift": Vector2(0.0, body_y),
		&"height": _flight(p, duty, transition, float(profile.get(&"flight", 0.0))) if running else 0.0,
		&"contacts": contacts,
		&"path_speed": stride / (duration * duty),
	}


func _base_delta(hip: Vector2, across: float, lean: float) -> Vector2:
	# Seat the two hidden hips closer to level in a permanently pitched stance.
	var pivot_level := -(hip.x + across) * tan(deg_to_rad(lean))
	return Vector2(across, clampf(pivot_level, -3.4, 3.4))


func _foot_track(phase: float, duty: float, stride: float, recovery: float, lift: float) -> Vector2:
	if phase <= duty:
		return Vector2(stride * (0.5 - phase / duty), 0.0)

	var swing := (phase - duty) / (1.0 - duty)
	var squared := swing * swing
	var cubed := squared * swing
	var endpoint_velocity := -(1.0 - duty) / duty
	# The Hermite swing meets each ground segment with the same x velocity.
	var advance := 3.0 * squared - 2.0 * cubed + endpoint_velocity * (2.0 * cubed - 3.0 * squared + swing)
	var bulge := swing * (1.0 - swing)
	advance += (recovery - 0.5) * 4.0 * bulge * bulge
	var lift_wave := sin(PI * pow(swing, lerpf(1.14, 0.86, recovery)))
	return Vector2(stride * (advance - 0.5), lift * lift_wave * lift_wave)


func _foot_angle(hip: Vector2, sweep_x: float, torso_angle: float) -> float:
	var target_x := hip.x + FOOT_LANDMARK.x + sweep_x
	var relative_x := target_x - hip.rotated(torso_angle).x
	return acos(clampf(relative_x / FOOT_LANDMARK.length(), -0.98, 0.98)) - FOOT_LANDMARK.angle()


func _sole_bottom(angle: float) -> float:
	var normal := Vector2(sin(angle), cos(angle))
	var bottom := -INF
	for point in SOLE_OUTLINE:
		bottom = maxf(bottom, point.dot(normal))
	return bottom


func _contact(phase: float, duty: float, transition: float) -> float:
	return 1.0 - smoothstep(duty - transition, duty + transition, phase) + smoothstep(1.0 - transition, 1.0, phase)


func _body_offset(ground: Vector2, clearance: Vector2, contacts: Vector2, bob: float) -> float:
	var lowest_sole_offset := minf(ground.x, ground.y)
	var weight := contacts.x + contacts.y
	var preferred := ground.dot(contacts) / weight if weight > 0.0 else lowest_sole_offset
	var body_y := lerpf(lowest_sole_offset, preferred, maxf(contacts.x, contacts.y)) + bob

	# Shared torso lift frees room for the swing hip while preserving the support.
	var clearance_limit := minf(ground.x - clearance.x, ground.y - clearance.y) + HIP_SHIFT_LIMIT
	var support_limit := maxf(
		ground.x - HIP_SHIFT_LIMIT - (1.0 - contacts.x) * 32.0,
		ground.y - HIP_SHIFT_LIMIT - (1.0 - contacts.y) * 32.0
	)
	body_y = minf(body_y, maxf(clearance_limit, support_limit))
	return minf(body_y, lowest_sole_offset + HIP_SHIFT_LIMIT)


func _flight(phase: float, duty: float, transition: float, height: float) -> float:
	var takeoff := duty + transition
	var landing := 0.5 - transition
	if height <= 0.0 or takeoff >= landing:
		return 0.0
	var t := clampf((fposmod(phase, 0.5) - takeoff) / (landing - takeoff), 0.0, 1.0)
	var arch := sin(PI * t)
	return height * arch * arch

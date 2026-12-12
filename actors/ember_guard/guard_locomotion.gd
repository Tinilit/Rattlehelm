extends RefCounted
## Authored right-facing gait poses in actor space. Phase follows distance traveled.

const WALK_SPEED := 70.0
const RUN_SPEED := 180.0
const WALK_DURATION := 0.82
const RUN_DURATION := 0.52
const WALK_STANCE := 0.59
const RUN_STANCE := 0.38
const GRIP_ANGLE := 81.8

# Swing keys are time, stride fraction, sole lift and pitch. Contact uses a separate linear rail.
const WALK_SWING := [
	Vector4(0.00, 0.00, 0.0, 0.0),
	Vector4(0.10, -0.05, 3.0, 15.0),
	Vector4(0.29, 0.08, 8.2, 18.0),
	Vector4(0.52, 0.48, 10.0, 4.0),
	Vector4(0.74, 0.84, 7.4, -8.0),
	Vector4(0.88, 1.05, 3.3, -9.0),
	Vector4(1.00, 1.00, 0.0, 0.0),
]
const RUN_SWING := [
	Vector4(0.00, 0.00, 0.0, 0.0),
	Vector4(0.085, -0.090, 7.2, 14.0),
	Vector4(0.19, -0.069, 17.4, 27.0),
	Vector4(0.31, 0.105, 16.6, 24.0),
	Vector4(0.47, 0.44, 17.3, 16.0),
	Vector4(0.66, 0.81, 12.9, 0.0),
	Vector4(0.872, 1.079, 8.3, -11.0),
	Vector4(1.00, 1.00, 0.0, 0.0),
]

# Each body key contains frame time, pelvis position and angle, torso angle,
# and a separately staged neck, head and scarf tail.
const WALK_BODY := [
	[0.00, Vector4(-0.7, -57.0, -4.3, 6.7), Vector3(0.4, -0.7, -1.0)],
	[0.095, Vector4(0.0, -55.5, -5.4, 8.2), Vector3(1.0, 0.4, 3.0)],
	[0.26, Vector4(0.6, -59.0, -6.0, 7.4), Vector3(0.0, -1.8, -3.5)],
	[0.43, Vector4(0.4, -57.9, -4.8, 6.5), Vector3(0.6, -0.6, -1.4)],
	[0.50, Vector4(-0.3, -56.9, -4.9, 6.8), Vector3(1.3, 0.3, -0.7)],
	[0.595, Vector4(0.3, -55.4, -4.0, 7.9), Vector3(0.3, 1.1, 3.9)],
	[0.76, Vector4(0.8, -59.1, -3.8, 7.0), Vector3(-0.6, -1.4, -2.7)],
	[0.92, Vector4(-0.1, -57.9, -4.4, 6.3), Vector3(0.5, -0.9, -2.2)],
	[1.00, Vector4(-0.7, -57.0, -4.3, 6.7), Vector3(0.4, -0.7, -1.0)],
]
const RUN_BODY := [
	[0.00, Vector4(-0.5, -54.9, -3.3, 13.0), Vector3(2.7, -2.6, 7.0)],
	[0.068, Vector4(0.4, -53.3, -5.7, 11.0), Vector3(1.3, -0.8, 10.3)],
	[0.167, Vector4(1.2, -55.1, -6.2, 13.5), Vector3(2.9, 0.1, -4.4)],
	[0.269, Vector4(0.8, -56.1, -4.5, 15.0), Vector3(2.6, -2.0, -7.0)],
	[0.339, Vector4(-0.5, -55.75, -3.0, 14.4), Vector3(1.3, -2.8, 3.0)],
	[0.380, Vector4(-1.75, -56.10, -2.2, 13.2), Vector3(0.6, -1.8, 8.5)],
	[0.435, Vector4(-0.75, -58.55, 0.8, 11.6), Vector3(-0.5, -0.4, 11.8)],
	[0.50, Vector4(0.3, -55.3, -4.8, 12.7), Vector3(3.0, -2.8, 7.6)],
	[0.568, Vector4(0.9, -53.55, -6.3, 11.0), Vector3(1.8, -0.6, 10.9)],
	[0.669, Vector4(1.4, -55.75, -5.9, 13.6), Vector3(2.8, 0.4, -3.8)],
	[0.768, Vector4(0.65, -56.55, -4.0, 14.8), Vector3(2.1, -1.9, -7.8)],
	[0.843, Vector4(-1.45, -54.95, -2.8, 13.8), Vector3(1.5, -2.6, 3.9)],
	[0.880, Vector4(-3.0, -54.55, -2.1, 12.9), Vector3(0.7, -2.0, 8.5)],
	[0.936, Vector4(-1.7, -57.8, 1.0, 11.5), Vector3(-0.4, -0.2, 11.8)],
	[1.00, Vector4(-0.5, -54.9, -3.3, 13.0), Vector3(2.7, -2.6, 7.0)],
]

# Arm keys contain frame time, palm position relative to pelvis, and wrist or blade angle.
const WALK_NEAR_ARMED := [
	Vector4(0.00, 27.3, -17.0, -60.0), Vector4(0.23, 25.0, -17.3, -63.0),
	Vector4(0.52, 28.8, -18.1, -58.5), Vector4(0.77, 29.0, -17.5, -57.0),
	Vector4(1.00, 27.3, -17.0, -60.0),
]
const WALK_FAR_ARMED := [
	Vector4(0.00, 51.0, -18.0, -75.0), Vector4(0.26, 48.3, -17.2, -78.0),
	Vector4(0.51, 47.2, -18.8, -77.0), Vector4(0.75, 49.8, -20.2, -74.0),
	Vector4(1.00, 51.0, -18.0, -75.0),
]
const WALK_NEAR_FREE := [
	Vector4(0.00, 16.3, -22.8, -24.0), Vector4(0.24, 10.0, -18.0, -13.0),
	Vector4(0.52, 20.9, -22.7, -21.0), Vector4(0.76, 24.0, -24.0, -29.5),
	Vector4(1.00, 16.3, -22.8, -24.0),
]
const WALK_FAR_FREE := [
	Vector4(0.00, 56.5, -42.2, -44.0), Vector4(0.26, 50.0, -36.9, -40.0),
	Vector4(0.51, 49.0, -24.0, -26.0), Vector4(0.75, 53.5, -31.5, -31.0),
	Vector4(1.00, 56.5, -42.2, -44.0),
]
const RUN_NEAR_ARMED := [
	Vector4(0.00, 24.5, -17.5, -58.0), Vector4(0.16, 24.0, -19.9, -60.5),
	Vector4(0.31, 26.3, -19.9, -61.0), Vector4(0.49, 30.0, -19.0, -57.0),
	Vector4(0.62, 29.5, -18.1, -54.0), Vector4(0.78, 25.5, -17.4, -58.0),
	Vector4(0.88, 23.9, -16.5, -60.0), Vector4(1.00, 24.5, -17.5, -58.0),
]
const RUN_FAR_ARMED := [
	Vector4(0.00, 51.2, -19.7, -76.0), Vector4(0.17, 50.7, -19.0, -77.0),
	Vector4(0.32, 46.8, -19.3, -78.0), Vector4(0.51, 44.7, -20.0, -79.5),
	Vector4(0.66, 45.2, -18.8, -81.5), Vector4(0.84, 48.7, -19.3, -79.5),
	Vector4(1.00, 51.2, -19.7, -76.0),
]
const RUN_NEAR_FREE := [
	Vector4(0.00, 7.2, -17.8, -12.0), Vector4(0.15, 5.0, -13.3, 2.0),
	Vector4(0.32, 15.4, -19.1, -12.0), Vector4(0.50, 30.5, -28.5, -23.0),
	Vector4(0.64, 31.0, -27.0, -16.0), Vector4(0.79, 20.4, -21.8, -13.0),
	Vector4(0.90, 9.9, -19.4, -14.0), Vector4(1.00, 7.2, -17.8, -12.0),
]
const RUN_FAR_FREE := [
	Vector4(0.00, 55.4, -43.4, -45.0), Vector4(0.13, 53.6, -40.1, -44.0),
	Vector4(0.30, 47.5, -30.7, -34.0), Vector4(0.49, 49.7, -22.0, -24.0),
	Vector4(0.62, 49.3, -22.8, -28.0), Vector4(0.77, 50.5, -34.0, -38.0),
	Vector4(0.88, 52.1, -42.0, -48.0), Vector4(1.00, 55.4, -43.4, -45.0),
]


static func speed(running: bool) -> float:
	return RUN_SPEED if running else WALK_SPEED


static func duration(running: bool) -> float:
	return RUN_DURATION if running else WALK_DURATION


static func foot_center(side: StringName, running: bool) -> float:
	if side == &"near":
		return -4.0 if running else -7.0
	return 9.5 if running else 13.5


static func sample(phase: float, running: bool, near_armed: bool, far_armed: bool,
		near_profile: StringName = &"", far_profile: StringName = &"") -> Dictionary:
	var cycle := fposmod(phase, 1.0)
	var stance := RUN_STANCE if running else WALK_STANCE
	var distance := speed(running) * duration(running)
	var swing := RUN_SWING if running else WALK_SWING
	var near_step := _foot(cycle, foot_center(&"near", running), 0.0, stance, distance, swing, running)
	var opposite := fposmod(cycle - 0.5, 1.0)
	var far_step := _foot(opposite, foot_center(&"far", running), -2.2, stance, distance, swing, running)
	var body := _running_body(cycle) if running else _body(cycle, WALK_BODY)
	var pelvis: Vector2 = body.pelvis
	var near_track := RUN_NEAR_ARMED if near_armed else RUN_NEAR_FREE
	var far_track := RUN_FAR_ARMED if far_armed else RUN_FAR_FREE
	if not running:
		near_track = WALK_NEAR_ARMED if near_armed else WALK_NEAR_FREE
		far_track = WALK_FAR_ARMED if far_armed else WALK_FAR_FREE
	var near := _run_track(near_track, cycle) if running else _track(near_track, cycle)
	var far := _run_track(far_track, cycle) if running else _track(far_track, cycle)
	if near_armed and far_armed:
		near.x -= 0.8
		near.z -= 4.0
		far.x += 6.6
		far.y += 1.8
		far.z += 6.0
	# Carry a broad axe head away from the opposite hand's counter-swing.
	if near_armed and near_profile == &"heavy":
		near.y += 2.75
		near.z -= 5.0
		if far_armed:
			near.x += 1.2
		else:
			far.x += 3.3
			far.y += 2.2
			far.z += 1.5
	if far_armed and far_profile == &"heavy":
		far.x += 1.0
		far.z += 3.0
	var support := "near" if cycle < 0.5 else "far"
	if not near_step.planted and not far_step.planted:
		support = "air"
	return body.merged({
		"support": support,
		"fit_standing_knees": false,
		"near_sole": near_step.sole,
		"far_sole": far_step.sole,
		"near_foot_deg": near_step.pitch,
		"far_foot_deg": far_step.pitch,
		"near_planted": near_step.planted,
		"far_planted": far_step.planted,
		"near_floor_y": 0.0,
		"far_floor_y": -2.2,
		"near_grip": pelvis + Vector2(near.x, near.y),
		"far_grip": pelvis + Vector2(far.x, far.y),
		"near_hand_deg": near.z + GRIP_ANGLE if near_armed else near.z,
		"far_hand_deg": far.z + GRIP_ANGLE if far_armed else far.z,
		"near_weapon_deg": near.z if near_armed else -60.0,
		"far_weapon_deg": far.z if far_armed else -75.0,
		"weapon_deg": near.z if near_armed else -60.0,
	})


static func _foot(phase: float, center: float, floor_y: float, stance: float, distance: float, swing: Array, running: bool) -> Dictionary:
	var sweep := distance * stance
	var front := center + sweep * 0.5
	if phase < stance:
		return {"sole": Vector2(front - distance * phase, floor_y), "pitch": 0.0, "planted": true}
	var progress := (phase - stance) / (1.0 - stance)
	# Match the swing curve to the linear support speed at both contacts. Lift
	# and boot pitch likewise join the flat contact with zero edge velocity.
	var pose := _run_track(swing, progress, -(1.0 - stance) / stance) if running else _track(swing, progress)
	return {"sole": Vector2(front - sweep + pose.x * sweep, floor_y - pose.y), "pitch": pose.z, "planted": false}


static func _body(phase: float, track: Array) -> Dictionary:
	for index: int in range(1, track.size()):
		var end: Array = track[index]
		if phase > float(end[0]):
			continue
		var start: Array = track[index - 1]
		var weight := _weight(phase, start[0], end[0])
		var body := (start[1] as Vector4).lerp(end[1], weight)
		var secondary := (start[2] as Vector3).lerp(end[2], weight)
		return {
			"pelvis": Vector2(body.x, body.y), "pelvis_deg": body.z, "torso_deg": body.w,
			"neck_deg": secondary.x, "head_deg": secondary.y, "scarf_tail_deg": secondary.z,
		}
	return {}


static func _running_body(phase: float) -> Dictionary:
	var key := 1
	while phase > float(RUN_BODY[key][0]):
		key += 1
	var start: Array = RUN_BODY[key - 1]
	var end: Array = RUN_BODY[key]
	var before: Array = RUN_BODY[key - 2] if key > 1 else RUN_BODY[-2]
	var after: Array = RUN_BODY[key + 1] if key < RUN_BODY.size() - 1 else RUN_BODY[1]
	var time := Vector4(float(before[0]) - (1.0 if key == 1 else 0.0), start[0], end[0],
		float(after[0]) + (1.0 if key == RUN_BODY.size() - 1 else 0.0))
	var body := _curve(before[1], start[1], end[1], after[1], time, phase)
	var secondary := _curve(_pad(before[2]), _pad(start[2]), _pad(end[2]), _pad(after[2]), time, phase)
	return {
		"pelvis": Vector2(body.x, body.y), "pelvis_deg": body.z, "torso_deg": body.w,
		"neck_deg": secondary.x, "head_deg": secondary.y, "scarf_tail_deg": secondary.z,
	}


static func _run_track(track: Array, phase: float, contact_tangent: float = INF) -> Vector3:
	var key := 1
	while phase > (track[key] as Vector4).x and key < track.size() - 1:
		key += 1
	var start: Vector4 = track[key - 1]
	var end: Vector4 = track[key]
	var first := key == 1
	var last := key == track.size() - 1
	var before: Vector4 = track[-2] if first else track[key - 2]
	var after: Vector4 = track[1] if last else track[key + 1]
	var time := Vector4(before.x - (1.0 if first else 0.0), start.x, end.x, after.x + (1.0 if last else 0.0))
	var edge := Vector4(contact_tangent, 0.0, 0.0, 0.0)
	var into := edge if first else Vector4(INF, 0.0, 0.0, 0.0)
	var out := edge if last else Vector4(INF, 0.0, 0.0, 0.0)
	var curve := _curve(_without_time(before), _without_time(start), _without_time(end), _without_time(after), time, phase, into, out)
	return Vector3(curve.x, curve.y, curve.z)


static func _curve(before: Vector4, start: Vector4, end: Vector4, after: Vector4, time: Vector4, at: float,
		entry: Vector4 = Vector4(INF, 0.0, 0.0, 0.0), exit: Vector4 = Vector4(INF, 0.0, 0.0, 0.0)) -> Vector4:
	var span := time.z - time.y
	var slope := (end - start) / span
	var into := _curve_tangent((start - before) / (time.y - time.x), slope, time.y - time.x, span) if is_inf(entry.x) else entry
	var out := _curve_tangent(slope, (after - end) / (time.w - time.z), span, time.w - time.z) if is_inf(exit.x) else exit
	var t := clampf((at - time.y) / span, 0.0, 1.0)
	var t2 := t * t
	var t3 := t2 * t
	return start * (2.0 * t3 - 3.0 * t2 + 1.0) + end * (3.0 * t2 - 2.0 * t3) \
		+ span * (into * (t3 - 2.0 * t2 + t) + out * (t3 - t2))


static func _curve_tangent(left: Vector4, right: Vector4, previous: float, next: float) -> Vector4:
	# Shape-preserving tangents avoid overshoot at authored knee and pelvis extrema.
	var first := 2.0 * next + previous
	var second := next + 2.0 * previous
	var tangent := Vector4.ZERO
	for index: int in 4:
		if left[index] * right[index] > 0.0:
			tangent[index] = (first + second) / (first / left[index] + second / right[index])
	return tangent


static func _pad(value: Vector3) -> Vector4:
	return Vector4(value.x, value.y, value.z, 0.0)


static func _without_time(value: Vector4) -> Vector4:
	return Vector4(value.y, value.z, value.w, 0.0)


static func _track(track: Array, phase: float) -> Vector3:
	for index: int in range(1, track.size()):
		var end: Vector4 = track[index]
		if phase > end.x:
			continue
		var start: Vector4 = track[index - 1]
		var sample_key := start.lerp(end, _weight(phase, start.x, end.x))
		return Vector3(sample_key.y, sample_key.z, sample_key.w)
	var last: Vector4 = track.back()
	return Vector3(last.y, last.z, last.w)


static func _weight(phase: float, begin: float, end: float) -> float:
	var progress := clampf(inverse_lerp(begin, end, phase), 0.0, 1.0)
	return lerpf(progress, smoothstep(0.0, 1.0, progress), 0.64)

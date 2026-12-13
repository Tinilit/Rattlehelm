extends RefCounted
## All item coordinates use the same horizontal atlas axis. One sprite carries both sockets.

# The near elbow folds beside the ribs and the far elbow folds below the grip.
const ELBOW_BENDS := {&"near": -1.0, &"far": 1.0}
const SCALE := 0.09
const ITEMS := {
	&"greatsword": {
		"label": "Greatsword", "profile": &"heavy", "units_per_px": SCALE,
		"texture": preload("res://actors/ember_guard/art/props/two-handed/greatsword.png"),
		"pivot_px": Vector2(370, 150), "grip_px": {&"near": Vector2(179, 150), &"far": Vector2(370, 150)}, "end_px": Vector2(1257, 150),
		"hit_from_px": Vector2(496, 150), "hit_to_px": Vector2(1253, 150),
		"impact_scale": 1.28, "strike_pause": 0.056,
	},
}
const SWORD_COMBO := [&"horizontal", &"reverse", &"overhead"]
# Duration, followed by the start and end of contact as fractions of the action.
const TIMING := {
	&"horizontal": [0.64, .37, .51], &"reverse": [0.56, .32, .48],
	&"overhead": [0.76, .43, .55], &"heavy": [1.08, .50, .64],
	&"thrust": [0.58, .37, .50], &"air_cut": [0.55, .36, .52],
}
const GUARD := {
	&"name": "Greatsword guard",
	&"reason": "A staggered stance carries the blade above both lowered elbows.",
	&"pelvis": Vector2(-4, -57.6), &"pelvis_deg": -5.6,
	&"torso_deg": 6.0, &"neck_deg": -2.0, &"head_deg": -2.1,
	&"near_sole": Vector2(-18, 0), &"far_sole": Vector2(21, -2.2),
	&"near_foot_deg": -1.5, &"far_foot_deg": 1.0,
	&"fit_standing_knees": false, &"support": &"both",
	&"two_hand_hilt": Vector2(31, -8), &"two_hand_deg": -42.0,
	&"two_hand_wrist_roll": Vector2(32, -29),
	&"near_weapon_deg": -42.0, &"far_weapon_deg": -42.0,
	&"near_item": &"greatsword", &"far_item": &"",
}
# Shared hilt, unwrapped blade angle, hips, chest and near/far cuff roll.
const HEAVY_CLOCK := [0.0, .142, .191, .244, .315, .376, .470, .505, .540, .566, .619, .714, .802, 1.08]
const HEAVY := [
	[Vector2(30.5, -20.5), -77., Vector2(-6, 4), -6., Vector2(32, -35)],
	[Vector2(29, -37), -105., Vector2(-9, 5), -10., Vector2(32, -45)],
	[Vector2(15.5, -52), -140., Vector2(-10, 6), -19., Vector2(35, -45)],
	[Vector2(-18.5, -70), -183., Vector2(-13, 7), -20., Vector2(35, -45)],
	[Vector2(-23, -71), -187., Vector2(-11, 7), -20., Vector2(35, -44)],
	[Vector2(17.5, -58), -145., Vector2(-1, 5), -9., Vector2(35, -45)],
	[Vector2(33, -42), -112., Vector2(3, 5), -1., Vector2(35, -45)],
	[Vector2(41, -26), -78., Vector2(8, 5), 7., Vector2(26, -45)],
	[Vector2(42, -17), -55., Vector2(11, 5.5), 10., Vector2(13, -44)],
	[Vector2(34, -2.5), -10., Vector2(15, 6), 15., Vector2(12, -40)],
	[Vector2(19, 0), 29., Vector2(17, 7), 19., Vector2(8, -44)],
	[Vector2(20, -1), 24., Vector2(13, 5), 13., Vector2(7, -43)],
]
const SWORD := {
	&"horizontal": [[Vector2(31, -33), -96., Vector2(-6, 2), -10., Vector2(26, -44)],
		[Vector2(36, -5), -20., Vector2(7, 2), 11., Vector2(19, -44)],
		[Vector2(22, -1), 19., Vector2(8, 3), 13., Vector2(9, -44)]],
	&"reverse": [[Vector2(18, -3), 26., Vector2(2, 2), 8., Vector2(1, -44)],
		[Vector2(32, -4), -8., Vector2(7, 2), 8., Vector2(14, -44)],
		[Vector2(30, -21), -77., Vector2(0, 3), -8., Vector2(32, -36)]],
	&"overhead": [[Vector2(32, -35), -101., Vector2(-6, 3), -10., Vector2(27, -44)],
		[Vector2(38, -8), -29., Vector2(8, 3), 11., Vector2(20, -44)],
		[Vector2(22, 1), 24., Vector2(10, 4), 15., Vector2(8, -44)]],
	&"thrust": [[Vector2(24, -10), -11., Vector2(-5, 2), -7., Vector2(12, -44)],
		[Vector2(32, -3), -4., Vector2(11, 3), 10., Vector2(8, -44)],
		[Vector2(29, -4), -4., Vector2(10, 3), 8., Vector2(12, -44)]],
	&"air_cut": [[Vector2(30, -33), -96., Vector2.ZERO, -11., Vector2(27, -44)],
		[Vector2(37, -7), -26., Vector2.ZERO, 9., Vector2(22, -44)],
		[Vector2(21, 0), 22., Vector2.ZERO, 13., Vector2(8, -44)]],
}

static func guard_pose(fitting: Dictionary) -> Dictionary:
	return fitting.merged(GUARD, true)


static func relaxed(base: Dictionary, seconds: float) -> Dictionary:
	var breath := sin(TAU * fposmod(seconds, 2.4) / 2.4)
	return base.merged({
		&"name": "Greatsword relaxed",
		&"reason": "The torso unwinds while both hands lower the hilt to the belt.",
		&"pelvis": Vector2(-2 + breath * .45, -58.0 - breath * .58),
		&"pelvis_deg": -2.5 + breath * .45, &"torso_deg": 3.6 + breath * .9,
		&"neck_deg": -1.1 - breath * .6, &"head_deg": 0.0,
		&"near_sole": Vector2(-12, 0), &"far_sole": Vector2(16, -2.2),
		&"near_foot_deg": 0.0, &"far_foot_deg": 0.0,
		&"scarf_tail_deg": breath * 1.3,
		&"two_hand_hilt": Vector2(30 + breath * .65, -4 - breath * .7),
		&"two_hand_deg": -25.0 + breath * 1.4,
		&"two_hand_wrist_roll": Vector2(20, -41),
	}, true)


static func gait(pose: Dictionary, phase: float, running: bool, relaxed_stance: bool) -> Dictionary:
	var stride := TAU * phase
	var reach := sin(stride - .27)
	var rise := cos(stride * 2.0 - .31)
	var grip := Vector2(31, -6) if relaxed_stance else Vector2(32, -9)
	var angle := -34.0 if relaxed_stance else -47.0
	if running:
		grip += Vector2(1, -2)
		angle -= 7.0
	pose.two_hand_hilt = grip + Vector2(reach * (2.6 if running else 1.35), rise * (1.7 if running else .8))
	pose.two_hand_deg = angle + reach * (4.3 if running else 2.2)
	pose.two_hand_wrist_roll = Vector2(29, -36) if relaxed_stance else Vector2(32, -31)
	pose.torso_deg = lerpf(float(pose.torso_deg), 7.0 if relaxed_stance else 11.5, .40)
	pose.neck_deg = float(pose.neck_deg) - 1.4
	return pose


static func profile(attack: StringName) -> Dictionary:
	var keys: Array = TIMING.get(attack, [])
	if keys.is_empty():
		return {}
	var duration: float = keys[0]
	var active := Vector2(keys[1], keys[2]) * duration
	var chained := attack not in [&"heavy", &"air_cut"]
	return {"duration": duration, "startup": active.x, "active": active,
		"combo": Vector2(active.x, duration * .81) if chained else Vector2.ZERO,
		"chain_at": duration * .69, "release": duration * .91,
		"trail": active}


static func sample(attack: StringName, seconds: float, timing: Dictionary,
		base: Dictionary, airborne: bool) -> Dictionary:
	var pose := base.duplicate()
	var duration := float(timing.duration)
	var active: Vector2 = timing.active
	var rest := [base.two_hand_hilt, base.two_hand_deg, Vector2.ZERO, 0.0, base.two_hand_wrist_roll]
	var clock := [0.0, active.x - .065 * duration, lerpf(active.x, active.y, .46),
		active.y + .11 * duration, duration]
	var rows: Array = [rest] + SWORD.get(attack, HEAVY) + [rest]
	if attack == &"heavy":
		clock = HEAVY_CLOCK
	var index := 0
	while index < clock.size() - 2 and seconds > clock[index + 1]:
		index += 1
	var progress := clampf(inverse_lerp(clock[index], clock[index + 1], seconds), 0.0, 1.0)
	var eased := smoothstep(0.0, 1.0, progress)
	var weight := eased if index in [0, clock.size() - 2] else lerpf(progress, eased, .35)
	var from: Array = rows[index]
	var to: Array = rows[index + 1]
	var torso := lerpf(from[3], to[3], weight)
	var hip_shift := (from[2] as Vector2).lerp(to[2], weight)
	pose.two_hand_hilt = (from[0] as Vector2).lerp(to[0], weight)
	# These keys retain their signed arc even when they pass -180 degrees.
	pose.two_hand_deg = lerpf(from[1], to[1], weight)
	pose.two_hand_wrist_roll = (from[4] as Vector2).lerp(to[4], weight)
	pose.torso_deg = float(base.torso_deg) + torso
	pose.head_deg = float(base.head_deg) + torso * .18
	pose.neck_deg = float(base.neck_deg) - torso * .32
	pose.scarf_tail_deg = float(base.get(&"scarf_tail_deg", 0.0)) - torso * .63
	if not airborne:
		pose.pelvis = (base.pelvis as Vector2) + hip_shift
		pose.pelvis_deg = float(base.pelvis_deg) + torso * .38
		pose.fit_standing_knees = false
		pose.support = &"far" if hip_shift.x > 0.0 else &"near"
	if seconds >= active.x - .07 * duration and seconds <= active.y + .06 * duration:
		pose.expression = &"effort"
	return pose

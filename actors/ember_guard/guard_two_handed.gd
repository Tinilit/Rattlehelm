extends RefCounted
## All item coordinates use the same horizontal atlas axis. One sprite carries both sockets.

const SCALE := 0.09
const ITEMS := {
	&"greatsword": {
		"label": "Greatsword", "profile": &"heavy", "units_per_px": SCALE,
		"texture": preload("res://actors/ember_guard/art/props/two-handed/greatsword.png"),
		"pivot_px": Vector2(370, 150), "support_px": Vector2(179, 150), "end_px": Vector2(1257, 150),
		"hit_from_px": Vector2(496, 150), "hit_to_px": Vector2(1253, 150),
		"impact_scale": 1.28, "strike_pause": 0.056,
	},
}
const SWORD_COMBO := [&"horizontal", &"reverse", &"overhead"]
# Duration, followed by the start and end of contact as fractions of the action.
const TIMING := {
	&"horizontal": [0.64, .37, .51], &"reverse": [0.56, .32, .48],
	&"overhead": [0.76, .43, .55], &"heavy": [0.91, .49, .61],
	&"thrust": [0.58, .37, .50], &"air_cut": [0.55, .36, .52],
}
const GUARD := {
	&"name": "Greatsword guard",
	&"reason": "A staggered stance carries the blade above both lowered elbows.",
	&"pelvis": Vector2(-4, -57.6), &"pelvis_deg": -5.6,
	&"torso_deg": 10.8, &"neck_deg": -4.3, &"head_deg": -2.1,
	&"near_sole": Vector2(-18, 0), &"far_sole": Vector2(21, -2.2),
	&"near_foot_deg": -1.5, &"far_foot_deg": 1.0,
	&"fit_standing_knees": false, &"support": &"both",
	&"two_hand_grip": Vector2(25, -18), &"two_hand_deg": -43.0,
	&"near_weapon_deg": -43.0, &"far_weapon_deg": -43.0,
	&"near_item": &"greatsword", &"far_item": &"",
}
# Main hand in waist-local units, shaft angle, pelvis shift and chest counter-rotation.
# Each row describes windup, contact and follow-through. The support hand rides the shaft.
const SWORD := {
	&"horizontal": [[Vector2(5,-45), -117., -6., -12.], [Vector2(34,-35), -21., 7., 14.], [Vector2(28,-28), 21., 8., 17.]],
	&"reverse": [[Vector2(17,-25), 29., 3., 12.], [Vector2(36,-34), -5., 8., 10.], [Vector2(23,-43), -79., -3., -11.]],
	&"overhead": [[Vector2(10,-57), -104., -5., -11.], [Vector2(32,-38), -29., 9., 15.], [Vector2(31,-23), 27., 11., 18.]],
	&"heavy": [[Vector2(-1,-52), -141., -8., -18.], [Vector2(39,-33), -16., 12., 18.], [Vector2(34,-25), 24., 13., 20.]],
	&"thrust": [[Vector2(7,-26), -5., -6., -9.], [Vector2(42,-31), -4., 12., 14.], [Vector2(38,-30), -4., 11., 12.]],
	&"air_cut": [[Vector2(12,-51), -105., 0., -10.], [Vector2(34,-43), -26., 0., 9.], [Vector2(31,-28), 24., 0., 13.]],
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
		&"two_hand_grip": Vector2(25 + breath * .65, -8 - breath * .7),
		&"two_hand_deg": -29.0 + breath * 1.4,
	}, true)


static func gait(pose: Dictionary, phase: float, running: bool, relaxed_stance: bool) -> Dictionary:
	var stride := TAU * phase
	var reach := sin(stride - .27)
	var rise := cos(stride * 2.0 - .31)
	var grip := Vector2(25, -16) if relaxed_stance else Vector2(25, -23)
	var angle := -34.0 if relaxed_stance else -47.0
	if running:
		grip += Vector2(2, -4)
		angle -= 7.0
	pose.two_hand_grip = grip + Vector2(reach * (2.6 if running else 1.35), rise * (1.7 if running else .8))
	pose.two_hand_deg = angle + reach * (4.3 if running else 2.2)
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
	var keys: Array = SWORD[attack]
	var phase := clampf(seconds / float(timing.duration), 0.0, 1.0)
	var active := (timing.active as Vector2) / float(timing.duration)
	var rest := [base.two_hand_grip, base.two_hand_deg, 0.0, 0.0]
	var clock := [0.0, active.x - .065, lerpf(active.x, active.y, .46), active.y + .11, 1.0]
	var rows := [rest, keys[0], keys[1], keys[2], rest]
	var index := 0
	while index < 3 and phase > clock[index + 1]:
		index += 1
	var progress := inverse_lerp(clock[index], clock[index + 1], phase)
	var weight := smoothstep(0.0, 1.0, progress) if index in [0, 3] else lerpf(progress, smoothstep(0.0, 1.0, progress), .40)
	var from: Array = rows[index]
	var to: Array = rows[index + 1]
	var torso := lerpf(from[3], to[3], weight)
	var shift := lerpf(from[2], to[2], weight)
	pose.two_hand_grip = (from[0] as Vector2).lerp(to[0], weight)
	pose.two_hand_deg = lerpf(from[1], to[1], weight)
	pose.torso_deg = float(base.torso_deg) + torso
	pose.head_deg = float(base.head_deg) + torso * .18
	pose.neck_deg = float(base.neck_deg) - torso * .32
	pose.scarf_tail_deg = float(base.get(&"scarf_tail_deg", 0.0)) - torso * .63
	if not airborne:
		pose.pelvis = (base.pelvis as Vector2) + Vector2(shift, absf(shift) * .29)
		pose.pelvis_deg = float(base.pelvis_deg) + torso * .38
		pose.fit_standing_knees = false
		pose.support = &"far" if shift > 0.0 else &"near"
	if phase >= active.x - .07 and phase <= active.y + .06:
		pose.expression = &"effort"
	return pose

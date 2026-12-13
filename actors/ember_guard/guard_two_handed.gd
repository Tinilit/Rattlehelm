extends RefCounted
## All item coordinates use the same horizontal atlas axis. One sprite carries both sockets.

const POLEARMS := preload("res://actors/ember_guard/guard_polearm_poses.gd")

const SCALE := 0.09
const ITEMS := {
	&"greatsword": {
		"label": "Greatsword", "profile": &"heavy", "units_per_px": SCALE,
		"texture": preload("res://actors/ember_guard/art/props/two-handed/greatsword.png"),
		"pivot_px": Vector2(370, 150), "grip_px": {&"near": Vector2(179, 150), &"far": Vector2(370, 150)}, "end_px": Vector2(1257, 150),
		"hit_from_px": Vector2(496, 150), "hit_to_px": Vector2(1253, 150),
		"impact_scale": 1.28, "strike_pause": 0.056,
	},
	&"battle_axe": {
		"label": "Battle Axe", "profile": &"heavy", "units_per_px": .088,
		"texture": preload("res://actors/ember_guard/art/props/two-handed/battle-axe.png"),
		"pivot_px": Vector2(595, 262), "grip_px": {&"near": Vector2(354, 262), &"far": Vector2(595, 262)},
		"end_px": Vector2(1330, 181), "hit_from_px": Vector2(1085, 429), "hit_to_px": Vector2(1318, 360),
		"reverse_from_px": Vector2(1085, 83), "reverse_to_px": Vector2(1324, 163),
		"impact_scale": 1.51, "strike_pause": .067,
	},
	&"halberd": {
		"label": "Halberd", "profile": &"heavy", "units_per_px": .088,
		"texture": preload("res://actors/ember_guard/art/props/two-handed/halberd.png"),
		"pivot_px": Vector2(1062, 215), "grip_px": {&"near": Vector2(786, 215), &"far": Vector2(1062, 215)},
		"end_px": Vector2(1936, 215), "hit_from_px": Vector2(1464, 364), "hit_to_px": Vector2(1686, 335),
		"thrust_from_px": Vector2(1666, 217), "thrust_to_px": Vector2(1936, 215),
		"impact_scale": 1.21, "strike_pause": .049,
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
	&"torso_deg": 8.0, &"neck_deg": -3.0, &"head_deg": -2.1,
	&"near_sole": Vector2(-18, 0), &"far_sole": Vector2(21, -2.2),
	&"near_foot_deg": -1.5, &"far_foot_deg": 1.0,
	&"fit_standing_knees": false, &"support": &"both",
	&"two_hand_hilt": Vector2(45, -17), &"two_hand_deg": -46.0,
	&"near_weapon_deg": -46.0, &"far_weapon_deg": -46.0,
	&"near_item": &"greatsword", &"far_item": &"",
}
# Blade origin relative to the waist, unwrapped blade angle, hips and chest.
const HEAVY_CLOCK := [0.0, .154, .315, .376, .470, .540, .619, .714, .802, 1.08]
const HEAVY := [
	[Vector2(28, -44), -96., Vector2(-7, 4), -13.],
	[Vector2(-22, -68), -183., Vector2(-13, 7), -22.],
	[Vector2(-22, -69), -187., Vector2(-11, 7), -20.],
	[Vector2(10, -64), -145., Vector2(-1, 5), -9.],
	[Vector2(39, -49), -78., Vector2(8, 5), 7.],
	[Vector2(49, -25), -10., Vector2(15, 6), 15.],
	[Vector2(40, -10), 29., Vector2(17, 7), 19.],
	[Vector2(37, -12), 24., Vector2(13, 5), 13.],
]
const SWORD := {
	&"horizontal": [[Vector2(23, -52), -110., Vector2(-6, 2), -10.],
		[Vector2(42, -30), -20., Vector2(7, 2), 11.], [Vector2(39, -17), 19., Vector2(8, 3), 13.]],
	&"reverse": [[Vector2(31, -12), 26., Vector2(2, 2), 8.],
		[Vector2(43, -27), -8., Vector2(7, 2), 8.], [Vector2(31, -44), -77., Vector2(0, 3), -8.]],
	&"overhead": [[Vector2(22, -60), -112., Vector2(-6, 3), -10.],
		[Vector2(42, -34), -29., Vector2(8, 3), 11.], [Vector2(38, -14), 24., Vector2(10, 4), 15.]],
	&"thrust": [[Vector2(28, -29), -11., Vector2(-5, 2), -7.],
		[Vector2(47, -25), -4., Vector2(11, 3), 10.], [Vector2(43, -25), -4., Vector2(10, 3), 8.]],
	&"air_cut": [[Vector2(24, -56), -105., Vector2.ZERO, -11.],
		[Vector2(42, -35), -26., Vector2.ZERO, 9.], [Vector2(39, -16), 22., Vector2.ZERO, 13.]],
}


static func guard_pose(fitting: Dictionary, weapon: StringName = &"greatsword") -> Dictionary:
	var pose := fitting.merged(GUARD, true)
	if POLEARMS.GUARDS.has(weapon):
		pose.merge(POLEARMS.GUARDS[weapon], true)
		pose.near_item = weapon
		pose.near_weapon_deg = pose.two_hand_deg
		pose.far_weapon_deg = pose.two_hand_deg
	return pose


static func combo(weapon: StringName) -> Array:
	return POLEARMS.COMBO if weapon == &"halberd" else SWORD_COMBO


static func relaxed(base: Dictionary, seconds: float) -> Dictionary:
	var breath := sin(TAU * fposmod(seconds, 2.4) / 2.4)
	if POLEARMS.RELAXED.has(base.near_item):
		return POLEARMS.relaxed(base, breath)
	return base.merged({
		&"name": "Greatsword relaxed",
		&"reason": "The torso unwinds while both hands lower the hilt to the belt.",
		&"pelvis": Vector2(-2 + breath * .45, -58.0 - breath * .58),
		&"pelvis_deg": -2.5 + breath * .45, &"torso_deg": 3.6 + breath * .9,
		&"neck_deg": -1.1 - breath * .6, &"head_deg": 0.0,
		&"near_sole": Vector2(-12, 0), &"far_sole": Vector2(16, -2.2),
		&"near_foot_deg": 0.0, &"far_foot_deg": 0.0,
		&"scarf_tail_deg": breath * 1.3,
		&"two_hand_hilt": Vector2(41 + breath * .65, -11 - breath * .7),
		&"two_hand_deg": -25.0 + breath * 1.4,
	}, true)


static func gait(pose: Dictionary, phase: float, running: bool, relaxed_stance: bool) -> Dictionary:
	if POLEARMS.CARRY.has(pose.near_item):
		return POLEARMS.gait(pose, phase, running, relaxed_stance)
	var stride := TAU * phase
	var reach := sin(stride - .27)
	var rise := cos(stride * 2.0 - .31)
	var grip := Vector2(41, -16) if relaxed_stance else Vector2(43, -21)
	var angle := -34.0 if relaxed_stance else -47.0
	if running:
		grip += Vector2(2, -4)
		angle -= 7.0
	pose.two_hand_hilt = grip + Vector2(reach * (2.6 if running else 1.35), rise * (1.7 if running else .8))
	pose.two_hand_deg = angle + reach * (4.3 if running else 2.2)
	pose.torso_deg = lerpf(float(pose.torso_deg), 7.0 if relaxed_stance else 11.5, .40)
	pose.neck_deg = float(pose.neck_deg) - 1.4
	return pose


static func profile(attack: StringName, weapon: StringName = &"greatsword") -> Dictionary:
	var timings: Dictionary = POLEARMS.TIMINGS.get(weapon, TIMING)
	var keys: Array = timings.get(attack, [])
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
	var rest := [base.two_hand_hilt, base.two_hand_deg, Vector2.ZERO, 0.0]
	var clock := [0.0, active.x - .065 * duration, lerpf(active.x, active.y, .46),
		active.y + .11 * duration, duration]
	var weapon: StringName = base.near_item
	var tracks: Dictionary = POLEARMS.ATTACKS.get(weapon, SWORD)
	var rows: Array = [rest] + tracks.get(attack, HEAVY) + [rest]
	if weapon == &"greatsword" and attack == &"heavy":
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

extends RefCounted
## All item coordinates use the same horizontal atlas axis. One sprite carries both sockets.

const SCALE := 0.085
const ITEMS := {
	&"greatsword": {
		"label": "Greatsword", "profile": &"heavy", "units_per_px": SCALE,
		"texture": preload("res://actors/ember_guard/art/props/two-handed/greatsword.png"),
		"pivot_px": Vector2(298, 156), "support_px": Vector2(96, 156), "end_px": Vector2(1190, 156),
		"hit_from_px": Vector2(391, 156), "hit_to_px": Vector2(1188, 156),
		"impact_scale": 1.28, "strike_pause": 0.056,
	},
	&"battle_axe": {
		"label": "Two-handed Axe", "profile": &"heavy", "units_per_px": SCALE,
		"texture": preload("res://actors/ember_guard/art/props/two-handed/battle-axe.png"),
		"pivot_px": Vector2(375, 156), "support_px": Vector2(89, 156), "end_px": Vector2(1184, 156),
		"hit_from_px": Vector2(1155, 71), "hit_to_px": Vector2(1142, 247),
		"impact_scale": 1.62, "strike_pause": 0.073,
	},
	&"halberd": {
		"label": "Halberd", "profile": &"heavy", "units_per_px": SCALE,
		"texture": preload("res://actors/ember_guard/art/props/two-handed/halberd.png"),
		"pivot_px": Vector2(434, 156), "support_px": Vector2(91, 156), "end_px": Vector2(1530, 156),
		"hit_from_px": Vector2(1315, 53), "hit_to_px": Vector2(1381, 108),
		"impact_scale": 1.17, "strike_pause": 0.050,
	},
}
const SWORD_COMBO := [&"horizontal", &"reverse", &"overhead"]
const POLE_COMBO := [&"horizontal", &"reverse", &"thrust"]
# Duration and active fractions. The chain starts during follow-through.
const TIMING := {
	&"greatsword": {
		&"horizontal": [0.64, .37, .51], &"reverse": [0.56, .32, .48],
		&"overhead": [0.76, .43, .55], &"heavy": [0.91, .49, .61],
		&"thrust": [0.58, .37, .50], &"air_cut": [0.55, .36, .52],
	},
	&"battle_axe": {
		&"horizontal": [0.78, .44, .55], &"reverse": [0.73, .40, .52],
		&"overhead": [0.92, .48, .59], &"heavy": [1.11, .55, .66],
		&"air_cut": [0.68, .48, .61],
	},
	&"halberd": {
		&"horizontal": [0.72, .39, .53], &"reverse": [0.65, .35, .48],
		&"heavy": [0.87, .46, .58], &"thrust": [0.49, .33, .49],
		&"air_cut": [0.59, .34, .50],
	},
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
const AXE := {
	&"horizontal": [[Vector2(-2,-39), -144., -8., -17.], [Vector2(35,-39), -25., 10., 18.], [Vector2(27,-23), 31., 12., 21.]],
	&"reverse": [[Vector2(15,-24), 40., 3., 15.], [Vector2(34,-32), -7., 9., 13.], [Vector2(17,-45), -99., -4., -13.]],
	&"overhead": [[Vector2(4,-56), -124., -8., -17.], [Vector2(32,-39), -31., 9., 17.], [Vector2(32,-23), 28., 13., 22.]],
	&"heavy": [[Vector2(-6,-57), -137., -10., -21.], [Vector2(35,-42), -29., 11., 18.], [Vector2(34,-24), 32., 16., 23.]],
	&"air_cut": [[Vector2(5,-55), -129., 0., -17.], [Vector2(30,-43), -23., 0., 12.], [Vector2(32,-25), 39., 0., 17.]],
}
const POLE := {
	&"horizontal": [[Vector2(7,-35), -74., -6., -15.], [Vector2(37,-30), -10., 9., 13.], [Vector2(31,-24), 18., 10., 16.]],
	&"reverse": [[Vector2(20,-25), 20., 3., 12.], [Vector2(37,-38), -15., 7., 12.], [Vector2(21,-48), -73., -3., -13.]],
	&"heavy": [[Vector2(4,-50), -106., -8., -15.], [Vector2(37,-36), -23., 10., 17.], [Vector2(32,-26), 21., 12., 19.]],
	&"thrust": [[Vector2(6,-23), -4., -6., -8.], [Vector2(43,-30), -3., 12., 13.], [Vector2(39,-28), -3., 11., 10.]],
	&"air_cut": [[Vector2(8,-32), -11., 0., -6.], [Vector2(40,-39), -5., 0., 9.], [Vector2(39,-34), 8., 0., 10.]],
}


static func combo(item: StringName) -> Array:
	return POLE_COMBO if item == &"halberd" else SWORD_COMBO


static func profile(item: StringName, attack: StringName) -> Dictionary:
	var keys: Array = TIMING[item].get(attack, [])
	if keys.is_empty():
		return {}
	var duration: float = keys[0]
	var active := Vector2(keys[1], keys[2]) * duration
	var chained := attack not in [&"heavy", &"air_cut"]
	return {"duration": duration, "startup": active.x, "active": active,
		"combo": Vector2(active.x, duration * .81) if chained else Vector2.ZERO,
		"chain_at": duration * .69, "release": duration * .91,
		"trail": active}


static func carry(item: StringName, relaxed: bool, lean: float = 0.0) -> Vector3:
	match item:
		&"battle_axe": return Vector3(18, -20, -37) if relaxed else Vector3(20, -38, -57 - lean * .2)
		&"halberd": return Vector3(17, -24, -25) if relaxed else Vector3(26, -36, -47 - lean * .2)
	return Vector3(17, -22, -39) if relaxed else Vector3(20, -36, -62 - lean * .2)


static func sample(item: StringName, attack: StringName, seconds: float, timing: Dictionary,
		base: Dictionary, airborne: bool) -> Dictionary:
	var pose := base.duplicate()
	var table: Dictionary = AXE if item == &"battle_axe" else (POLE if item == &"halberd" else SWORD)
	var keys: Array = table[attack]
	var phase := clampf(seconds / float(timing.duration), 0.0, 1.0)
	var active := (timing.active as Vector2) / float(timing.duration)
	var ready := carry(item, false)
	var rest := [Vector2(ready.x, ready.y), ready.z, 0.0, 0.0]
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

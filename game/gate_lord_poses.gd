extends RefCounted
## Special attacks layer on the live gait. Each arm triplet is the angle
## of upper arm, forearm and palm in the right-facing rig, in degrees.
const Arms := preload("res://actors/ember_guard/guard_attack_poses.gd")
const GUARD := Vector3(78, -11, 7)
const CAST := Vector3(19, -7, -1)
const REACH := Vector3(35, 15, 21)
const RAISED := Vector3(-9, -43, -33)
const CHOP := Vector3(-80, -108, -71)
const RELEASE := Vector3(67, 32, 74)


static func pose(base: Dictionary, state: Dictionary) -> Dictionary:
	var t: float = clampf(state.t, 0.0, 1.0)
	var a: StringName = state.action
	if a == &"death":
		_death(base, state.skin, t)
	elif state.skin == &"kragmol":
		_kragmol(base, a, t)
	elif state.skin == &"velzar":
		_velzar(base, a, t)
	else:
		_gornox(base, a, t)
	return base


# Blend joint angles before solving the hands. A wide swing follows the arc
# of the elbow and shoulder, even when the arm passes behind the head.
static func _shape(p: Dictionary, w: float, hips: Vector2, chest: float, head: float,
		near: Vector3, far: Vector3) -> void:
	if w <= 0.0:
		return
	if w < 1.0:
		near = Arms._base_arm(p, &"near").lerp(near, w)
		far = Arms._base_arm(p, &"far").lerp(far, w)
	p.fit_standing_knees = false
	p.pelvis += hips * w
	p.pelvis_deg = lerpf(p.pelvis_deg, chest * 0.34, w)
	p.torso_deg = lerpf(p.torso_deg, chest, w)
	p.neck_deg = lerpf(p.neck_deg, (head + chest) * 0.35, w)
	p.head_deg = lerpf(p.head_deg, head, w)
	p.near_wrist_alignment = 0.0
	p.far_wrist_alignment = 0.0
	Arms._write_arm(p, &"near", near)
	Arms._write_arm(p, &"far", far)


static func _kragmol(p: Dictionary, action: StringName, t: float) -> void:
	match action:
		&"twirl":
			# Wind up behind the ear. Increasing angles keep the chain outside
			# the body on the way up and carry the fist forward at release.
			var circle := TAU * (t * 1.7 + t * t)
			var release := smoothstep(0.86, 1.0, t)
			var hand := Vector3(280 + cos(circle) * 14, 247 + sin(circle) * 15, 258)
			_shape(p, smoothstep(0, 0.26, t), Vector2(-4 + release * 8, 3),
				-6 + 3 * cos(circle) + 18 * release, -7 + 11 * release,
				hand.lerp(Vector3(345, 303, 320), release), Vector3(90, 1, 19))
		&"hook":
			var cast := smoothstep(0, 0.39, t)
			_shape(p, 1, Vector2(4 + 6 * cast, 3 + 4 * cast), 12 + 13 * cast, 4 + 7 * cast,
				Vector3(-15, -57, -40).lerp(CAST, cast), Vector3(90, 1, 19).lerp(GUARD, cast))
		&"pull":
			var haul := smoothstep(0.08, 0.86, t)
			_shape(p, 1, Vector2(10 - 17 * haul, 7 - 4 * haul), 25 - 37 * haul, 11 - 16 * haul,
				CAST.lerp(Vector3(128, 15, 0), haul), GUARD.lerp(Vector3(57, -56, -39), haul))
		&"cleave_windup":
			var wind := smoothstep(0, 0.8, t)
			_shape(p, 1, Vector2(-7, 3), -12 - 6 * wind, -5,
				Vector3(128, 15, 0).lerp(Vector3(108, -31, -27), wind),
				Vector3(57, -56, -39).lerp(CHOP, wind))
		&"cleave":
			var chop := smoothstep(0.02, 0.50, t)
			_shape(p, 1 - smoothstep(0.62, 1, t), Vector2(-7 + 19 * chop, 3 + 6 * chop),
				-18 + 47 * chop, -5 + 21 * chop,
				Vector3(108, -31, -27).lerp(Vector3(142, 42, 54), chop), CHOP.lerp(RELEASE, chop))
		&"rush":
			_shape(p, smoothstep(0.0, 0.15, t), Vector2.ZERO, 27, 9, REACH, GUARD)
		&"lift":
			var up := smoothstep(0.07, 0.62, t)
			var tuck := smoothstep(0.0, 0.11, t) * (1 - up)
			_shape(p, 1, Vector2(6 * up, 7 * tuck), 27 - 10 * up, 9 - 24 * up,
				REACH.lerp(RAISED, up), GUARD.lerp(Vector3(93, 2, 25), up))
		&"throw":
			var slam := smoothstep(0, 0.49, t)
			_shape(p, 1 - smoothstep(0.55, 1, t), Vector2(6 + 5 * slam, 11 * slam),
				17 + 18 * slam, -15 + 41 * slam, RAISED.lerp(Vector3(67, 31, 48), slam),
				Vector3(93, 2, 25).lerp(GUARD, slam))
		&"gaze", &"beam":
			var fire := action == &"beam"
			var charge := 1.0 if fire else smoothstep(0, 0.6, t)
			var recoil := sin(PI * smoothstep(0, 0.36, t)) if fire else 0.0
			_shape(p, charge * (1 - smoothstep(0.7, 1, t) if fire else 1.0),
				Vector2(4 - recoil * 7, 6), 19 - recoil * 8, 13 - recoil * 9,
				Vector3(145, 82, 90), Vector3(80, 24, 49))
		&"shackle":
			var hammer := smoothstep(0.39, 0.71, t)
			_shape(p, smoothstep(0, 0.37, t) * (1 - smoothstep(0.72, 1, t)),
				Vector2(-4 + 10 * hammer, 10 * hammer), -9 + 38 * hammer, -13 + 37 * hammer,
				Vector3(35, -93, -86).lerp(Vector3(65, 42, 55), hammer), GUARD)


static func _velzar(p: Dictionary, action: StringName, t: float) -> void:
	match action:
		&"drain":
			var pulse := sin(5 * TAU * t)
			_shape(p, smoothstep(0, 0.13, t) * (1 - smoothstep(0.93, 1, t)),
				Vector2(-3, 2), -5 + pulse, -7 + pulse * 2,
				Vector3(19 + 4 * pulse, -42 + pulse * 4, -52), Vector3(96, 22, 47))
		&"mirrors":
			var bloom := smoothstep(0.24, 0.64, t)
			_shape(p, smoothstep(0, 0.24, t) * (1 - smoothstep(0.7, 1, t)), Vector2(0, 6 - 6 * bloom),
				13 - 22 * bloom, 18 - 38 * bloom, Vector3(96, -45, -39).lerp(Vector3(222, 170, 180), bloom),
				Vector3(110, -30, 4).lerp(Vector3(38, -27, -7), bloom))
		&"dance":
			# One slice per teleport. Sweep through horizontal at the damage tick.
			var slash := smoothstep(0.2, 0.54, t)
			_shape(p, smoothstep(0, 0.2, t) * (1 - smoothstep(0.59, 1, t)),
				Vector2(-7 + 18 * slash, 4 + 3 * slash), -17 + 41 * slash, -7 + 15 * slash,
				Vector3(95, -45, -42).lerp(Vector3(146, 52, 64), slash),
				Vector3(104, -25, -30).lerp(Vector3(65, 52, 94), slash))
		&"statue":
			_shape(p, 1, Vector2.ZERO, 0, 21,
				Vector3(95, -43, -35), Vector3(112, -2, 3))


static func _gornox(p: Dictionary, action: StringName, t: float) -> void:
	match action:
		&"furnace_windup", &"furnace":
			var jet := action == &"furnace"
			var brace := 1 - smoothstep(0.91, 1, t) if jet else smoothstep(0, 0.87, t)
			# Set the shoulders first. Take the initial recoil in the torso,
			# then walk into the flame with the fist beside the hip.
			var kick := sin(PI * smoothstep(0.0, 0.115, t)) if jet else 0.0
			var drive := smoothstep(0.05, 0.23, t) if jet else 0.0
			var pulse := sin(6 * TAU * t) * drive
			var lean := -4.0 - 3.0 * kick + 4.0 * drive + 0.55 * pulse
			p.pauldron_brace = brace
			_shape(p, brace, Vector2(-1.5 * kick, 1.5 + kick), lean, 3 + 3 * drive - kick,
				Vector3(115 + 4 * kick + 2 * pulse, 69 - 5 * drive + 2 * pulse, 77 - 4 * drive),
				Vector3(31 - 3 * drive, -35 + 3 * pulse, 1 + 4 * pulse))
		&"heat":
			# Pass the edge through a short forge flame. The hilt stays
			# outside the belly on the sword side of the cuirass.
			var pull := smoothstep(0.28, 0.74, t)
			var brace := smoothstep(0, 0.28, t) * (1 - smoothstep(0.74, 1, t))
			p.pauldron_brace = brace
			_shape(p, brace, Vector2(-3, 4), 0, 20, Vector3(115, 64, 76),
				Vector3(62, 47, 21).lerp(Vector3(97, 57, 10), pull))
		&"magnet", &"blast":
			var blast := action == &"blast"
			var pull := 1.0 if blast else smoothstep(0.28, 0.94, t)
			var burst := smoothstep(0, 0.2, t) if blast else 0.0
			var weight := 1 - smoothstep(0.28, 1, t) if blast else smoothstep(0, 0.18, t)
			_shape(p, weight, Vector2(0, 9 * (pull - burst)), 7 + 11 * pull - 32 * burst,
				11 + 6 * pull - 40 * burst, Vector3(32, -12, -3).lerp(Vector3(124, -12, 2), pull)
				.lerp(Vector3(186, 142, 149), burst), Vector3(47, -6, -1).lerp(GUARD, pull - burst))
		&"overheat", &"eruption":
			var erupt := action == &"eruption"
			var shake := t * sin(TAU * t * (5 + 11 * t)) if not erupt else 0.0
			var burst := sin(PI * smoothstep(0, 0.86, t)) if erupt else 0.0
			var weight := 1 - smoothstep(0.55, 1, t) if erupt else smoothstep(0, 0.28, t)
			_shape(p, weight, Vector2(shake, 9 - 9 * burst), 19 + 2 * shake - 40 * burst,
				19 + 4 * shake - 54 * burst, Vector3(132, 24, 24).lerp(Vector3(205, 152, 180), burst),
				Vector3(79, 8, 30).lerp(Vector3(-6, -50, -31), burst))
		&"kneel":
			var w := smoothstep(0, 0.09, t) * (1 - smoothstep(0.89, 1, t))
			_knee(p, w)
			_shape(p, w, Vector2.ZERO, 11 + sin(4 * TAU * t), 27,
				Vector3(122, 65, 72), Vector3(74, 24, 32))


# Lead foot lands before the rear knee. Pivot the trailing boot on its toe.
static func _knee(p: Dictionary, w: float) -> void:
	var step := smoothstep(0.0, 0.55, w)
	var bend := smoothstep(0.23, 1.0, w)
	p.near_sole = p.near_sole.lerp(Vector2(-41, 0), bend)
	p.far_sole = p.far_sole.lerp(Vector2(40, -2.2), step) - Vector2(0, 5 * sin(PI * step))
	p.far_planted = step == 0.0 or step == 1.0
	p.near_planted = bend == 0.0
	p.near_foot_deg = 100 * bend
	p.pelvis = p.pelvis.lerp(Vector2(0, -33.4), w)


static func _death(p: Dictionary, skin: StringName, t: float) -> void:
	var weight := smoothstep(0, 0.2, t)
	if skin == &"velzar":
		var rise := smoothstep(0.08, 0.52, t)
		var fold := smoothstep(0.55, 0.93, t)
		p.visual_lift = 40 * rise * (1 - fold) + 6 * fold
		p.near_foot_deg = 41 * rise
		p.far_foot_deg = 21 * rise
		p.near_planted = false
		p.far_planted = false
		_shape(p, weight, Vector2(0, 22 * fold), -15 + 57 * fold, -26 + 69 * fold,
			Vector3(219, 177, 183).lerp(Vector3(254, 218, 239), rise)
			.lerp(Vector3(138, 7, -1), fold),
			Vector3(29, -15, -17).lerp(Vector3(-29, -71, -36), rise).lerp(GUARD, fold))
		return
	var forward := skin == &"kragmol"
	var buckle := smoothstep(0.25, 0.46, t) if forward else smoothstep(0.14, 0.36, t)
	var fall := smoothstep(0.44, 0.72, t) if forward else smoothstep(0.48, 0.79, t)
	var impact := 0.72 if forward else 0.79
	var bounce := sin(PI * smoothstep(impact, impact + 0.1, t))
	_knee(p, buckle * (1 - fall))
	p.ground_fit = fall
	p.ground_on_art = fall > 0
	p.visual_lift = 4.5 * bounce
	p.body_roll_deg = (96 if forward else -85) * fall
	var stagger := sin(TAU * t * 2.7) * (1 - fall)
	if forward:
		_shape(p, weight, Vector2(5 * stagger + 22 * fall, 0), 12 + 5 * stagger - 8 * fall, 18 - 11 * fall,
			Vector3(14, -73, -52).lerp(Vector3(99, 16, 19), fall),
			Vector3(84, 22, 46).lerp(Vector3(174, 27, -14), fall))
	else:
		_shape(p, weight, Vector2(4 * stagger - 24 * fall, 0), 14 - 19 * fall, 20 - 44 * fall,
			Vector3(108, 29, 34).lerp(Vector3(104, 85, 101), fall),
			Vector3(75, 29, 55).lerp(Vector3(150, 124, 166), fall))
	# The feet trail the falling hips, then turn as the heels touch down.
	p.near_sole.x = lerpf(p.near_sole.x, p.pelvis.x + (10 if forward else -9), fall)
	p.far_sole.x = lerpf(p.far_sole.x, p.pelvis.x + (15 if forward else 2), fall)
	p.near_foot_deg += 12 * fall
	p.far_foot_deg = 4 * fall

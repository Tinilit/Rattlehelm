extends RefCounted
## Waist-local hilt positions and signed angles for the axe and halberd.

const AXE := &"battle_axe"
const HALBERD := &"halberd"
const COMBO := [&"horizontal", &"reverse", &"thrust"]

const GUARDS := {
	AXE: {
		&"name": "Battle axe guard",
		&"pelvis": Vector2(-6, -55.8), &"pelvis_deg": -4.0,
		&"torso_deg": 5.5, &"neck_deg": -2.2, &"head_deg": -1.8,
		&"near_sole": Vector2(-21, 0), &"far_sole": Vector2(24, -2.2),
		&"near_foot_deg": -1.6, &"far_foot_deg": 1.0,
		&"two_hand_hilt": Vector2(37, -3), &"two_hand_deg": -33.0,
		&"two_hand_jump": Vector3(-.5, -6.0, -8.0),
		&"two_hand_kick": Vector3(34.0, -15.0, -39.0),
		&"two_hand_backstep": Vector3(-4.0, -3.0, -9.0),
		&"two_hand_recoil": Vector3(-4.0, 1.0, -13.0),
	},
	HALBERD: {
		&"name": "Halberd guard",
		&"pelvis": Vector2(-5, -56.8), &"pelvis_deg": -5.0,
		&"torso_deg": 9.0, &"neck_deg": -4.0, &"head_deg": -1.8,
		&"near_sole": Vector2(-19, 0), &"far_sole": Vector2(25, -2.2),
		&"near_foot_deg": -1.0, &"far_foot_deg": .5,
		&"two_hand_hilt": Vector2(39, 1), &"two_hand_deg": -14.0,
		&"two_hand_jump": Vector3(3.0, -4.0, -5.0),
		&"two_hand_kick": Vector3(39.0, -15.0, -13.0),
		&"two_hand_backstep": Vector3(-6.0, -2.0, -6.0),
		&"two_hand_recoil": Vector3(-6.0, -2.0, -7.0),
	},
}
const RELAXED := {
	AXE: {&"pelvis": Vector2(-3, -57.7), &"pelvis_deg": -2.2, &"torso_deg": 2.7,
		&"near_sole": Vector2(-14, 0), &"far_sole": Vector2(18, -2.2),
		&"two_hand_hilt": Vector2(35, 2), &"two_hand_deg": -17.0},
	HALBERD: {&"pelvis": Vector2(-3, -58.3), &"pelvis_deg": -2.8, &"torso_deg": 3.0,
		&"near_sole": Vector2(-14, 0), &"far_sole": Vector2(19, -2.2),
		&"two_hand_hilt": Vector2(34, 3), &"two_hand_deg": -9.0},
}
# Relaxed walk/run, then combat walk/run. Each vector holds the hilt x/y and blade angle.
const CARRY := {
	AXE: [Vector3(36, -1, -21), Vector3(37, -4, -33), Vector3(37, -5, -34), Vector3(39, -8, -40)],
	HALBERD: [Vector3(35, 1, -11), Vector3(38, -2, -16), Vector3(39, -2, -14), Vector3(41, -4, -20)],
}
const TIMINGS := {
	AXE: {
		&"horizontal": [.76, .42, .56], &"reverse": [.70, .39, .53],
		&"overhead": [.84, .44, .56], &"heavy": [1.18, .51, .66],
		&"air_cut": [.63, .41, .57],
	},
	HALBERD: {
		&"horizontal": [.68, .38, .54], &"reverse": [.61, .35, .51],
		&"heavy": [1.02, .45, .63], &"thrust": [.61, .37, .51], &"air_cut": [.60, .39, .55],
	},
}
# Each attack lists the hilt, its signed angle, shifts of hips and torso.
const ATTACKS := {
	AXE: {
		&"horizontal": [[Vector2(21, -52), -106., Vector2(-9, 3), -12.],
			[Vector2(43, -31), -18., Vector2(10, 4), 12.], [Vector2(34, -14), 35., Vector2(12, 5), 16.]],
		&"reverse": [[Vector2(26, -14), 42., Vector2(-4, 5), 7.],
			[Vector2(47, -29), -16., Vector2(8, 4), 11.], [Vector2(25, -46), -79., Vector2(3, 3), -6.]],
		&"overhead": [[Vector2(34, -58), -130., Vector2(-9, 5), -14.],
			[Vector2(43, -35), -23., Vector2(11, 5), 14.], [Vector2(35, -11), 41., Vector2(13, 5), 18.]],
		&"heavy": [[Vector2(34, -63), -147., Vector2(-14, 6), -20.],
			[Vector2(49, -32), -10., Vector2(16, 7), 17.], [Vector2(35, -8), 51., Vector2(17, 7), 22.]],
		&"air_cut": [[Vector2(21, -53), -111., Vector2.ZERO, -13.],
			[Vector2(44, -33), -21., Vector2.ZERO, 11.], [Vector2(30, -12), 47., Vector2.ZERO, 16.]],
	},
	HALBERD: {
		&"horizontal": [[Vector2(29, -42), -72., Vector2(-7, 2), -9.],
			[Vector2(43, -34), -12., Vector2(8, 3), 10.], [Vector2(39, -24), 22., Vector2(9, 3), 13.]],
		&"reverse": [[Vector2(33, -21), 28., Vector2(-4, 3), 7.],
			[Vector2(45, -30), -7., Vector2(7, 3), 10.], [Vector2(32, -41), -58., Vector2(3, 2), -7.]],
		&"heavy": [[Vector2(26, -56), -113., Vector2(-10, 4), -15.],
			[Vector2(48, -35), -9., Vector2(13, 5), 14.], [Vector2(38, -19), 33., Vector2(14, 5), 18.]],
		&"thrust": [[Vector2(19, -25), -9., Vector2(-6, 2), -7.],
			[Vector2(49, -31), -4., Vector2(12, 3), 13.], [Vector2(43, -29), -5., Vector2(9, 3), 8.]],
		&"air_cut": [[Vector2(27, -43), -82., Vector2.ZERO, -9.],
			[Vector2(47, -36), -18., Vector2.ZERO, 12.], [Vector2(37, -25), 30., Vector2.ZERO, 14.]],
	},
}


static func relaxed(base: Dictionary, breath: float) -> Dictionary:
	var pose := base.merged(RELAXED[base.near_item], true)
	pose.pelvis += Vector2(breath * .35, -breath * .50)
	pose.torso_deg += breath * .7
	pose.neck_deg = -1.1 - breath * .45
	pose.head_deg = 0.0
	pose.near_foot_deg = 0.0
	pose.far_foot_deg = 0.0
	pose.two_hand_hilt += Vector2(breath * .55, -breath * .65)
	pose.two_hand_deg += breath * 1.1
	pose.scarf_tail_deg = breath * 1.3
	return pose


static func gait(pose: Dictionary, phase: float, running: bool, relaxed_stance: bool) -> Dictionary:
	var is_axe: bool = pose.near_item == AXE
	var index := (0 if relaxed_stance else 2) + int(running)
	var carry: Vector3 = CARRY[pose.near_item][index]
	var stride := TAU * phase
	var reach := sin(stride - .27)
	var rise := cos(stride * 2.0 - .31)
	var arm_swing := 1.4 if is_axe else 2.1
	pose.two_hand_hilt = Vector2(carry.x, carry.y) + Vector2(reach * arm_swing, rise * (1.25 if running else .7))
	pose.two_hand_deg = carry.z + reach * (3.4 if running else 2.0)
	pose.torso_deg = lerpf(float(pose.torso_deg), (10.0 if is_axe else 13.0) if running else 6.0, .42)
	pose.neck_deg = float(pose.neck_deg) - 1.2
	return pose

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
		&"two_hand_hilt": Vector2(33, -9), &"two_hand_deg": -45.0,
		&"two_hand_jump": Vector3(-1.5, -1.0, -4.0),
		&"two_hand_kick": Vector3(31.0, -12.0, -50.0),
		&"two_hand_backstep": Vector3(-1.5, 2.0, -5.0),
		&"two_hand_recoil": Vector3(-2.0, 3.0, -6.0),
	},
	HALBERD: {
		&"name": "Halberd guard",
		&"pelvis": Vector2(-5, -56.8), &"pelvis_deg": -5.0,
		&"torso_deg": 9.0, &"neck_deg": -4.0, &"head_deg": -1.8,
		&"near_sole": Vector2(-19, 0), &"far_sole": Vector2(25, -2.2),
		&"near_foot_deg": -1.0, &"far_foot_deg": .5,
		&"two_hand_hilt": Vector2(32, -2), &"two_hand_deg": -27.0,
		&"two_hand_jump": Vector3(1.0, -1.0, -4.0),
		&"two_hand_kick": Vector3(33.0, -5.0, -30.0),
		&"two_hand_backstep": Vector3(0.0, 2.0, -4.0),
		&"two_hand_recoil": Vector3(-2.5, 3.0, -5.0),
	},
}
const RELAXED := {
	AXE: {&"pelvis": Vector2(-3, -57.7), &"pelvis_deg": -2.2, &"torso_deg": 2.7,
		&"near_sole": Vector2(-14, 0), &"far_sole": Vector2(18, -2.2),
		&"two_hand_hilt": Vector2(33, -2), &"two_hand_deg": -29.0},
	HALBERD: {&"pelvis": Vector2(-3, -58.3), &"pelvis_deg": -2.8, &"torso_deg": 3.0,
		&"near_sole": Vector2(-14, 0), &"far_sole": Vector2(19, -2.2),
		&"two_hand_hilt": Vector2(31, 2), &"two_hand_deg": -18.0},
}
# Relaxed walk/run, then combat walk/run. Each vector holds the hilt x/y and blade angle.
const CARRY := {
	AXE: [Vector3(34, -5, -36), Vector3(34, -8, -43), Vector3(34, -9, -45), Vector3(36, -10, -49)],
	HALBERD: [Vector3(31, 0, -22), Vector3(31, -3, -27), Vector3(32, -2, -26), Vector3(33, -4, -31)],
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
		&"horizontal": [[Vector2(15, -21), -98., Vector2(-9, 3), -12.],
			[Vector2(29, 0), -24., Vector2(10, 4), 12.], [Vector2(9, 14), 24., Vector2(12, 5), 16.]],
		&"reverse": [[Vector2(-2, 14), 30., Vector2(-4, 5), 7.],
			[Vector2(33, 5), -22., Vector2(8, 4), 11.], [Vector2(20, -17), -78., Vector2(3, 3), -6.]],
		&"overhead": [[Vector2(13, -23), -106., Vector2(-9, 5), -14.],
			[Vector2(30, -2), -28., Vector2(11, 5), 14.], [Vector2(6, 14), 29., Vector2(13, 5), 18.]],
		&"heavy": [[Vector2(10, -26), -117., Vector2(-14, 6), -20.],
			[Vector2(32, 5), -16., Vector2(16, 7), 17.], [Vector2(3, 9), 34., Vector2(17, 7), 22.]],
		&"air_cut": [[Vector2(14, -21), -101., Vector2.ZERO, -13.],
			[Vector2(27, -4), -27., Vector2.ZERO, 11.], [Vector2(-4, 3), 36., Vector2.ZERO, 16.]],
	},
	HALBERD: {
		&"horizontal": [[Vector2(12, -25), -58., Vector2(-7, 2), -9.],
			[Vector2(22, -4), -18., Vector2(8, 3), 10.], [Vector2(7, -2), 12., Vector2(9, 3), 13.]],
		&"reverse": [[Vector2(2, 0), 18., Vector2(-4, 3), 7.],
			[Vector2(22, -4), -14., Vector2(7, 3), 10.], [Vector2(14, -23), -54., Vector2(3, 2), -7.]],
		&"heavy": [[Vector2(9, -25), -60., Vector2(-10, 4), -15.],
			[Vector2(26, -1), -16., Vector2(13, 5), 14.], [Vector2(4, 0), 23., Vector2(14, 5), 18.]],
		&"thrust": [[Vector2(12, 3), -27., Vector2(-6, 2), -7.],
			[Vector2(34, 5), -21., Vector2(12, 3), 13.], [Vector2(28, 6), -23., Vector2(9, 3), 8.]],
		&"air_cut": [[Vector2(19, -17), -78., Vector2.ZERO, -9.],
			[Vector2(27, -2), -23., Vector2.ZERO, 12.], [Vector2(3, -5), 20., Vector2.ZERO, 14.]],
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

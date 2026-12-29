extends RefCounted
## Idle and moving poses for Smith's shorter legs and broader shoulders.

const RIG := preload("res://actors/ember_guard/smith_rig.gd")
const WAIST: Vector2 = (RIG.JOINTS.torso - RIG.JOINTS.pelvis) * RIG.UNIT
const SHOULDER: Vector2 = (RIG.JOINTS.far_upper_arm - RIG.JOINTS.torso) * RIG.UNIT
const IDLE_SWING := 2.0
const WALK_SWING := 7.0
const RUN_SWING := 13.0
# Center the ankle under each hip. The registered sole lies forward of
# the ankle by different amounts in the two paintings.
const FOOT_CENTER := {&"near": -1.14, &"far": 12.54}
# Lift the boot before it pulls the hips down at the back of the stride.
# The contact rail still advances with the actual ground speed.
const CONTACT := 0.26
const DEPTH_DROP := 2.5
# Broad toes lift the ankle quickly under rotation. Ease into the pitch
# on takeoff and settle the foot before contact to soften knee acceleration.
const SWING := [
	Vector4(0.00, 0.00, 0.0, 0.0),
	Vector4(0.10, -0.108, 4.2, 4.0),
	Vector4(0.23, -0.056, 11.8, 25.0),
	Vector4(0.35, 0.13, 14.0, 30.0),
	Vector4(0.51, 0.50, 13.0, 20.0),
	Vector4(0.69, 0.92, 10.5, -2.0),
	Vector4(0.87, 1.085, 5.6, -8.0),
	Vector4(0.94, 1.078, 2.0, -4.1),
	Vector4(1.00, 1.00, 0.0, 0.0),
]


static func body(phase: float) -> Dictionary:
	var swing := TAU * phase
	var step := 2.0 * swing
	var rise := 0.43 * cos(step - 1.73)
	return {
		"pelvis": Vector2(0.32 * sin(swing), -55.73 + rise) - RIG.RETARGET_PELVIS,
		"pelvis_deg": -0.80 * sin(swing) - RIG.RETARGET_PELVIS_DEG,
		"torso_deg": 5.8 + 0.48 * sin(swing - 0.32) - RIG.RETARGET_TORSO_DEG,
		"neck_deg": 1.1 - 0.28 * sin(swing - 0.32),
		"head_deg": -0.56 + 0.20 * sin(step),
		"scarf_tail_deg": 0.0,
	}


static func free_arm(pose: Dictionary, phase: float, sweep_deg: float) -> void:
	# Bias the swing behind the hip as the stride lengthens. The forearm
	# follows a little later so the elbow stays bent through the reversal.
	var swing := TAU * phase
	var upper := deg_to_rad(90.0 + sweep_deg * (1.35 - cos(swing)))
	var forearm := deg_to_rad(51.0 + sweep_deg * (1.35 - 0.8 * cos(swing - 0.24)))
	var hips := deg_to_rad(float(pose.pelvis_deg) + RIG.RETARGET_PELVIS_DEG)
	var chest := deg_to_rad(float(pose.torso_deg) + RIG.RETARGET_TORSO_DEG)
	var waist: Vector2 = pose.pelvis + RIG.RETARGET_PELVIS + WAIST.rotated(hips)
	var shoulder := waist + SHOULDER.rotated(chest)
	var elbow := shoulder + Vector2.from_angle(upper) * RIG.ARM.x
	var grip := elbow + Vector2.from_angle(forearm) * (RIG.ARM.y + EmberGuard.HAND)
	pose.far_grip = grip - RIG.RETARGET_FAR_GRIP
	pose.far_hand_deg = rad_to_deg(forearm)
	pose.far_weapon_deg = pose.far_hand_deg + pose.far_grip_axis_deg
	pose.far_wrist_alignment = 1.0

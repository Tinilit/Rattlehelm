extends RefCounted
## Idle and moving poses for Smith's shorter legs and broader shoulders.

const RIG := preload("res://actors/ember_guard/smith_rig.gd")
const WAIST: Vector2 = (RIG.JOINTS.torso - RIG.JOINTS.pelvis) * RIG.UNIT
const NEAR_SHOULDER: Vector2 = (RIG.JOINTS.near_upper_arm - RIG.JOINTS.torso) * RIG.UNIT
const SHOULDER: Vector2 = (RIG.JOINTS.far_upper_arm - RIG.JOINTS.torso) * RIG.UNIT
const IDLE_SWING := 2.0
const WALK_SWING := 7.0
const RUN_SWING := 13.0
const STRIDE_FLEX_DEG := 15.0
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


static func armored_idle(pose: Dictionary, phase: float) -> void:
	# Rest the near elbow closer to the skirt and let the far sleeve
	# clear the breastplate. Only unoccupied arms follow the breath.
	if not pose.near_item.is_empty() and not pose.far_item.is_empty():
		return
	var breath := TAU * phase
	var swing := 1.6 * cos(breath)
	var lag := 1.1 * cos(breath - 0.24)
	if pose.near_item.is_empty():
		_rest_arm(pose, true, 104.5 + swing, 79.0 + lag)
	if pose.far_item.is_empty():
		_rest_arm(pose, false, 63.5 - swing, 57.5 - lag)
	pose.arm_follow = Vector2(float(pose.near_item.is_empty()), float(pose.far_item.is_empty()))


static func moving_main_arm(pose: Dictionary, angles: Vector2) -> void:
	# Lead from Smith's recessed shoulder and lift the forearm slightly.
	const LEAD := 9.5
	_rest_arm(pose, true, angles.x - LEAD, angles.y - LEAD - STRIDE_FLEX_DEG)
	pose.arm_follow = Vector2.RIGHT


static func free_arm(pose: Dictionary, phase: float, sweep_deg: float) -> void:
	# Bias the swing behind the hip as the stride lengthens. The forearm
	# follows a little later so the elbow stays bent through the reversal.
	var swing := TAU * phase
	var upper := 90.0 + sweep_deg * (1.35 - cos(swing))
	var forearm := 51.0 + sweep_deg * (1.35 - 0.8 * cos(swing - 0.24))
	# Split the bend so the empty hand stays close to the hip.
	var tuck := 0.0 if sweep_deg == IDLE_SWING else STRIDE_FLEX_DEG * 0.5
	_rest_arm(pose, false, upper + tuck, forearm - tuck)


static func _rest_arm(pose: Dictionary, near: bool, upper: float, forearm: float) -> void:
	var hips := deg_to_rad(float(pose.pelvis_deg) + RIG.RETARGET_PELVIS_DEG)
	var chest := deg_to_rad(float(pose.torso_deg) + RIG.RETARGET_TORSO_DEG)
	var waist: Vector2 = pose.pelvis + RIG.RETARGET_PELVIS + WAIST.rotated(hips)
	var shoulder := waist + (NEAR_SHOULDER if near else SHOULDER).rotated(chest)
	var elbow := shoulder + Vector2.from_angle(deg_to_rad(upper)) * RIG.ARM.x
	var grip := elbow + Vector2.from_angle(deg_to_rad(forearm)) * (RIG.ARM.y + EmberGuard.HAND)
	if near:
		pose.near_grip = grip - RIG.RETARGET_NEAR_GRIP
		pose.near_hand_deg = forearm
		pose.near_weapon_deg = forearm + pose.near_grip_axis_deg
		pose.near_wrist_alignment = 1.0
	else:
		pose.far_grip = grip - RIG.RETARGET_FAR_GRIP
		pose.far_hand_deg = forearm
		pose.far_weapon_deg = forearm + pose.far_grip_axis_deg
		pose.far_wrist_alignment = 1.0

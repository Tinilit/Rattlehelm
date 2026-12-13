extends RefCounted
## Short grounded actions share the regular leg rig and the strike clock.

const TAKEOFF := 0.065
const FLIGHT := 0.202
const RECOVERY := 0.103
const BACKSTEP_DURATION := TAKEOFF + FLIGHT + RECOVERY
const BACKSTEP_SPEED := 220.0
const BACKSTEP_LIFT := 8.2


static func backstep(base: Dictionary, elapsed: float) -> Dictionary:
	var pose := base.duplicate()
	var air := clampf((elapsed - TAKEOFF) / FLIGHT, 0.0, 1.0)
	var lift := sin(air * PI)
	var anticipation := smoothstep(0.0, TAKEOFF, elapsed) * (1.0 - smoothstep(0.0, .24, air))
	var landing := smoothstep(.79, 1.0, air) * (1.0 - smoothstep(0.0, RECOVERY, elapsed - TAKEOFF - FLIGHT))
	var compression := 4.5 * anticipation + 4.1 * landing
	pose.pelvis = (base.pelvis as Vector2) + Vector2(-3.8 * lift - 2.0 * compression / 4.5, compression)
	pose.fit_standing_knees = false
	pose.torso_deg = float(base.torso_deg) - 10.0 * lift + 5.0 * landing
	pose.head_deg = float(base.head_deg) - pose.torso_deg * .19
	pose.scarf_tail_deg = float(base.get(&"scarf_tail_deg", 0.0)) + 14.0 * lift
	pose.near_sole = (base.near_sole as Vector2) + Vector2(-8.0 * lift, -3.4 * lift)
	pose.far_sole = (base.far_sole as Vector2) + Vector2(5.5 * lift, -7.4 * lift)
	pose.near_foot_deg = -9.0 * lift
	pose.far_foot_deg = 14.0 * lift
	pose.near_planted = air == 0.0 or air == 1.0
	pose.far_planted = pose.near_planted
	if base.has(&"two_hand_backstep"):
		var shift: Vector3 = base.two_hand_backstep
		pose.two_hand_hilt += Vector2(shift.x, shift.y) * lift
		pose.two_hand_deg += shift.z * lift
	pose.visual_lift = BACKSTEP_LIFT * lift
	return pose

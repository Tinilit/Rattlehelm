extends RefCounted
## Short grounded actions share the regular leg rig and the strike clock.

const TAKEOFF := 0.065
const FLIGHT := 0.202
const RECOVERY := 0.103
const BACKSTEP_DURATION := TAKEOFF + FLIGHT + RECOVERY
const BACKSTEP_SPEED := 220.0
const BACKSTEP_LIFT := 8.2
const KICK := {"duration": 0.52, "startup": 0.205, "active": Vector2(0.205, 0.273),
	"combo": Vector2.ZERO, "trail": Vector2(-2, -1), "release": 0.49, "chain_at": 0.52}
# Time, kicking sole, toe pitch, hips and chest. Each key preserves the far sole.
const KICK_KEYS := [
	[0.0, Vector2.ZERO, 0.0, Vector2.ZERO, 0.0],
	[.075, Vector2(0, -2), -8., Vector2(3, 1), -5.],
	[.155, Vector2(24, -33), -52., Vector2(7, -1), -14.],
	[.215, Vector2(69, -47), -74., Vector2(11, 1), -19.],
	[.267, Vector2(68, -45), -74., Vector2(12, 2), -18.],
	[.345, Vector2(27, -29), -48., Vector2(7, 1), -12.],
	[.445, Vector2(6, -3), -9., Vector2(2, 2), -3.],
	[.52, Vector2.ZERO, 0.0, Vector2.ZERO, 0.0],
]


static func kick(base: Dictionary, seconds: float) -> Dictionary:
	var pose := base.duplicate()
	var index := 0
	while index < KICK_KEYS.size() - 2 and seconds > float(KICK_KEYS[index + 1][0]):
		index += 1
	var from: Array = KICK_KEYS[index]
	var to: Array = KICK_KEYS[index + 1]
	var weight := smoothstep(from[0], to[0], seconds)
	pose.near_sole = (base.near_sole as Vector2) + (from[1] as Vector2).lerp(to[1], weight)
	pose.near_foot_deg = lerpf(from[2], to[2], weight)
	pose.near_planted = seconds <= 0.01 or seconds >= 0.515
	pose.near_leg_bend = -1.0
	pose.fit_standing_knees = false
	pose.support = &"far"
	pose.pelvis = (base.pelvis as Vector2) + (from[3] as Vector2).lerp(to[3], weight)
	pose.torso_deg = float(base.torso_deg) + lerpf(from[4], to[4], weight)
	pose.neck_deg = float(base.neck_deg) - lerpf(from[4], to[4], weight) * .48
	if seconds >= .15 and seconds < .31:
		pose.expression = &"effort"
	return pose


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
	pose.visual_lift = BACKSTEP_LIFT * lift
	return pose

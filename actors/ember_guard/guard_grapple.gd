extends RefCounted
## Close fighting in the fitted skeleton's facing-local coordinates. The two
## palm sockets also drive the support point for the carried enemy.

const Stake := preload("res://actors/ember_guard/guard_stake.gd")
const STAKE_CONTACT := Stake.CONTACT
const STAKE_TIME := Stake.DURATION
const KICKS := [&"soccer_kick", &"stomp"]
const MOVES := [&"lift", &"throw", &"stake"] + KICKS
const GATHER := 0.15
const OVERHEAD := 0.50
const RELEASE := 0.17
const RECOVER := 0.42
const CONTACT := 0.22
const KICK_TIME := 0.46
const DOWN_TIME := 3.0


static func sample(base: Dictionary, kind: StringName, time: float) -> Dictionary:
	var pose := base.duplicate()
	pose.hands_free = true
	pose.fit_standing_knees = false
	pose.near_empty_style = &"closed"
	pose.far_empty_style = &"closed"
	if kind in KICKS:
		_kick(pose, kind == &"stomp", time)
	elif kind == &"throw" and base.get(&"toss", false):
		_pitch(pose, time)
	else:
		_lift(pose, kind == &"throw", time)
	return pose


static func _pitch(pose: Dictionary, time: float) -> void:
	var wind := smoothstep(0, 0.095, time)
	var drive := smoothstep(0.09, RELEASE + 0.035, time)
	var follow := smoothstep(RELEASE, 0.27, time)
	var weight := 1.0 - smoothstep(0.26, RECOVER, time)
	var hand := Vector2(-42, -130).lerp(Vector2(67, -118), drive)
	hand.y += -22.0 * sin(PI * drive) + 57.0 * follow
	pose.near_grip = pose.near_grip.lerp(hand, wind * weight)
	pose.far_grip += Vector2(22 - 38 * drive, -19) * wind * weight
	pose.near_arm_bend = -1.0
	pose.near_hand_deg = lerpf(-105, 25, drive) * wind * weight
	pose.torso_deg += (-10 * wind + 32 * drive) * weight
	pose.head_deg += 9.0 * drive * weight
	pose.expression = &"effort" if time < 0.28 else &"neutral"


static func _lift(pose: Dictionary, releasing: bool, time: float) -> void:
	# Squat, scoop under the opponent, drive up through the knees first.
	var gather := 1.0 if releasing else smoothstep(0.0, GATHER, time)
	var heave := 1.0 if releasing else smoothstep(GATHER, OVERHEAD, time)
	var crouch := gather * (1.0 - (1.0 if releasing else smoothstep(GATHER, OVERHEAD - 0.10, time)))
	var drive := smoothstep(0.04, RELEASE + 0.08, time) if releasing else 0.0
	var settle := smoothstep(RELEASE + 0.09, RECOVER, time) if releasing else 0.0
	var windup := sin(PI * minf(1.0, time / 0.12)) if releasing else 0.0
	var strain := 1.0 - settle
	var arch := -8.0 * heave - 8.0 * windup + 37.0 * drive
	pose.pelvis += Vector2(-5.0 * crouch + 6.0 * drive, 23.0 * crouch + 6.0 * drive + 2.0 * heave) * strain
	pose.torso_deg += (40.0 * crouch + arch) * strain
	pose.neck_deg += (20.0 * crouch + arch * 0.5) * strain
	pose.head_deg += (24.0 * crouch - 8.0 * heave + 15.0 * drive) * strain
	pose.expression = &"effort" if time < 0.72 else &"neutral"
	var breath := 1.3 * sin(maxf(time - OVERHEAD, 0.0) * 4.5)
	# Arc both hands out in front of the face before locking out overhead.
	var center := Vector2(50, -19).lerp(Vector2(-2, -155 + breath), heave)
	if pose.get(&"barrel", false):
		center.y -= 23.0 * heave
	center.x += 38.0 * sin(PI * heave) - 16.0 * windup
	center = center.lerp(Vector2(62, -108), drive)
	var spread := lerpf(12, 29, heave) - 20.0 * drive
	var weight := gather * strain
	pose.near_grip = pose.near_grip.lerp(center - Vector2(spread, 0), weight)
	pose.far_grip = pose.far_grip.lerp(center + Vector2(spread, 0), weight)
	pose.near_hand_deg = lerpf(40, -93 + 72 * drive, heave) * strain
	pose.far_hand_deg = lerpf(60, -74 + 62 * drive, heave) * strain
	pose.near_arm_bend = -1.0
	pose.far_arm_bend = 1.0
	pose.support = &"both"


static func _kick(pose: Dictionary, stomp: bool, time: float) -> void:
	var chamber := smoothstep(0.0, 0.13, time)
	var drive := smoothstep(0.13, CONTACT, time)
	var follow := smoothstep(CONTACT, 0.30, time)
	var settle := smoothstep(0.29, KICK_TIME, time)
	var weight := chamber * (1.0 - settle)
	var push := drive * (1.0 - settle)
	pose.support = &"near"
	pose.far_planted = weight < 0.001
	pose.far_leg_bend = -1.0
	pose.far_foot_deg = (lerpf(8, 0, drive) if stomp else lerpf(18, -34, drive)) * weight
	pose.pelvis += Vector2(-5.0 * weight + 9.0 * push, 3.0 * weight + (7.0 if stomp else 2.0) * push)
	pose.torso_deg += (17.0 if stomp else -15.0) * push
	pose.neck_deg += 11.0 * weight
	pose.head_deg += 24.0 * weight
	pose.near_grip += Vector2(-24, 12) * push
	pose.far_grip += Vector2(-12, -9) * weight
	pose.expression = &"effort" if time < 0.31 else &"neutral"
	# Vertical heel drive or a horizontal instep swing with a high follow-through.
	var foot := Vector2(31, -48) if stomp else Vector2(-17, -17)
	foot = foot.lerp(Vector2(36, -17) if stomp else Vector2(46, -18), drive)
	foot.y -= (8.0 if stomp else 17.0) * follow
	pose.far_sole = pose.far_sole.lerp(foot, weight)

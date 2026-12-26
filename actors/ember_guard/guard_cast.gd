extends RefCounted
## A single palm thrust for the guard and an offhand ritual for the summoner.

const GUNS := preload("res://actors/ember_guard/guard_firearms.gd")
const RELEASE := 0.255
const HOLD := 0.30
const DURATION := 0.60
const COOLDOWN := 0.80
const SUMMON_RELEASE := 1.25
const SUMMON_DURATION := 1.75


static func summon(pose: Dictionary, time: float) -> Dictionary:
	# Gather low, raise the offhand, then drive it down at the seal.
	var gather := smoothstep(0.0, 0.24, time)
	var rise := smoothstep(0.19, 0.78, time)
	var drop := smoothstep(1.02, SUMMON_RELEASE, time)
	var recover := smoothstep(1.35, SUMMON_DURATION, time)
	var open := gather - recover
	var high := rise - drop
	var strike := drop - recover
	var pulse := sin((time - 0.7) * TAU * 2.25) * high
	pose.fit_standing_knees = false
	pose.pelvis += Vector2(1.0, 5.0) * open + Vector2(-3.0, -5.0) * high + Vector2(2.0, 3.0) * strike
	pose.torso_deg += 8.0 * open - 20.0 * high + 7.0 * strike
	pose.head_deg += 17.0 * open - 33.0 * high + 2.0 * pulse + 6.0 * strike
	pose.neck_deg += 8.0 * open - 14.0 * high
	if time > 0.1 and time < 1.48:
		pose.far_empty_style = &"support"

	# Keep the near fist low beside the belt as the torso rocks back.
	pose.near_grip = (pose.near_grip as Vector2).lerp(Vector2(-7, -56), open) \
		+ Vector2(-10, -6) * high + Vector2(-1, 6) * strike
	pose.near_hand_deg = lerpf(pose.near_hand_deg, 50.0, open) - 11.0 * high + 20.0 * strike
	pose.far_grip += Vector2(8, 21) * open + Vector2(-13, -66 + 1.5 * pulse) * high + Vector2(15, 7) * strike
	pose.far_hand_deg += 34.0 * open - 64.0 * high + 8.0 * strike - 15.0 * sin(PI * high)
	return pose


static func reach(time: float) -> float:
	return smoothstep(0.0, 0.14, time) * (1.0 - smoothstep(0.34, DURATION, time))


static func sample(pose: Dictionary, time: float, relaxed: bool) -> Dictionary:
	var separation := reach(time)
	var drive := smoothstep(0.145, 0.263, time)
	var effort := separation * lerpf(-0.42, 1.0, drive)
	pose[&"cast_weight"] = separation
	pose[&"pelvis"] += Vector2(1.6, 2.3) * separation
	pose[&"torso_deg"] += 12.0 * effort
	pose[&"head_deg"] -= 2.5 * effort
	if time >= 0.19 and time <= 0.36:
		pose[&"expression"] = &"effort"
	if pose.has(&"two_hand_hilt") and not relaxed:
		pose[&"two_hand_hilt"] += Vector2(-10.0, 17.0) * separation
		pose[&"two_hand_deg"] += 59.0 * separation
	elif not pose.has(&"two_hand_hilt") and not relaxed and not pose.near_item.is_empty():
		pose[&"near_grip"] += Vector2(-5.0, 11.0) * separation
		var lowered := GUNS.PISTOL.GRIP_ANGLE + 20.0 if GUNS.ITEMS.has(pose.near_item) else -16.0
		pose[&"near_weapon_deg"] = lerpf(pose.near_weapon_deg, lowered, separation)
	return pose

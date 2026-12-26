extends RefCounted
## A single palm thrust for the guard and a two-handed ritual for the summoner.

const GUNS := preload("res://actors/ember_guard/guard_firearms.gd")
const RELEASE := 0.255
const HOLD := 0.30
const DURATION := 0.60
const COOLDOWN := 0.80
const SUMMON_RELEASE := 1.25
const SUMMON_DURATION := 1.75


static func summon(pose: Dictionary, time: float) -> Dictionary:
	# Sink into the planted boots, open both arms in a wide arc, then
	# drive the palms down as the creature breaks through the floor.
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
		pose.near_empty_style = &"support"
		pose.far_empty_style = &"support"

	# Swing the rear arm around the shoulder instead of interpolating a
	# straight path from waist to crown that would fold the elbow in half.
	var sweep := smoothstep(0.12, 0.76, time) - smoothstep(0.96, 1.32, time)
	if sweep > 0.0:
		pose[&"summon_sweep"] = true
	var shoulder := Vector2(-12, -96).lerp(Vector2(-25, -98), high) + Vector2(6, 6) * strike
	var radius := lerpf(35.0, 50.0, sweep)
	var angle := 57.0 + 176.0 * sweep + 4.0 * pulse
	pose.near_grip = (pose.near_grip as Vector2).lerp(shoulder + Vector2.from_angle(deg_to_rad(angle)) * radius, open)
	pose.near_hand_deg = lerpf(pose.near_hand_deg, angle - 45.0 + 33.0 * sweep + 10.0 * strike, open)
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

extends RefCounted
## The same palm thrust drives all three spells.

const PISTOL := preload("res://actors/ember_guard/guard_pistol.gd")
const RELEASE := 0.255
const DURATION := 0.60
const COOLDOWN := 0.80


static func sample(pose: Dictionary, time: float, relaxed: bool) -> Dictionary:
	var separation := smoothstep(0.0, 0.14, time) * (1.0 - smoothstep(0.34, DURATION, time))
	var drive := smoothstep(0.145, 0.263, time)
	var effort := separation * lerpf(-0.42, 1.0, drive)
	pose[&"cast_weight"] = separation
	pose[&"cast_drive"] = smoothstep(0.145, RELEASE, time)
	# Relative to the actual far shoulder. Leave enough reach in reserve
	# for a small elbow bend at full extension.
	pose[&"cast_reach"] = Vector2(16.0, -14.0).lerp(Vector2(48.5, 2.0), drive)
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
		var lowered := PISTOL.GRIP_ANGLE + 20.0 if pose.near_item == PISTOL.ID else -16.0
		pose[&"near_weapon_deg"] = lerpf(pose.near_weapon_deg, lowered, separation)
	return pose

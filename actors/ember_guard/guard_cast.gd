extends RefCounted
## The same palm thrust drives all three spells.

const GUNS := preload("res://actors/ember_guard/guard_firearms.gd")
const RELEASE := 0.255
const HOLD := 0.30
const DURATION := 0.60
const COOLDOWN := 0.80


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

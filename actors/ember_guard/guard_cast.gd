extends RefCounted
## A single palm thrust for the guard and an offhand ritual for the summoner.

const GUNS := preload("res://actors/ember_guard/guard_firearms.gd")
const Spells := preload("res://game/spell_book.gd")
const RELEASE := 0.255
const HOLD := 0.30
const DURATION := 0.60
const COOLDOWN := 0.80
const EXHALE_END := RELEASE + Spells.BREATH_LENGTH
const BREATH_END := EXHALE_END + 0.225
const STAFF_COOLDOWN := 2.0
const SUMMON_RELEASE := 1.25
const SUMMON_DURATION := 1.75


static func summon(pose: Dictionary, time: float) -> Dictionary:
	# Gather low, lift the staff, then tip the crystal toward the seal.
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
	# Keep the near fist low beside the belt as the torso rocks back.
	pose.near_grip = (pose.near_grip as Vector2).lerp(Vector2(-7, -56), open) \
		+ Vector2(-10, -6) * high + Vector2(-1, 6) * strike
	pose.near_hand_deg = lerpf(pose.near_hand_deg, 50.0, open) - 11.0 * high + 20.0 * strike
	# The held-item axis drives the wrist and all three layers of the grip.
	# Reach away from the chest on the way up and down so the long shaft
	# clears the horns without forcing the wrist to bend back.
	var arc := 6.0 * sin(PI * high)
	pose.far_grip += Vector2(7, 4) * open + Vector2(arc - 2.5, -48 + 1.5 * pulse) * high + Vector2(18, 4) * strike
	pose.far_weapon_deg += -11.0 * open - (21.0 + 1.5 * pulse) * high + 20.0 * strike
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


# Keep both grips available. Draw breath first, pitch into the stream and
# settle back to the underlying gait or strike when the last embers die.
static func breathe(pose: Dictionary, time: float, pitch: float) -> void:
	var inhale := smoothstep(0.0, 0.16, time)
	var blow := smoothstep(0.14, RELEASE + 0.04, time)
	var recover := 1.0 - smoothstep(EXHALE_END, BREATH_END, time)
	var lift := inhale * recover
	var pressure := (1.0 + 0.05 * sin(time * 24.0)) * blow
	pose.staff_lift = (0.74 - 0.3 * blow) * lift
	pose.torso_deg += (-9.0 + 22.0 * pressure) * lift
	pose.neck_deg += (-5.0 + 10.0 * blow) * lift
	var look := clampf(pitch * 0.58, -31.0, 26.0) * blow * recover
	pose.head_deg += (-12.0 + 13.0 * pressure) * lift + look
	pose.neck_deg += look * 0.32
	pose.exhale = smoothstep(RELEASE - 0.095, RELEASE, time) * (1.0 - smoothstep(EXHALE_END, EXHALE_END + 0.075, time))
	if time > 0.13 and time < EXHALE_END + 0.08:
		pose.expression = &"effort"

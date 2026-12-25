extends RefCounted
## Rest on the near knee, raise the lid and bring the loot in close.

const GUNS := preload("res://actors/ember_guard/guard_firearms.gd")
const TWO_HANDED := preload("res://actors/ember_guard/guard_two_handed.gd")
const REWARDS: Array[StringName] = [&"greatsword", &"battle_axe", GUNS.SHOTGUN, GUNS.RIFLE]
# Shared registration for the last frame in the chest and first frame in hand.
const CHEST_OFFSET := Vector2(66, -4)
const PICKUP_GRIP := Vector2(36, -46)
const PICKUP_DEG := -5.0
const OPEN := 0.44
const TAKE := 0.74
const DURATION := 1.24


static func item(reward: StringName) -> Dictionary:
	return GUNS.ITEMS[reward] if GUNS.is_long_gun(reward) else TWO_HANDED.ITEMS[reward]


static func sample(base: Dictionary, time: float, reward: StringName) -> Dictionary:
	if time <= 0.0:
		return base
	var pose := base.duplicate()
	var step := smoothstep(0.0, 0.16, time) * (1.0 - smoothstep(1.08, DURATION, time))
	var kneel := smoothstep(0.16, 0.40, time) * (1.0 - smoothstep(0.88, 1.08, time))
	var lower := smoothstep(0.0, 0.39, time) * (1.0 - smoothstep(0.87, DURATION, time))
	var reach := smoothstep(0.07, OPEN, time) * (1.0 - smoothstep(TAKE, 0.99, time))
	var lift := smoothstep(OPEN, 0.61, time)
	var dip := smoothstep(0.61, TAKE, time)
	var lid_follow := lift * (1.0 - dip)
	var gather := smoothstep(TAKE, DURATION, time)

	# The forward boot lands first. Roll the trailing boot onto its toe
	# while the knee settles, then push off in the opposite order.
	pose.fit_standing_knees = false
	pose.support = &"far" if kneel > 0.0 else &"near"
	pose.far_sole = (base.far_sole as Vector2).lerp(Vector2(40, -2.2), step) - Vector2(0, 6.0 * sin(PI * step))
	pose.far_planted = step == 0.0 or step == 1.0
	pose.near_sole = (base.near_sole as Vector2).lerp(Vector2(-41, 0), kneel) - Vector2(0, 1.25 * sin(PI * kneel))
	pose.near_planted = kneel == 0.0
	pose.near_foot_deg = 100.0 * kneel
	pose.pelvis = (base.pelvis as Vector2).lerp(Vector2(0, -33.4), lower)
	pose.pelvis_deg = lerpf(base.pelvis_deg, 3.0, lower)
	pose.torso_deg = lerpf(base.torso_deg, 16.0, lower) + 15.0 * reach - 5.0 * lid_follow
	pose.head_deg = lerpf(base.head_deg, 36.0, lower) - 9.0 * lid_follow
	pose.neck_deg = lerpf(base.neck_deg, 14.0, lower)

	# Brace the open near hand on the high knee. The other hand lifts
	# the lid, dips into the chest and closes around the loot.
	pose.near_grip = (base.near_grip as Vector2).lerp(Vector2(29, -44), lower).lerp(PICKUP_GRIP, dip)
	pose.near_hand_deg = lerpf(base.near_hand_deg, 20.0, lower)
	pose.near_wrist_alignment = 0.8 * lower
	pose.near_empty_style = &"support" if lower > 0.25 else &"closed"
	var weapon := item(reward)
	var grips: Dictionary = weapon.grip_px
	var support := Vector2(grips.far - grips.near).rotated(deg_to_rad(PICKUP_DEG)) * float(weapon.units_per_px)
	var latch := Vector2(65, -32).lerp(Vector2(68, -64), lift).lerp(PICKUP_GRIP + support, dip)
	var hand := (base.far_grip as Vector2).lerp(latch, reach)
	pose.far_grip = hand
	pose.far_hand_deg = lerpf(base.far_hand_deg, 29.0 - 43.0 * lift + 17.0 * dip, reach)
	if time >= TAKE:
		# Melee pivots lie under the forward palm and gun pivots under the trigger hand.
		var firearm := GUNS.is_long_gun(reward)
		var start := Vector2(35.4, -2.6) + (Vector2.ZERO if firearm else support)
		pose.near_item = reward
		pose.two_hand_hilt = start.lerp(Vector2(15, -10) if firearm else Vector2(41, -11), gather)
		pose.two_hand_hilt.y -= sin(gather * PI) * 10.0
		pose.two_hand_deg = lerpf(PICKUP_DEG, 15.0 if firearm else -25.0, gather)
	pose.far_empty_style = &"support" if time >= 0.12 and time < TAKE else &"closed"
	return pose

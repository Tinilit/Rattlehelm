extends RefCounted
## Cup the work in one palm, polish it with the other and lift it for inspection.

const Workpiece := preload("res://actors/ember_guard/guard_workpieces.gd")
const ITEM_COUNT := Workpiece.Kind.COUNT

const GATHER := 0.23
const RESTORE := 1.38
const DURATION := 1.65


static func sample(base: Dictionary, time: float) -> Dictionary:
	var pose := base.duplicate()
	pose.near_empty_style = &"support" if time > 0.06 and time < 1.59 else &"closed"
	pose.far_empty_style = pose.near_empty_style
	pose.craft_weight = smoothstep(0.11, 0.26, time) * (1.0 - smoothstep(1.39, 1.53, time))
	if time >= RESTORE:
		return pose
	var reach := smoothstep(0.0, 0.30, time)
	var contact := smoothstep(0.17, 0.33, time) * (1.0 - smoothstep(1.18, 1.32, time))
	var inspect := smoothstep(1.20, 1.37, time) * reach
	var phase := clampf((time - 0.30) / 0.96, 0.0, 1.0)
	var turn := TAU * 3.0 * phase - 0.44 * sin(TAU * phase)
	var slide := sin(turn) * contact
	var press := cos(turn) * contact

	# Follow the small circles with the shoulders, keeping the boots planted.
	pose.torso_deg += 6.0 * reach + 1.1 * slide - 3.0 * inspect
	pose.neck_deg += 11.0 * reach - 4.0 * inspect
	pose.head_deg += 31.0 * reach + 1.5 * press - 8.0 * inspect
	var anchor := Vector2(35, -78) + Vector2(-0.9 * slide + 5.0 * inspect, 0.9 * press - 7.0 * inspect)
	var rub := Vector2(29.5, -86) + Vector2(2.8 * slide - 6.5 * inspect, 2.9 * press + 7.0 * inspect)
	pose.far_grip = (base.far_grip as Vector2).lerp(anchor, reach)
	pose.near_grip = (base.near_grip as Vector2).lerp(rub, reach)
	pose.far_hand_deg = lerpf(base.far_hand_deg, -38.0 + 6.0 * slide, reach)
	pose.near_hand_deg = lerpf(base.near_hand_deg, -2.0 + 9.0 * press, reach)
	return pose

extends RefCounted
## Relaxed upper-body motion shares the combat gait's foot and pelvis tracks.

const BREATH_PERIOD := 2.8
# Painted shaft directions relative to each wrist-to-palm axis.
const NEAR_GRIP_AXIS := 52.0
const FAR_GRIP_AXIS := 24.0


static func idle(base: Dictionary, clock: float, near_item: StringName, far_item: StringName) -> Dictionary:
	var breath := TAU * fposmod(clock, BREATH_PERIOD) / BREATH_PERIOD
	var expansion := sin(breath)
	var sway := sin(breath + 0.75)
	var pose := base.merged({
		"name": "Relaxed idle",
		"reason": "Weight rests on two feet while the hands carry low beside the hips.",
		"support": "both",
		"pelvis": Vector2(-1.8 + sway * 0.48, -60.8 - expansion * 0.42),
		"pelvis_deg": -2.0 + sway * 0.65,
		"torso_deg": 2.1 - expansion * 1.05,
		"neck_deg": 0.55 + sin(breath - 0.60) * 0.55,
		"head_deg": -0.20 - sway * 0.40,
		"scarf_tail_deg": sin(breath - 0.85) * 1.6,
		"near_sole": Vector2(-10.5, 0.0),
		"far_sole": Vector2(13.0, -2.2),
		"near_foot_deg": 0.0,
		"far_foot_deg": 0.0,
		"near_floor_y": 0.0,
		"far_floor_y": -2.2,
		"near_planted": true,
		"far_planted": true,
		"fit_standing_knees": true,
		"expression": &"neutral",
	}, true)
	_carry(pose, near_item, far_item, sway, -expansion, 0.75)
	return pose


static func locomotion(gait: Dictionary, phase: float, running: bool,
		near_item: StringName, far_item: StringName) -> Dictionary:
	var pose := gait.duplicate()
	var swing := TAU * fposmod(phase, 1.0)
	pose["torso_deg"] = gait.torso_deg * (0.95 if running else 0.47)
	pose["neck_deg"] = gait.neck_deg * 0.56
	pose["head_deg"] = gait.head_deg * 0.74
	pose["scarf_tail_deg"] = gait.scarf_tail_deg * (0.90 if running else 0.76)
	pose["expression"] = &"neutral"
	_carry(pose, near_item, far_item, sin(swing - 0.3), -sin(swing + 0.22), 1.8 if running else 0.95)
	return pose


static func _carry(pose: Dictionary, near_item: StringName, far_item: StringName,
		near_swing: float, far_swing: float, motion: float) -> void:
	var pelvis: Vector2 = pose.pelvis
	var forward := float(pose.torso_deg) * 0.27
	var near := _hand(near_item, true, near_swing, motion)
	var far := _hand(far_item, false, far_swing, motion)
	if near_item == &"falchion" and far_item == &"falchion":
		far.x += 2.0
		far.y -= 1.0
		far.z += 1.7
	pose.merge({
		"near_grip": pelvis + Vector2(near.x + forward, near.y),
		"far_grip": pelvis + Vector2(far.x + forward, far.y),
		"near_hand_deg": near.z if near_item.is_empty() else near.z - NEAR_GRIP_AXIS,
		"far_hand_deg": far.z if far_item.is_empty() else far.z - FAR_GRIP_AXIS,
		"near_weapon_deg": near.z if not near_item.is_empty() else 125.0,
		"far_weapon_deg": far.z if not far_item.is_empty() else 58.0,
		"weapon_deg": near.z if not near_item.is_empty() else 125.0,
		"near_held_style": &"relaxed_grip",
		"far_held_style": &"relaxed_grip",
		"near_grip_axis_deg": NEAR_GRIP_AXIS,
		"far_grip_axis_deg": FAR_GRIP_AXIS,
	}, true)


static func _hand(item: StringName, near: bool, swing: float, motion: float) -> Vector3:
	var drive := swing * motion
	match item:
		&"falchion":
			if near:
				return Vector3(-25.0 + drive * 1.7, -6.8 - drive * 0.6, 129.0 + drive * 1.4)
			return Vector3(29.1 + drive * 1.8, -5.6 - drive * 0.65, 52.0 + drive * 1.5)
		&"dagger":
			if near:
				return Vector3(-28.6 + drive * 1.5, -3.1 - drive * 0.55, 129.0 + drive * 1.5)
			return Vector3(31.2 + drive * 1.8, 1.3 - drive * 0.85, 63.0 + drive * 2.3)
		_:
			if near:
				return Vector3(-19.2 + drive * 4.4, 5.2 - drive * 1.55, 95.0 - drive * 5.7)
			return Vector3(26.8 + drive * 4.6, 3.2 - drive * 1.4, 74.0 - drive * 5.2)

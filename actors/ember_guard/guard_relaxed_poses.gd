extends RefCounted
## Relaxed upper-body motion shares the combat gait's foot and pelvis tracks.

const ART := preload("res://actors/ember_guard/guard_art.gd")
const GRIP_ART := preload("res://actors/ember_guard/guard_grip_art.gd")
const BREATH_PERIOD := 2.8
const SIDES: Array[StringName] = [&"near", &"far"]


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
	var pelvis: Dictionary = ART.PARTS[&"pelvis"]
	var torso: Dictionary = ART.PARTS[&"torso"]
	var waist_offset: Vector2 = (pelvis.end_px - pelvis.pivot_px) * pelvis.units_per_px
	var waist: Vector2 = pose.pelvis + waist_offset.rotated(deg_to_rad(pose.pelvis_deg))
	for side in SIDES:
		var near := side == &"near"
		var item := near_item if near else far_item
		var drive := (near_swing if near else far_swing) * motion
		var angles := _arm_angles(item, near, drive)
		if near and near_item.is_empty() and not far_item.is_empty():
			angles.x += 16.0
		var shoulder_px: Vector2 = torso.sockets_px[_side_key(side, "shoulder")]
		var shoulder_offset: Vector2 = (shoulder_px - torso.pivot_px) * torso.units_per_px
		var shoulder := waist + shoulder_offset.rotated(deg_to_rad(pose.torso_deg))
		var elbow := shoulder + Vector2.from_angle(deg_to_rad(angles.x)) * EmberGuard.UPPER_ARM
		var grip := elbow + Vector2.from_angle(deg_to_rad(angles.y)) * (EmberGuard.FOREARM + EmberGuard.HAND)
		var shaft_angle := angles.y + float(GRIP_ART.HANDS[side].weapon_grip.palm.grip_axis_offset_deg)
		pose[_side_key(side, "grip")] = grip
		pose[_side_key(side, "hand_deg")] = angles.y
		pose[_side_key(side, "weapon_deg")] = shaft_angle
		pose[_side_key(side, "wrist_alignment")] = 1.0
	pose[&"weapon_deg"] = pose[&"near_weapon_deg"]


static func _arm_angles(item: StringName, near: bool, drive: float) -> Vector2:
	# Upper-arm angle and forearm angle. Carrying keeps the wrist on the forearm's line.
	match item:
		&"falchion":
			if near:
				return Vector2(127.0 - drive * 2.6, 95.2 - drive * 1.45)
			return Vector2(141.0 - drive * 2.1, 83.4 - drive * 1.45)
		&"dagger":
			if near:
				return Vector2(126.0 - drive * 2.8, 96.0 - drive * 1.65)
			return Vector2(140.0 - drive * 2.3, 84.8 - drive * 1.55)
		_:
			if near:
				return Vector2(113.0 - drive * 7.5, 88.0 - drive * 4.0)
			return Vector2(125.0 - drive * 7.0, 72.0 - drive * 3.8)


static func _side_key(side: StringName, field: String) -> StringName:
	return StringName(str(side) + "_" + field)

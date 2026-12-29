extends RefCounted
## Relaxed upper-body motion shares the combat gait's foot and pelvis tracks.

const ART := preload("res://actors/ember_guard/guard_art.gd")
const GRIP_ART := preload("res://actors/ember_guard/guard_grip_art.gd")
const GUNS := preload("res://actors/ember_guard/guard_firearms.gd")
const SMITH_GAIT := preload("res://actors/ember_guard/smith_gait.gd")
enum Carry { ALL, FREE, HANDGUN }
const BREATH_PERIOD := 2.3
const SIDES: Array[StringName] = [&"near", &"far"]


static func _breath(clock: float) -> float:
	return TAU * fposmod(clock, BREATH_PERIOD) / BREATH_PERIOD


static func _swing_effort(running: bool) -> float:
	return 2.8 if running else 1.48


static func has_free_arm(pose: Dictionary) -> bool:
	return not pose.has(&"two_hand_hilt") and pose.near_item.is_empty() != pose.far_item.is_empty()


static func carry_free_arm(pose: Dictionary, clock: float, moving := false, running := false) -> void:
	# Use the same joint angles as relaxed carry, anchored to the combat
	# torso. Only the unoccupied arm may follow this track.
	var phase := TAU * fposmod(clock, 1.0) if moving else _breath(clock) - 0.38
	_carry(pose, pose.near_item, pose.far_item, phase, _swing_effort(running) if moving else 1.0, 0.0, Carry.FREE)


static func carry_handguns(pose: Dictionary, clock: float, moving: bool, running: bool) -> void:
	var phase := TAU * fposmod(clock, 1.0) if moving else _breath(clock) - 0.38
	_carry(pose, pose.near_item, pose.far_item, phase, _swing_effort(running) if moving else 1.0,
		_running_lift(clock) if running else 0.0, Carry.HANDGUN)


static func idle(base: Dictionary, clock: float, near_item: StringName, far_item: StringName) -> Dictionary:
	var breath := _breath(clock)
	var expansion := sin(breath)
	var sway := sin(breath + 0.78) + 0.17 * sin(2.0 * breath - 0.8)
	var pose := base.merged({
		"name": "Relaxed idle",
		"reason": "Weight rests on two feet. The main hand rests low and an armed offhand stays ready.",
		"support": "both",
		"pelvis": Vector2(-1.8 + sway * 0.64, -60.8 - expansion * 0.53),
		"pelvis_deg": -2.0 + sway * 0.80,
		"torso_deg": 2.1 - sin(breath - 0.15) * 1.25 + sway * 0.25,
		"neck_deg": 0.55 + sin(breath - 0.60) * 0.72,
		"head_deg": -0.20 - sin(breath - 0.94) * 0.64,
		"scarf_tail_deg": sin(breath - 1.14) * 2.04,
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
	_carry(pose, near_item, far_item, breath - 0.38, 1.0, 0.0, Carry.ALL, base)
	return pose


static func locomotion(gait: Dictionary, phase: float, running: bool,
		near_item: StringName, far_item: StringName, smith := false) -> Dictionary:
	var pose := gait.duplicate()
	var cycle := fposmod(phase, 1.0)
	var swing := TAU * cycle
	var cycle_yaw := sin(swing - 0.45)
	if running:
		pose["torso_deg"] = gait.torso_deg * 0.94 + cycle_yaw * 0.31
		pose["neck_deg"] = gait.neck_deg - cycle_yaw * 0.22
		pose["head_deg"] = gait.head_deg
		pose["scarf_tail_deg"] = gait.scarf_tail_deg * 0.90 + sin(swing - 1.35) * 1.45
	else:
		pose["torso_deg"] = gait.torso_deg * 0.47 + cycle_yaw * 0.62
		pose["neck_deg"] = gait.neck_deg * 0.56 - sin(swing - 0.81) * 0.54
		pose["head_deg"] = gait.head_deg * 0.74 - sin(swing - 1.03) * 0.47
		pose["scarf_tail_deg"] = gait.scarf_tail_deg * 0.76 + sin(swing - 1.35) * 0.9
	pose["expression"] = &"neutral"
	var near_lift := _running_lift(cycle) if running and not near_item.is_empty() else 0.0
	_carry(pose, near_item, far_item, swing, _swing_effort(running), near_lift, Carry.ALL, gait, smith)
	return pose


static func _running_lift(cycle: float) -> float:
	# The far boot passes under the near weapon early in its swing.
	return 7.0 * smoothstep(0.055, 0.155, cycle) * (1.0 - smoothstep(0.265, 0.37, cycle))


static func _carry(pose: Dictionary, near_item: StringName, far_item: StringName,
		phase: float, effort: float, near_lift: float, mode: Carry, guard := {}, smith := false) -> void:
	var pelvis: Dictionary = ART.PARTS[&"pelvis"]
	var torso: Dictionary = ART.PARTS[&"torso"]
	var waist_offset: Vector2 = (pelvis.end_px - pelvis.pivot_px) * pelvis.units_per_px
	var waist: Vector2 = pose.pelvis + waist_offset.rotated(deg_to_rad(pose.pelvis_deg))
	for side in SIDES:
		var near := side == &"near"
		var item := near_item if near else far_item
		if mode == Carry.HANDGUN and not GUNS.ITEMS.has(item):
			continue
		if mode == Carry.FREE and not item.is_empty():
			continue
		var shoulder_px: Vector2 = torso.sockets_px[_side_key(side, "shoulder")]
		var shoulder_offset: Vector2 = (shoulder_px - torso.pivot_px) * torso.units_per_px
		var shoulder := waist + shoulder_offset.rotated(deg_to_rad(pose.torso_deg))
		if not near and not item.is_empty():
			# Keep the sword guard for every offhand weapon, including a resting pistol.
			# Follow the relaxed torso without changing the bend at the elbow.
			if mode == Carry.ALL:
				var guard_waist: Vector2 = guard.pelvis + waist_offset.rotated(deg_to_rad(guard.pelvis_deg))
				var guard_shoulder := guard_waist + shoulder_offset.rotated(deg_to_rad(guard.torso_deg))
				pose.far_grip += shoulder - guard_shoulder
				pose.far_carry_depth = true
			continue
		# As the near foot reaches forward its upper arm trails. The far
		# shoulder follows half a cycle later with a smaller timing offset.
		var arm_phase := phase - 0.12 if near else phase + PI + 0.24
		var angles := _arm_angles(item, near, arm_phase, effort)
		if near:
			angles.y -= near_lift
			if smith:
				# Solve the same swing on Smith's own shoulder so the hand
				# doesn't pull the elbow straight at the front of the stride.
				SMITH_GAIT.moving_main_arm(pose, angles)
				continue
		var elbow := shoulder + Vector2.from_angle(deg_to_rad(angles.x)) * EmberGuard.UPPER_ARM
		var grip := elbow + Vector2.from_angle(deg_to_rad(angles.y)) * (EmberGuard.FOREARM + EmberGuard.HAND)
		var shaft_angle := angles.y + float(GRIP_ART.HANDS[side].weapon_grip.palm.grip_axis_offset_deg)
		pose[_side_key(side, "grip")] = grip
		pose[_side_key(side, "hand_deg")] = angles.y
		pose[_side_key(side, "weapon_deg")] = shaft_angle
		pose[_side_key(side, "wrist_alignment")] = 1.0
	if mode == Carry.ALL:
		pose[&"weapon_deg"] = pose[&"near_weapon_deg"]


static func _arm_angles(item: StringName, near: bool, phase: float, effort: float) -> Vector2:
	var rest: Vector2
	var amplitude: Vector2
	var lag: float
	match item:
		&"falchion":
			rest = Vector2(129.1, 101.4 - 2.7 * (effort - 1.0))
			amplitude = Vector2(3.55, 1.42)
			lag = 0.48
		&"dagger":
			rest = Vector2(126.0, 98.5 - 1.8 * (effort - 1.0))
			amplitude = Vector2(4.45, 2.28)
			lag = 0.28
		_:
			rest = Vector2(118.0, 89.0) if near else Vector2(98.0, 54.5)
			amplitude = Vector2(6.0, 3.4) if near else Vector2(5.7, 3.25)
			lag = 0.18
	if not near:
		# Keep the far wrist clear as the thigh swings forward in a stride.
		rest -= Vector2(9.0, 11.0) * maxf(0.0, effort - 1.0)
	# The held prop follows the solved forearm and unchanged wrist socket.
	# Heavier props travel less and start their return a little later.
	var upper := cos(phase) + 0.075 * sin(2.0 * phase + 0.34)
	var forearm := cos(phase - lag) + 0.12 * sin(2.0 * phase - lag)
	return rest + Vector2(upper, forearm) * amplitude * effort


static func _side_key(side: StringName, field: String) -> StringName:
	return EmberGuard._side_id(side, field)

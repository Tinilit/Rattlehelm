extends RefCounted
## Hands meet the sternum on every compression. For rescue breaths the
## guard cups the jaw and lowers their face to the other player's mouth.
const Kneel := preload("res://actors/ember_guard/guard_loot.gd")
const DURATION := 3.0
const STEP := 0.34
const PALMS := Vector2(39, -43)
const LIPS := Vector2(56, -42)


static func layers(helper: EmberGuard, patient: EmberGuard, active: bool, breath := false) -> void:
	# Keep the bent knee behind the chest but both working hands in front.
	patient.z_index += 1 if active else -1
	for side in ["near_", "far_"]:
		if active and breath and side == "far_":
			continue
		for part in ["forearm", "bracer", "hand", "thumb", "fingers"]:
			helper.get_part(side + part).z_index = 2 if active else 0


static func sample(base: Dictionary, time: float, target: Vector2) -> Dictionary:
	var breath: bool = base.rescue_breath
	var rise := smoothstep(2.55, DURATION, time)
	var weight := smoothstep(0.12, 0.51, time) * (1.0 - rise)
	var brace := smoothstep(0.19, 0.52, time) * (1.0 - smoothstep(2.43, 2.85, time))
	var pose := Kneel.sample(base, minf(time, 0.54) + 0.70 * rise, &"")
	pose.hands_free = true
	pose.arm_follow = Vector2.ZERO
	pose.near_empty_style = &"support"
	pose.far_empty_style = &"support"
	pose.near_wrist_alignment = 0.0
	pose.far_wrist_alignment = 0.0
	pose.expression = &"effort" if brace > 0.6 else &"neutral"
	# The floor can stop the physical step short beside a wall or a pit.
	# Shift the kneeling pose to reach over the edge without moving the
	# collision footprint through scenery or dropping the helper in a pit.
	var shift := (target - (LIPS if breath else PALMS)) * weight
	pose.near_sole += shift
	pose.far_sole += shift
	pose.pelvis += shift
	if breath:
		# Two distinct breaths with a pause to lift the chin and inhale.
		var bend := 0.0
		for start in [0.37, 1.42]:
			bend += smoothstep(start, start + 0.35, time) * (1.0 - smoothstep(start + 0.72, start + 1.02, time))
		pose.torso_deg = lerpf(pose.torso_deg, 41.0 + 38.0 * bend, weight)
		pose.neck_deg = lerpf(pose.neck_deg, 34.0 + 33.0 * bend, weight)
		pose.head_deg = lerpf(pose.head_deg, 51.0 + 35.0 * bend, weight)
		pose.far_grip = pose.far_grip.lerp(target + Vector2(16, 10), brace)
		pose.near_grip = pose.near_grip.lerp(target + Vector2(-17, 14), brace)
		pose.near_hand_deg = lerpf(base.near_hand_deg, 19.0 + 15.0 * bend, brace)
		pose.far_hand_deg = lerpf(base.far_hand_deg, -26.0, brace)
	else:
		# Drive the shoulders over the stacked palms, then release fully.
		var phase := clampf((time - 0.49) / 0.48, 0.0, 4.0)
		var push := pow(sin(phase * PI), 2.0)
		pose.pelvis += Vector2(2.0, 2.0) * push
		pose.torso_deg = lerpf(pose.torso_deg, 32.0 + 17.0 * push, weight)
		pose.neck_deg = lerpf(pose.neck_deg, 19.0 + 15.0 * push, weight)
		pose.head_deg = lerpf(pose.head_deg, 42.0 + 10.0 * push, weight)
		var palms := target + Vector2(0, -4.0 + 7.0 * push)
		pose.far_grip = pose.far_grip.lerp(palms + Vector2(3, 1), brace)
		pose.near_grip = pose.near_grip.lerp(palms + Vector2(-2, -4), brace)
		pose.near_hand_deg = lerpf(base.near_hand_deg, 16.0 + 8.0 * push, brace)
		pose.far_hand_deg = lerpf(base.far_hand_deg, 29.0, brace)
	return pose

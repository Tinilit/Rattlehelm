extends RefCounted
## Right-facing poses sampled on the regular arm and leg chains. The controller
## supplies the root trajectory and translates the finished paint above the floor.

# Phase, pelvis offset and torso turn, near/far sole swings, and forearm response.
# Each sole key holds horizontal travel, tuck height and the pitch of the boot.
const FLIGHT := [
	[0.00, Vector4(-1.9, 7.2, -3.0, 12.0), Vector3.ZERO, Vector3.ZERO, Vector3(-4.0, 3.0, 0.0)],
	[0.08, Vector4(1.2, -3.8, 2.0, 3.0), Vector3(-4.0, -2.4, 13.0), Vector3(2.6, -5.0, -8.0), Vector3(1.0, -7.0, -8.0)],
	[0.30, Vector4(2.6, -1.9, 4.0, 1.0), Vector3(-11.0, -21.0, 23.0), Vector3(8.0, -28.0, -14.0), Vector3(6.0, -12.0, -15.0)],
	[0.51, Vector4(2.4, 1.2, 2.0, -4.0), Vector3(-8.0, -26.0, 18.0), Vector3(8.5, -31.0, -11.0), Vector3(4.5, -10.0, -14.0)],
	[0.73, Vector4(1.8, 0.4, 0.5, 5.0), Vector3(-4.2, -18.0, 9.0), Vector3(5.2, -23.0, -5.0), Vector3(3.0, -8.0, -9.0)],
	[0.91, Vector4(0.3, -2.2, -2.0, 8.0), Vector3(-1.5, -5.0, -4.0), Vector3(1.6, -6.0, 3.0), Vector3(1.5, -4.2, -4.0)],
	[1.00, Vector4(0.0, -1.2, -0.8, 6.0), Vector3.ZERO, Vector3.ZERO, Vector3(0.0, -2.0, 0.0)],
]
const SIDES: Array[StringName] = [&"near", &"far"]


static func preparation(base: Dictionary, source: Dictionary, phase: float, travel: float) -> Dictionary:
	var weight := smoothstep(0.0, 1.0, phase)
	var target := _body(base, FLIGHT.front()[1], FLIGHT.front()[4], travel)
	for side: StringName in SIDES:
		var sole := _key(side, "sole")
		var floor := _key(side, "floor_y")
		var planted := _key(side, "planted")
		var pitch := _key(side, "foot_deg")
		var initial: Vector2 = source[sole]
		var supported: bool = source.get(planted, true)
		var contact: Vector2 = source[sole] if supported else base[sole]
		target[sole] = initial.lerp(contact, weight)
		target[floor] = float(source.get(floor, contact.y)) if supported else contact.y
		target[planted] = supported or phase >= 1.0
		target[pitch] = lerpf(source.get(pitch, 0.0), 0.0, weight)
	for key: StringName in [&"pelvis", &"near_grip", &"far_grip"]:
		target[key] = (source[key] as Vector2).lerp(target[key], weight)
	for key: StringName in [&"pelvis_deg", &"torso_deg", &"neck_deg", &"head_deg", &"scarf_tail_deg",
			&"near_hand_deg", &"far_hand_deg", &"near_weapon_deg", &"far_weapon_deg"]:
		target[key] = rad_to_deg(lerp_angle(deg_to_rad(source.get(key, target[key])), deg_to_rad(target[key]), weight))
	for side: StringName in SIDES:
		var alignment := _key(side, "wrist_alignment")
		target[alignment] = lerpf(source.get(alignment, 0.0), target.get(alignment, 0.0), weight)
	target[&"support"] = &"both"
	return target


static func airborne(base: Dictionary, takeoff: Dictionary, phase: float, travel: float) -> Dictionary:
	var frame := _frame(phase)
	var pose := _body(base, frame[1], frame[4], travel)
	var placement := smoothstep(0.10, 0.87, phase)
	for index in SIDES.size():
		var side := SIDES[index]
		var sole := _key(side, "sole")
		var ground := (takeoff[sole] as Vector2).lerp(base[sole], placement)
		var swing: Vector3 = frame[index + 2]
		pose[sole] = ground + Vector2(swing.x, swing.y)
		pose[_key(side, "floor_y")] = ground.y
		pose[_key(side, "planted")] = false
		pose[_key(side, "foot_deg")] = swing.z
	pose[&"support"] = &"air"
	return pose


static func landing(base: Dictionary, phase: float, travel: float) -> Dictionary:
	var contact: Array = FLIGHT.back()
	var settle := 1.0 - smoothstep(0.46, 1.0, phase)
	var cushion := smoothstep(0.0, 0.32, phase) * settle
	var body := (contact[1] as Vector4) * settle + Vector4(-1.0, 10.0, -3.0, 7.0) * cushion
	var hands := (contact[4] as Vector3) * settle + Vector3(-2.2, 3.0, 7.0) * cushion
	var pose := _body(base, body, hands, travel)
	for side: StringName in SIDES:
		pose[_key(side, "planted")] = true
		pose[_key(side, "foot_deg")] = 0.0
	pose[&"support"] = &"both"
	return pose


static func _body(base: Dictionary, body: Vector4, hands: Vector3, travel: float) -> Dictionary:
	var pose := base.duplicate()
	var shift := Vector2(body.x, body.y)
	pose.pelvis += shift
	pose.pelvis_deg += body.z
	pose.torso_deg += body.w * lerpf(0.45, 1.0, travel)
	pose.neck_deg -= body.w * 0.18
	pose.head_deg -= body.w * 0.26
	pose.scarf_tail_deg = base.get(&"scarf_tail_deg", 0.0) + body.z * -1.6
	pose.near_grip += shift + Vector2(hands.x, hands.y)
	pose.far_grip += shift + Vector2(-hands.x * 0.36, hands.y * 0.72)
	pose.near_hand_deg += hands.z
	pose.far_hand_deg -= hands.z * 0.38
	pose.near_weapon_deg += hands.z
	pose.far_weapon_deg -= hands.z * 0.38
	pose.weapon_deg = pose.near_weapon_deg
	pose[&"fit_standing_knees"] = false
	return pose


static func _frame(phase: float) -> Array:
	for index in range(1, FLIGHT.size()):
		var finish: Array = FLIGHT[index]
		if phase > float(finish[0]):
			continue
		var start: Array = FLIGHT[index - 1]
		var weight := smoothstep(start[0], finish[0], phase)
		return [phase, start[1].lerp(finish[1], weight), start[2].lerp(finish[2], weight),
			start[3].lerp(finish[3], weight), start[4].lerp(finish[4], weight)]
	return FLIGHT.back()


static func _key(side: StringName, field: String) -> StringName:
	return StringName("%s_%s" % [side, field])

extends RefCounted
## The controller supplies lift; these right-facing keys describe the body silhouette.

const ART := preload("res://actors/ember_guard/guard_art.gd")
# Phase, pelvis offset/turn, torso turn, two legs, and forearm response.
# Legs hold thigh angle, knee flexion from full extension, and boot pitch.
const FLIGHT := [
	[0.00, Vector4(-1.6, 5.9, -2.0, 8.0), Vector3(76.0, 37.0, 0.0), Vector3(68.0, 33.0, 0.0), Vector3(-3.8, 3.0, 2.0)],
	[0.06, Vector4(0.8, -3.2, 0.0, 2.8), Vector3(72.0, 14.0, 3.0), Vector3(79.0, 8.0, 10.0), Vector3(-1.0, -3.4, -5.2)],
	[0.23, Vector4(1.8, -2.1, 1.7, 1.5), Vector3(44.0, 50.0, -5.0), Vector3(96.0, 25.0, 9.0), Vector3(4.2, -9.2, -11.0)],
	[0.50, Vector4(2.0, -0.4, 2.8, -1.8), Vector3(31.0, 62.0, -8.0), Vector3(99.0, 46.0, 15.0), Vector3(4.8, -8.3, -10.0)],
	[0.70, Vector4(1.4, 0.7, 1.4, 1.0), Vector3(45.0, 49.0, -5.0), Vector3(97.0, 37.0, 8.0), Vector3(3.5, -6.2, -6.8)],
	[0.88, Vector4(0.6, -1.6, -0.8, 3.8), Vector3(70.0, 27.0, 0.0), Vector3(86.0, 24.0, 2.0), Vector3(1.7, -3.3, -2.0)],
	[1.00, Vector4(0.0, -0.8, -0.7, 4.2), Vector3(77.0, 24.0, 0.0), Vector3(73.0, 23.0, 0.0), Vector3(0.0, -1.4, 0.0)],
]
# A short downward kick in the air and a tighter knee tuck distinguish the
# second impulse. Match the normal jump's landing without a grounded crouch.
const SECOND_FLIGHT := [
	[0.00, Vector4.ZERO, Vector3(51.0, 28.0, 4.0), Vector3(98.0, 58.0, 20.0), Vector3.ZERO],
	[0.14, Vector4(-1.2, -2.8, -1.8, -4.0), Vector3(51.0, 28.0, 4.0), Vector3(98.0, 58.0, 20.0), Vector3(-2.0, 3.0, 4.0)],
	[0.35, Vector4(1.2, -0.2, 3.1, 7.0), Vector3(21.0, 79.0, -11.0), Vector3(89.0, 37.0, 11.0), Vector3(5.0, -10.5, -14.0)],
	[0.50, Vector4(2.4, 0.9, 4.0, 4.0), Vector3(17.0, 83.0, -9.0), Vector3(95.0, 38.0, 12.0), Vector3(4.2, -8.0, -9.0)],
	[0.70, FLIGHT[4][1], Vector3(28.0, 68.0, -5.0), Vector3(93.0, 29.0, 8.0), FLIGHT[4][4]],
	[0.82, FLIGHT[5][1], Vector3(33.0, 68.0, -3.0), Vector3(84.0, 18.0, 3.0), FLIGHT[5][4]],
	FLIGHT[6],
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
	_blend_body(target, source, weight)
	target[&"support"] = &"both"
	return target


static func _blend_body(target: Dictionary, source: Dictionary, weight: float) -> void:
	for key: StringName in [&"pelvis", &"near_grip", &"far_grip"]:
		target[key] = (source[key] as Vector2).lerp(target[key], weight)
	for key: StringName in [&"pelvis_deg", &"torso_deg", &"neck_deg", &"head_deg", &"scarf_tail_deg",
			&"near_hand_deg", &"far_hand_deg", &"near_weapon_deg", &"far_weapon_deg"]:
		target[key] = rad_to_deg(lerp_angle(deg_to_rad(source.get(key, target[key])), deg_to_rad(target[key]), weight))
	for side: StringName in SIDES:
		var alignment := _key(side, "wrist_alignment")
		target[alignment] = lerpf(source.get(alignment, 0.0), target.get(alignment, 0.0), weight)


static func airborne(base: Dictionary, takeoff: Dictionary, phase: float, travel: float, second := false) -> Dictionary:
	var frame := _frame(phase, SECOND_FLIGHT if second else FLIGHT)
	var pose := _body(base, frame[1], frame[4], travel)
	var departure := smoothstep(0.0, 0.14 if second else 0.087, phase)
	if second and departure < 1.0:
		_blend_body(pose, takeoff, departure)
	var touchdown := smoothstep(0.79, 1.0, phase)
	var stride := travel * smoothstep(0.11, 0.35, phase) * (1.0 - smoothstep(0.61, 0.90, phase))
	for index in SIDES.size():
		var side := SIDES[index]
		var sole := _key(side, "sole")
		var step: Vector3 = frame[index + 2]
		step += (Vector3(-6.5, 4.0, -2.0) if index == 0 else Vector3(4.0, 2.0, 2.0)) * stride
		var initial_pitch: float = takeoff[_key(side, "foot_deg")] if second else 0.0
		var pitch := lerpf(initial_pitch, step.z, departure) * (1.0 - touchdown)
		var airborne_sole := _flight_sole(base, pose, side, step, pitch)
		var initial: Vector2 = takeoff[sole]
		var destination: Vector2 = base[sole]
		pose[sole] = initial.lerp(airborne_sole, departure).lerp(destination, touchdown)
		var start_floor: float = takeoff.get(_key(side, "floor_y"), initial.y)
		var end_floor: float = base.get(_key(side, "floor_y"), destination.y)
		pose[_key(side, "floor_y")] = lerpf(start_floor, end_floor, touchdown)
		pose[_key(side, "planted")] = false
		pose[_key(side, "foot_deg")] = pitch
		pose[_key(side, "leg_bend")] = -1.0
	pose[&"support"] = &"air"
	return pose


static func _flight_sole(base: Dictionary, pose: Dictionary, side: StringName, leg: Vector3, pitch: float) -> Vector2:
	# Project the authored leg to an ankle at the shared chain's exact length.
	# Convert it to the existing sole target so the rig can fit the same mesh and draw order.
	var registrations := ART.PROFILE_PARTS if bool(base.get(&"profile", false)) else ART.PARTS
	var pelvis: Dictionary = registrations.get(&"pelvis", ART.PARTS[&"pelvis"])
	var hip_mark: Vector2 = pelvis.sockets_px[_key(side, "hip")]
	var hip_offset := (hip_mark - (pelvis.pivot_px as Vector2)) * float(pelvis.units_per_px)
	var hip := (pose.pelvis as Vector2) + hip_offset.rotated(deg_to_rad(pose.pelvis_deg))
	var lengths := EmberGuard.LEG * float(base.get(&"leg_scale", 1.0))
	var ankle := hip + Vector2.from_angle(deg_to_rad(leg.x)) * lengths.x \
		+ Vector2.from_angle(deg_to_rad(leg.x + leg.y)) * lengths.y
	var module := _key(side, "lower_leg")
	var boot: Dictionary = registrations.get(module, ART.PARTS[module])
	var radians := deg_to_rad(pitch)
	var pivot: Vector2 = boot.end_px
	var support := -INF
	for vertex: Vector2 in boot.sole_outline_px:
		support = maxf(support, (vertex - pivot).rotated(radians).y)
	var center := ((boot.sole_px as Vector2) - pivot).rotated(radians).x
	return ankle + Vector2(center, support) * float(boot.units_per_px)


static func landing(base: Dictionary, phase: float, travel: float) -> Dictionary:
	var contact: Array = FLIGHT.back()
	var settle := 1.0 - smoothstep(0.46, 1.0, phase)
	var cushion := smoothstep(0.0, 0.28, phase) * settle
	var body := (contact[1] as Vector4) * settle + Vector4(-0.7, 7.4, -2.1, 5.2) * cushion
	var hands := (contact[4] as Vector3) * settle + Vector3(-1.7, 2.5, 5.0) * cushion
	var pose := _body(base, body, hands, travel * settle)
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
	pose.torso_deg += body.w * lerpf(0.45, 1.0, travel) + 4.1 * travel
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


static func _frame(phase: float, frames: Array) -> Array:
	for index in range(1, frames.size()):
		var finish: Array = frames[index]
		if phase > float(finish[0]):
			continue
		var start: Array = frames[index - 1]
		var weight := smoothstep(start[0], finish[0], phase)
		return [phase, start[1].lerp(finish[1], weight), start[2].lerp(finish[2], weight),
			start[3].lerp(finish[3], weight), start[4].lerp(finish[4], weight)]
	return frames.back()


static func _key(side: StringName, field: String) -> StringName:
	return StringName("%s_%s" % [side, field])

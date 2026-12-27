extends RefCounted
## The same yaw drives the body turn, the projection of the two grip points,
## the hot edge of the axe and its sweep across the ground plane.

const Sweep := preload("res://game/blade_sweep.gd")
const WINDUP := 0.50
const PASS_TIME := 0.70
const PIVOT := 0.24
const REST := 1.25
const COOLDOWN := 7.0
const SPEED := 2.05
const REACH := 168.0
const DEPTH := 0.32
# Finish the last turn with the axe behind the shoulders. The pivot
# can now change facing without snapping the blade across the screen.
const START_ANGLE := -0.64
const TURN := (1.75 * TAU - START_ANGLE) / PASS_TIME
const EMBER := Color("ff601b")
const GOLD := Color("ffcf59")


static func yaw(time: float) -> float:
	return clampf(time, 0.0, PASS_TIME) * TURN + START_ANGLE


static func pose(base: Dictionary, time: float, second: bool, moving: bool) -> void:
	var load := 1.0 if second else smoothstep(-WINDUP, -0.20, time)
	var release := 1.0 if second else smoothstep(-0.17, 0.0, time)
	var settle := smoothstep(PASS_TIME + 0.06, PASS_TIME + REST, time)
	var weight := load * (1.0 - settle)
	var angle := yaw(time)
	if second and time < 0:
		angle = lerpf(-PI * 0.5, START_ANGLE, smoothstep(-PIVOT, 0, time))
	if time >= PASS_TIME:
		angle = lerpf(-PI * 0.5, 0.32, smoothstep(PASS_TIME, PASS_TIME + 0.28, time))
	var depth := sin(angle)
	var side := absf(cos(angle))
	var sweep := Vector2(side, DEPTH * depth)
	var brake := sin(PI * smoothstep(PASS_TIME, PASS_TIME + REST, time))
	if second and time < 0:
		brake = 0.40 * sin(PI * smoothstep(-PIVOT, 0, time))
	# Coil low with the axe across the rear shoulder. Plant on the outside
	# hoof before the next pass, then lift the torso back to guard.
	base.name = "Whirlwind"
	var crouch := 9.0 - 4.0 * release + 2.5 * depth + 5.0 * brake
	if moving:
		# The stride already drives hip height and both hoof contacts.
		crouch *= 0.25
	base.pelvis += Vector2(-8.0 + 9.0 * release, crouch) * weight
	base.pelvis_deg = lerpf(base.pelvis_deg, -7.0 + 12.0 * release * depth, weight)
	base.torso_deg = lerpf(base.torso_deg, lerpf(-17, 5 + 10 * side + 8 * brake, release), weight)
	base.neck_deg = lerpf(base.neck_deg, 6.0 * depth, weight)
	base.head_deg = lerpf(base.head_deg, lerpf(-12, 6 + 8 * depth + 9 * brake, release), weight)
	var hilt := Vector2(4.0 + 40.0 * side, -17.0 + 12.0 * depth + 16.0 * brake)
	var ready := Vector2(-21, -32).lerp(hilt, release)
	base.two_hand_hilt = base.two_hand_hilt.lerp(ready, weight)
	base.two_hand_deg = lerpf(base.two_hand_deg, lerpf(-188, rad_to_deg(sweep.angle()) + 10 * brake, release), weight)
	base.two_hand_projection = lerpf(1.0, sweep.length(), release * weight)
	base.two_hand_behind = depth < -0.84
	if not moving:
		var rock := sin(angle * 2.0) * weight * release
		base.near_foot_deg += rock * 6.0
		base.far_foot_deg -= rock * 6.0


static func reach_vector(angle: float, direction: int) -> Vector2:
	return Vector2(cos(angle) * direction, sin(angle) * DEPTH) * REACH


static func contact(start: Vector2, finish: Vector2, target: Vector2, time: float, step: float, direction: int) -> bool:
	# Include the haft and the area crossed since the previous simulation tick.
	var before := PackedVector2Array([start, start + reach_vector(yaw(time - step), direction)])
	var after := PackedVector2Array([finish, finish + reach_vector(yaw(time), direction)])
	return Sweep.circle_intersects(target, 22.0, before, after)


static func draw(canvas: Node2D, floor_point: Vector2, time: float, direction: int, axis: Vector2,
		second: bool, charging: bool, blade: Vector2) -> void:
	var angle := yaw(time)
	if time < 0.0:
		var t := 1.0 + time / (PIVOT if second else WINDUP)
		var ring := PackedVector2Array()
		for i in 49:
			ring.append(floor_point + reach_vector(TAU * i / 48, direction))
		canvas.draw_polyline(ring, Color(0.45, 0.07, 0.02, 0.50), 6.0, true)
		canvas.draw_polyline(ring.slice(0, 2 + int(47 * t)), GOLD, 2.0, true)
		if charging:
			var lane := axis * GuardWalkableArea.GROUND_PROJECTION
			for i in 3:
				var at := floor_point + lane * (REACH + i * 40 + 22 * t)
				canvas.draw_polyline(PackedVector2Array([at - Vector2(0, 9), at + lane * 25,
					at + Vector2(0, 9)]), GOLD, 3.0, true)
		return
	var fade := 1.0 - smoothstep(PASS_TIME, PASS_TIME + 0.14, time)
	if fade <= 0.0:
		return
	# Three tapered, concentric cuts follow the edge. Fade the far half
	# behind the breastplate and keep the leading spark on the real axe.
	var span := minf(4.6, time * TURN)
	var center := floor_point - Vector2(0, 142)
	var correction := blade - center - reach_vector(angle, direction)
	for i in 32:
		var u := i / 32.0
		var a := angle - u * span
		var b := a - span / 32.0
		var cover := smoothstep(-0.93, -0.30, sin(a))
		var alpha := fade * cover * (1.0 - u)
		var p := reach_vector(a, direction)
		var q := reach_vector(b, direction)
		var start := center + p + correction * pow(1.0 - u, 3)
		var end := center + q + correction * pow(1.0 - (i + 1) / 32.0, 3)
		canvas.draw_line(start, end, Color(EMBER, 0.46 * alpha), 18.0 * (1.0 - u), true)
		canvas.draw_line(start, end, Color(GOLD, alpha), 5.0 * (1.0 - u), true)
		canvas.draw_line(start + p * 0.09, end + q * 0.09, Color(EMBER, alpha), 2.0, true)

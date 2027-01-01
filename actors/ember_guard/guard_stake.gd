extends Node2D
## Stake the fallen with the near hand, or brace with the far hand
## so the near hand can drive the point through a knight's armour.
const Kneel := preload("res://actors/ember_guard/guard_loot.gd")
const CONTACT := 0.48
const DURATION := 0.85
const LENGTH := 39.0
const BLOWS := [0.62, 0.98, 1.34, 1.79]
const HAMMER_TIME := 2.24
const HAMMER := preload("res://actors/ember_guard/art/props/stake-hammer.png")
const STAKE := preload("res://actors/ember_guard/art/props/oak-stake.png")
var _hammer: Sprite2D
var _tip := LENGTH


static func head_offset(hits: float) -> Vector2:
	return Vector2(0, -56.0 + 5.0 * hits)


static func sample(base: Dictionary, time: float, heart: Vector2) -> Dictionary:
	if base.get(&"stake_hammer", false):
		return _hammer_pose(base, time, heart)
	# Use the chest-opening footwork. Plant the forward boot before the
	# back knee comes down and keep that knee planted through the thrust.
	var pose := Kneel.sample(base, time * Kneel.DURATION / DURATION, &"")
	var raise := smoothstep(0.05, 0.34, time)
	var drive := smoothstep(0.36, CONTACT, time)
	var pull := smoothstep(0.56, 0.69, time)
	var recover := smoothstep(0.67, DURATION, time)
	var weight := raise * (1.0 - recover)
	var press := drive * (1.0 - pull)
	pose.hands_free = true
	pose.stake_time = time
	pose.stake_target = heart
	pose.near_empty_style = &"weapon_grip" if time > 0.045 and time < 0.78 else &"closed"
	pose.far_empty_style = &"support"
	pose.torso_deg = lerpf(base.torso_deg, 10.0 + 34.0 * press, weight)
	pose.head_deg = lerpf(base.head_deg, 21.0 + 16.0 * press, weight)
	pose.neck_deg = lerpf(base.neck_deg, 9.0 + 14.0 * press, weight)
	pose.pelvis += Vector2(4, 2) * press
	pose.expression = &"effort" if time > 0.20 and time < 0.64 else &"neutral"
	pose.far_grip = base.far_grip.lerp(Vector2(37, -42), weight)
	pose.far_hand_deg = lerpf(base.far_hand_deg, 65.0, weight)
	var raised := Vector2(52, -113)
	var punch := heart + Vector2(-7, -28)
	var hand := raised.lerp(punch, drive).lerp(Vector2(34, -76), pull)
	pose.near_grip = base.near_grip.lerp(hand, weight)
	pose.near_arm_bend = 1.0
	pose.near_hand_deg = lerpf(base.near_hand_deg, -32.0 + 63.0 * drive, weight)
	pose.near_wrist_alignment = 0.0
	return pose


func fit(rig: Node2D, pose: Dictionary) -> void:
	var time: float = pose.get(&"stake_time", -1.0)
	var exposed := roundf(pose.get(&"stake_tip", LENGTH))
	if exposed != _tip:
		_tip = exposed
		queue_redraw()
	if pose.has(&"hammer_angle"):
		_fit_hammer(rig, pose, time)
		return
	if _hammer != null:
		_hammer.hide()
	visible = time > 0.045 and time < 0.78
	if not visible:
		return
	var palm: Vector2 = rig.to_local(rig.get_grip_point(&"near").global_position)
	var target: Vector2 = pose.stake_target
	var aim := palm.direction_to(target)
	var planted := smoothstep(0.37, CONTACT, time) * (1.0 - smoothstep(0.56, 0.68, time))
	# Hide the point in the torso at contact, keeping the butt at the palm.
	var reach := lerpf(LENGTH, palm.distance_to(target), planted)
	global_transform = rig.global_transform * Transform2D(aim.angle() - PI / 2.0, palm).scaled_local(Vector2(1, reach / LENGTH))
	modulate.a = smoothstep(0.045, 0.11, time) * (1.0 - smoothstep(0.70, 0.78, time))


static func _hammer_pose(base: Dictionary, time: float, heart: Vector2) -> Dictionary:
	# Freeze the chest-opening animation on one knee until the fourth hit.
	var kneel_time := minf(time, 0.60) + maxf(0.0, time - (HAMMER_TIME - 0.64))
	var pose := Kneel.sample(base, kneel_time, &"")
	var ready := smoothstep(0.04, 0.40, time) * (1.0 - smoothstep(1.92, HAMMER_TIME, time))
	var pressure := 0.0
	var depth := 0.0
	for hit: float in BLOWS:
		pressure += smoothstep(hit - 0.14, hit, time) * (1.0 - smoothstep(hit + 0.04, hit + 0.20, time))
		depth += smoothstep(hit - 0.02, hit + 0.045, time)
	var cap := heart + head_offset(depth)
	var windup := Vector2(-3, -109) - Vector2(5, 12) * smoothstep(1.43, 1.63, time)
	# Recoil on the last blow only lifts the tool a handspan before stowing.
	pressure = maxf(pressure, 0.78 * smoothstep(BLOWS[-1] - 0.08, BLOWS[-1], time))
	pose.hands_free = true
	pose.stake_time = time
	pose.stake_tip = heart.y - cap.y - 19.0
	pose.near_empty_style = &"weapon_grip"
	pose.far_empty_style = &"weapon_grip"
	pose.near_arm_bend = 1.0
	# Brace the far elbow outside the stake so the upper sleeve stays
	# visible above the breastplate throughout the downward stroke.
	pose.far_arm_bend = -1.0
	pose.near_wrist_alignment = 0.0
	pose.far_wrist_alignment = 0.0
	pose.torso_deg = lerpf(base.torso_deg, 14.0 + 15.0 * pressure, ready)
	pose.head_deg = lerpf(base.head_deg, 23.0 + 12.0 * pressure, ready)
	pose.neck_deg = lerpf(base.neck_deg, 10.0 + 7.0 * pressure, ready)
	pose.pelvis += Vector2(2, 1.5) * pressure
	pose.expression = &"effort" if ready > 0.5 else &"neutral"
	pose.hammer_angle = lerpf(-0.13, PI / 2.0, pressure)
	pose.near_grip = base.near_grip.lerp(windup.lerp(cap - Vector2(31, 12), pressure), ready)
	pose.near_hand_deg = lerpf(base.near_hand_deg, -34.0 + 65.0 * pressure, ready)
	pose.far_grip = base.far_grip.lerp(cap + Vector2(0, 19), ready)
	pose.far_hand_deg = lerpf(base.far_hand_deg, 54.0, ready)
	return pose


func _fit_hammer(rig: Node2D, pose: Dictionary, time: float) -> void:
	visible = time > 0.045 and time < 2.08
	if not visible:
		if _hammer != null:
			_hammer.hide()
		return
	if _hammer == null:
		_hammer = Sprite2D.new()
		_hammer.texture = HAMMER
		_hammer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_hammer.offset = Vector2(0, -0.25 * HAMMER.get_height())
		rig.get_part(&"near_hand").add_child(_hammer)
	_hammer.show()
	var palm := rig.to_local(rig.get_grip_point(&"near").global_position)
	var offhand := rig.to_local(rig.get_grip_point(&"far").global_position)
	global_transform = rig.global_transform * Transform2D(0.0, offhand)
	var scale_factor := 56.0 / HAMMER.get_height()
	_hammer.global_transform = rig.global_transform * Transform2D(pose.hammer_angle, palm).scaled_local(Vector2.ONE * scale_factor)
	modulate.a = smoothstep(0.045, 0.15, time) * (1.0 - smoothstep(1.90, 2.08, time))
	_hammer.modulate.a = modulate.a


func _draw() -> void:
	# Clip the buried tip without scaling the wood grain or moving the grip.
	var above := 19.0
	var exposed := above + _tip
	var full := STAKE.get_size()
	var width := (above + LENGTH) * full.aspect() * 1.12
	var source := Rect2(0, 0, full.x, full.y * exposed / (above + LENGTH))
	draw_texture_rect_region(STAKE, Rect2(-0.5 * width, -above, width, exposed), source)

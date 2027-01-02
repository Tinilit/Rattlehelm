extends Node2D
## Stake the fallen with the near hand, or brace with the far hand
## so the near hand can drive the point through a knight's armour.
const Kneel := preload("res://actors/ember_guard/guard_loot.gd")
const CONTACT := 0.48
const DURATION := 0.85
const LENGTH := 39.0
const BLOWS := [0.79, 1.23, 1.68, 2.26]
const CONTACTS := [&"hammer_1", &"hammer_2", &"hammer_3", &"hammer_finish"]
const HAMMER_TIME := 2.82
const HAMMER_SIZE := 50.0
const HAMMER_FACE := Vector2(12.2, -25.0)
const STRIKE_ANGLE := 1.47
const CAP_HEIGHT := 18.0
const FINAL_EXPOSED := 38.0
const HAMMER := preload("res://actors/ember_guard/art/props/stake-hammer.png")
const STAKE := preload("res://actors/ember_guard/art/props/oak-stake.png")
var _hammer: Sprite2D
var _tip := LENGTH


static func head_offset(hits: float) -> Vector2:
	return Vector2(0, -FINAL_EXPOSED - 4.0 * (BLOWS.size() - hits))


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
	# Step, plant the knee, set the point, then swing. The two hands have
	# separate timing so lifting the hammer never lifts the stake.
	var stand := HAMMER_TIME - 0.39
	var pose := Kneel.sample(base, minf(time, 0.54) + 0.70 * smoothstep(stand - 0.11, HAMMER_TIME, time), &"")
	var recover := smoothstep(stand, HAMMER_TIME, time)
	var kneel := smoothstep(0.04, 0.42, time) * (1.0 - recover)
	var set_point := smoothstep(0.14, 0.49, time)
	var wind := smoothstep(0.27, 0.63, time) * (1.0 - smoothstep(stand - 0.09, stand + 0.15, time))
	var load := 0.0
	var contact := 0.0
	var depth := 0.0
	var lean := 0.0
	for i in BLOWS.size():
		var hit: float = BLOWS[i]
		var last := i == BLOWS.size() - 1
		var down := 0.19 if last else 0.155
		var t := clampf(1.0 + (time - hit) / down, 0.0, 1.0)
		var lift := smoothstep(hit + 0.043, hit + (0.24 if last else 0.228), time)
		# Gravity accelerates the head into the cap, followed by a short
		# planted contact and a slower rebound led by the elbow.
		load += t * t * (1.0 - lift * (0.78 if last else 1.0))
		contact += t * t * t * (1.0 - lift * (0.68 if last else 1.0))
		lean += smoothstep(hit - down - 0.05, hit + 0.035, time) * (1.0 - lift)
		depth += smoothstep(hit, hit + 0.043, time)
	var finish := smoothstep(BLOWS[2] + 0.08, BLOWS[3] - 0.21, time)
	var cap := heart + head_offset(depth)
	var plant := set_point * (1.0 - smoothstep(stand - 0.02, stand + 0.16, time))
	var brace := cap + Vector2(0, CAP_HEIGHT)
	pose.hands_free = true
	pose.stake_time = time
	pose.stake_tip = heart.y - brace.y
	pose.stake_brace = brace
	pose.stake_weight = plant
	pose.near_empty_style = &"weapon_grip"
	pose.far_empty_style = &"weapon_grip"
	# Reach out before lifting the elbow. Reverse the bend only when
	# the arm is extended, including on the way back to the idle pose.
	var raised := smoothstep(0.0, 0.32, time) * (1.0 - recover)
	pose.near_arm_bend = -1.0 if raised >= 0.68 else 1.0
	pose.far_arm_bend = 1.0
	pose.near_shoulder_shift = -2.0 * lean
	pose.far_shoulder_shift = plant * (1.0 + depth)
	pose.near_wrist_alignment = 1.0 - smoothstep(0.7, 1.0, raised)
	pose.far_wrist_alignment = 1.0 - smoothstep(0.5, 1.0, plant)
	pose.torso_deg = lerpf(base.torso_deg, 13.0 + 8.0 * lean + 1.5 * depth, kneel)
	pose.head_deg = lerpf(base.head_deg, 21.0 + 5.0 * lean, kneel)
	pose.neck_deg = lerpf(base.neck_deg, 7.0 + 4.0 * lean, kneel)
	pose.pelvis += Vector2(1.5, 1.1) * lean
	pose.expression = &"effort" if kneel > 0.5 else &"neutral"
	# Lay out the swing from the striking face back to the palm. Raise
	# the elbow in front of the shoulder and follow through at the wrist.
	var carried := Vector2(41, -58)
	var lifted := Vector2(48, -79 + depth * 2.0 - 12.0 * finish)
	var strike := cap - HAMMER_FACE.rotated(STRIKE_ANGLE)
	var palm := carried.lerp(lifted, wind).lerp(strike, load)
	palm += Vector2(3.0 * sin(PI * load), 0.0)
	pose.hammer_angle = lerpf(lerpf(1.1, 0.42 - 0.15 * finish, wind), STRIKE_ANGLE, contact)
	var arc := smoothstep(0.0, 0.68, raised) * (1.0 - smoothstep(0.68, 1.0, raised))
	pose.near_grip = base.near_grip.lerp(palm, raised) + Vector2(13, 6) * arc
	pose.far_grip = base.far_grip.lerp(brace, plant) - Vector2(0, 9.0 * sin(PI * set_point))
	pose.far_hand_deg = lerpf(base.far_hand_deg, 4.0 + depth * 4.0, plant)
	return pose


func _fit_hammer(rig: Node2D, pose: Dictionary, time: float) -> void:
	visible = time > 0.10 and time < 2.57
	if not visible:
		if _hammer != null:
			_hammer.hide()
		return
	if _hammer == null:
		_hammer = Sprite2D.new()
		_hammer.texture = HAMMER
		_hammer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_hammer.offset = Vector2(0, -0.19 * HAMMER.get_height())
		rig.get_part(&"near_hand").add_child(_hammer)
	_hammer.show()
	var offhand := rig.to_local(rig.get_grip_point(&"far").global_position)
	global_transform = rig.global_transform * Transform2D(0.0, offhand.lerp(pose.stake_brace, pose.stake_weight))
	var scale_factor := HAMMER_SIZE / HAMMER.get_height()
	var grip: Transform2D = rig.get_grip_point(&"near").global_transform
	_hammer.global_transform = grip * Transform2D(PI / 2.0, Vector2.ZERO).scaled_local(Vector2.ONE * scale_factor)
	# After the fourth blow the embedded wood belongs to the victim.
	modulate.a = smoothstep(0.10, 0.21, time) * (1.0 - smoothstep(2.32, 2.38, time))
	_hammer.modulate.a = smoothstep(0.25, 0.37, time) * (1.0 - smoothstep(2.39, 2.53, time))


func _draw() -> void:
	# Clip the buried tip without scaling the wood grain or moving the grip.
	draw_shaft(self, _tip)


static func draw_shaft(canvas: CanvasItem, tip: float) -> void:
	var above := CAP_HEIGHT
	var exposed := above + tip
	var full := STAKE.get_size()
	var width := (above + LENGTH) * full.aspect() * 1.12
	var source := Rect2(0, 0, full.x, full.y * exposed / (above + LENGTH))
	canvas.draw_texture_rect_region(STAKE, Rect2(-0.5 * width, -above, width, exposed), source)

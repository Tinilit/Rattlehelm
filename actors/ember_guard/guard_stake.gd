extends Node2D
## An execution prop attached between the near palm and its fingers.
const Kneel := preload("res://actors/ember_guard/guard_loot.gd")
const CONTACT := 0.48
const DURATION := 0.85
const LENGTH := 39.0


static func sample(base: Dictionary, time: float, heart: Vector2) -> Dictionary:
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


func _draw() -> void:
	var outline := PackedVector2Array([Vector2(-5,-17), Vector2(-3,-19), Vector2(4,-18),
		Vector2(5,-15), Vector2(4,21), Vector2(0,LENGTH), Vector2(-4,24), Vector2(-5,-17)])
	draw_colored_polygon(outline, Color("945029"))
	draw_colored_polygon(PackedVector2Array([Vector2(-4,-16), Vector2(1,-17), Vector2(0,23), Vector2(-4,25)]), Color("df9849"))
	draw_colored_polygon(PackedVector2Array([Vector2(-4,23), Vector2(0,19), Vector2(4,22), Vector2(0,LENGTH)]), Color("ffdd8b"))
	draw_colored_polygon(PackedVector2Array([Vector2(0,19), Vector2(4,22), Vector2(0,LENGTH)]), Color("b06831"))
	draw_line(Vector2(-2,11), Vector2(-2,18), Color("fff191"), 1, true)
	draw_line(Vector2(2,6), Vector2(2,20), Color("572311"), 1, true)
	draw_polyline(outline, Color("26120e"), 2.0, true)
	for y in [-14, 10]:
		draw_rect(Rect2(-6,y,12,5), Color("251314"))
		draw_rect(Rect2(-5,y+1,10,3), Color("b76828"))
		draw_rect(Rect2(-4,y+1,5,2), Color("ffcf65"))

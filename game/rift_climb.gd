extends RefCounted
## A shambler catches the edge with its free hand, pulls its chest over
## the stones, then swings one knee over and pushes off the trailing foot.
## Animation is relative to the lip. The AI origin stays on the landing.
const DURATION := 1.34
const DARK := Color("705c85")
const POINTS := [&"near_grip", &"far_grip", &"near_sole", &"far_sole"]
const TURNS := [&"near_weapon_deg", &"far_hand_deg", &"near_foot_deg", &"far_foot_deg"]
# Seconds, hips (x, y, tilt), chest and head, sword fist, free hand, trailing
# and leading soles. The last four columns carry their own angles in degrees.
const KEYS := [
	[0.00, Vector3(-56, 165, -7), Vector2(7, 35), Vector3(-64, 96, 28), Vector3(-24, 55, -70), Vector3(-77, 226, 27), Vector3(-57, 213, 24)],
	[0.15, Vector3(-42, 87, -7), Vector2(12, 45), Vector3(-61, 64, 22), Vector3(-6, -27, -57), Vector3(-73, 147, 26), Vector3(-42, 136, 22)],
	[0.25, Vector3(-40, 81, -4), Vector2(14, 27), Vector3(-51, 31, 18), Vector3(18, -10, 8), Vector3(-63, 130, 32), Vector3(-36, 116, 17)],
	[0.38, Vector3(-34, 54, 1), Vector2(17, 0), Vector3(-12, -13, 3), Vector3(19, -7, 20), Vector3(-58, 108, 30), Vector3(-22, 98, 14)],
	[0.48, Vector3(-29, 41, 4), Vector2(23, 7), Vector3(5, -6, -6), Vector3(20, -7, 21), Vector3(-59, 93, 38), Vector3(-19, 89, 14)],
	[0.60, Vector3(-23, 19, 12), Vector2(33, 23), Vector3(6, -6, -6), Vector3(36, -16, 3), Vector3(-55, 64, 47), Vector3(-17, 46, 33)],
	[0.70, Vector3(-13, 4, 14), Vector2(49, 38), Vector3(7, -6, -8), Vector3(56, -8, 26), Vector3(-52, 47, 51), Vector3(17, -8, 6)],
	[0.82, Vector3(0, -17, 12), Vector2(57, 44), Vector3(23, -18, -10), Vector3(65, -7, 26), Vector3(-42, 26, 47), Vector3(46, -4, -3)],
	[0.94, Vector3(16, -24, 7), Vector2(56, 33), Vector3(46, -28, -16), Vector3(72, -7, 23), Vector3(-29, 11, 38), Vector3(60, -2, 0)],
	[1.04, Vector3(29, -34, 3), Vector2(46, 23), Vector3(68, -40, -22), Vector3(90, -16, 24), Vector3(-4, -13, 21), Vector3(65, -2, 0)],
	[1.14, Vector3(43, -34, -4), Vector2(40, 14), Vector3(79, -50, -29), Vector3(108, -36, 18), Vector3(26, 0, 0), Vector3(67, -2, 0)],
	[1.24, Vector3(46, -45, -1), Vector2(31, 8), Vector3(80, -68, -36), Vector3(124, -64, 16), Vector3(28, 0, 0), Vector3(68, -2, 0)],
]

var _rig: EmberGuard
var _paint: Node2D
var _shadow: Node2D
var _item: Sprite2D
var _base: Dictionary
var _shade: Color
var _item_color: Color
var _shadow_color: Color
var _clip: CanvasItem.ClipChildrenMode
var _edge: Vector2
var _strips: Array[Rect2] = []
var _time := 0.0


func start(rig: EmberGuard, lip: Vector2, landing: Vector2, rows: Array[Rect2]) -> void:
	finish()
	_time = 0.0
	_rig = rig
	rig.set_facing(1 if landing.x > lip.x else -1)
	_paint = rig.get_node(^"PaintedParts")
	_shadow = rig.get_node(^"GroundShadow")
	_item = rig.get_part(&"near_item")
	_shade = _paint.modulate
	_shadow_color = _shadow.modulate
	_item_color = _item.self_modulate
	_base = rig._pose.duplicate()
	_clip = rig.clip_children
	var local := rig.transform.affine_inverse()
	_edge = local * lip
	# A lower adjoining tile can expose a hanging shin. Never let a foot
	# show through the solid landing or the front bank of a narrow row.
	var shaft := Rect2(_edge + Vector2(-150, 1), Vector2(150, 47))
	for row in rows:
		var strip := shaft.intersection(local * row)
		if strip.has_area():
			_strips.append(strip)
	rig.draw.connect(_draw_mask)
	rig.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	rig.queue_redraw()
	_present()


func _draw_mask() -> void:
	_rig.draw_rect(Rect2(-320, -320, 640, 321 + _edge.y), Color.WHITE)
	for strip in _strips:
		var top := Color(1, 1, 1, 1.0 - (strip.position.y - _edge.y) / 48.0)
		var bottom := Color(1, 1, 1, 1.0 - (strip.end.y - _edge.y) / 48.0)
		_rig.draw_polygon([strip.position, Vector2(strip.end.x, strip.position.y), strip.end,
			Vector2(strip.position.x, strip.end.y)], [top, top, bottom, bottom])


func advance(delta: float) -> bool:
	if not is_instance_valid(_rig):
		return true
	_time += delta
	if _time >= DURATION:
		finish()
		return true
	_present()
	return false


func _unclip() -> void:
	if _rig.draw.is_connected(_draw_mask):
		_rig.draw.disconnect(_draw_mask)
		_rig.clip_children = _clip
		_rig.queue_redraw()


func finish() -> void:
	if is_instance_valid(_rig):
		_unclip()
		_paint.modulate = _shade
		_shadow.modulate = _shadow_color
		_item.self_modulate = _item_color
		_rig.apply_motion_pose(_base)
	_strips.clear()
	_rig = null
	_paint = null
	_shadow = null
	_item = null


func _present() -> void:
	var index := 0
	while index < KEYS.size() - 2 and _time > KEYS[index + 1][0]:
		index += 1
	var a: Array = KEYS[index]
	var b: Array = KEYS[index + 1]
	var before: Array = KEYS[maxi(0, index - 1)]
	var after: Array = KEYS[mini(KEYS.size() - 1, index + 2)]
	var fraction := clampf(inverse_lerp(a[0], b[0], _time), 0.0, 1.0)
	var settle := smoothstep(1.10, DURATION, _time)
	var pose := _base.duplicate()
	var hips: Vector3 = a[1].cubic_interpolate(b[1], before[1], after[1], fraction)
	var turn: Vector2 = a[2].cubic_interpolate(b[2], before[2], after[2], fraction)
	# Keep both grips fixed on the stones until the far knee clears the rim.
	var origin := _edge.lerp(Vector2(-50, 0), smoothstep(0.74, 1.12, _time))
	pose.pelvis = (origin + Vector2(hips.x, hips.y)).lerp(_base.pelvis, settle)
	pose.pelvis_deg = lerpf(hips.z, _base.pelvis_deg, settle)
	pose.torso_deg = lerpf(turn.x, _base.torso_deg, settle)
	pose.head_deg = lerpf(turn.y, _base.head_deg, settle)
	pose.arm_follow = Vector2.ZERO
	pose.near_planted = _time > 1.14
	pose.far_planted = _time > 0.94
	for j in POINTS.size():
		var k := 3 + j
		var joint: Vector3 = a[k].cubic_interpolate(b[k], before[k], after[k], fraction)
		var point: StringName = POINTS[j]
		var angle: StringName = TURNS[j]
		pose[point] = (origin + Vector2(joint.x, joint.y)).lerp(_base[point], settle)
		pose[angle] = lerpf(joint.z, _base.get(angle, 0.0), settle)
	_rig.apply_motion_pose(pose)
	if _time > 1.02 and _rig.draw.is_connected(_draw_mask):
		_unclip()
	var light := smoothstep(0.11, 0.89, _time)
	_paint.modulate = _shade * DARK.lerp(Color.WHITE, light)
	_paint.modulate.a *= smoothstep(0.0, 0.15, _time)
	_item.self_modulate.a = _item_color.a * smoothstep(0.32, 0.49, _time)
	_shadow.modulate.a = _shadow_color.a * smoothstep(0.78, 1.20, _time)

extends Node2D
## Keep the actor's gameplay origin, facing and camera at the brink.
## Only the painted rig falls. The near bank clips it from the boots up.
const Poses := preload("res://actors/ember_guard/guard_reaction_poses.gd")
const DUST := preload("res://actors/ember_guard/art/shadow.tres")
const CHIPS := [Color("796983"), Color("51465c"), Color("94818c"), Color("605671")]

var _paint: Node2D
var _shadow: Node2D
var _shadow_visible: bool
var _base: Dictionary
var _t := 0.0
var _drift := 0.0
var _direction := 1.0
var _mask: Array[Rect2] = []


func start(actor: EmberGuard, gap: Rect2, rows: Array[Rect2]) -> void:
	_base = actor.motion_base_pose(true)
	_paint = actor.get_node(^"PaintedParts")
	_shadow = actor.get_node(^"GroundShadow")
	_shadow_visible = _shadow.visible
	_shadow.hide()
	var feet := actor.position
	var x := clampf(feet.x, gap.position.x + 43, gap.end.x - 43)
	_drift = (x - feet.x) / actor.transform.x.x
	_direction = signf(_drift) if absf(_drift) > 1 else 1.0
	# Clip each column against its own front edge. An elbow and a boot
	# can disappear at different depths beside a bend in the masonry.
	_mask.append(Rect2(-320, -340, 640, 340))
	var local := actor.transform.affine_inverse()
	var previous := gap
	for i in range(rows.find(gap), rows.size()):
		var row := rows[i]
		if row != gap and (previous.end.y != row.position.y or row.position.x >= previous.end.x or row.end.x <= previous.position.x):
			break
		_mask.append(local * row)
		previous = row
	actor.draw.connect(_draw_mask.bind(actor))
	actor.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	actor.queue_redraw()


func _draw_mask(actor: EmberGuard) -> void:
	for strip in _mask:
		actor.draw_rect(strip, Color.WHITE)


func present(actor: EmberGuard, time: float) -> void:
	_t = time
	var fall := clampf((time - 0.21) / 0.70, 0.0, 1.0)
	var plunge := fall * fall
	var drift := _drift * smoothstep(0.0, 0.55, time)
	var drop := 231.0 * plunge - 5.0 * sin(PI * smoothstep(0.0, 0.34, time))
	var shade := smoothstep(0.33, 0.89, time)
	var pose := Poses.plunge(_base, time)
	pose.plunge_frame = Transform2D(0.0, Vector2(drift, drop)).scaled_local(Vector2.ONE * (1.0 - 0.24 * plunge))
	actor.apply_motion_pose(pose)
	_paint.modulate = Color.WHITE.lerp(Color("140f27"), shade)
	_paint.modulate.a = 1.0 - smoothstep(0.77, 0.90, time)
	queue_redraw()


func finish(actor: EmberGuard) -> void:
	actor.draw.disconnect(_draw_mask.bind(actor))
	actor.clip_children = CanvasItem.CLIP_CHILDREN_DISABLED
	actor.queue_redraw()
	_paint.modulate = Color.WHITE
	_shadow.visible = _shadow_visible
	hide()
	queue_free()


func _draw() -> void:
	# Stagger the small stones, then let gravity overtake the rising dust.
	for i in 10:
		var age := (_t - (i % 5) * 0.046) * 0.62
		if age <= 0.0:
			continue
		var v := float(78 + (i * 37) % 94)
		var x := (i * 11 % 23 - 10 + (43 + i * 31 % 90) * age) * _direction
		var y := 685.0 * age * age - v * age
		var size := 1.7 + float(i * 7 % 4) * 0.82
		var centre := Vector2(x, y)
		var fade := 1.0 - smoothstep(0.23, 0.43, age)
		var tint: Color = CHIPS[i % CHIPS.size()] * Color(1, 1, 1, fade)
		draw_set_transform(centre, i + age * (12 + i), Vector2.ONE * size)
		draw_colored_polygon([Vector2(-1, 0), Vector2(-0.5, -1), Vector2(1, -0.4), Vector2(0.5, 0.8)], tint)
		draw_line(Vector2(-0.5, -1), Vector2(1, -0.4), tint.lightened(0.4), 0.35, true)
	draw_set_transform(Vector2.ZERO)
	for i in 6:
		var age := clampf((_t - i * 0.07) * 1.65, 0.0, 1.0)
		var radius := Vector2(11 + age * 18, 8 + age * 12)
		var centre := Vector2(_direction * (5 + 37 * age) + sin(i * 7.0) * 16.0, -10 - age * (18 + i * 4))
		draw_texture_rect(DUST, Rect2(centre - radius, radius * 2.0), false, Color(0.77, 0.69, 0.77, 0.16 * sin(age * PI)))

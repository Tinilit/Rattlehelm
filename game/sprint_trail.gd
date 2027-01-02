extends Node2D
## Freeze a few half-resolution poses in world space. Only the newest pose
## needs to render its equipment layers, and only once per sample.

const Feedback := preload("res://game/combat_feedback.gd")
const BLUR := preload("res://game/sprint_trail.gdshader")
const INTERVAL := 1.0 / 20.0
const COUNT := 4
const LIFE := INTERVAL * COUNT
const OPACITY := 0.62
const SIZE := Vector2i(208, 168)

class Paint extends Node2D:
	var layers: Array[Dictionary]

	func _draw() -> void:
		Feedback.paint_pose(self, layers, Color.WHITE)
		layers.clear()


class Echo extends Sprite2D:
	var left := 0.0
	var buffer := SubViewport.new()
	var paint := Paint.new()

	func _ready() -> void:
		hide()
		buffer.size = SIZE
		buffer.disable_3d = true
		buffer.transparent_bg = true
		buffer.gui_disable_input = true
		buffer.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(buffer)
		buffer.add_child(paint)
		texture = buffer.get_texture()
		texture_filter = TEXTURE_FILTER_LINEAR
		scale = Vector2(2, 2)
		material = ShaderMaterial.new()
		material.shader = BLUR

	func stamp(actor: EmberGuard, center: Vector2, travel: Vector2, duration: float) -> void:
		global_position = center
		scale = Vector2.ONE * 2.0 * actor.titan_scale
		var frame := Transform2D(0, -center).scaled(Vector2.ONE / scale)
		frame.origin += Vector2(SIZE) * 0.5
		paint.layers = Feedback.capture_pose(actor, frame)
		paint.queue_redraw()
		buffer.render_target_update_mode = SubViewport.UPDATE_ONCE
		material.set_shader_parameter(&"smear", travel * INTERVAL * 0.48 / (Vector2(SIZE) * 2.0))
		left = minf(LIFE, duration)
		self_modulate.a = OPACITY * left / LIFE
		move_to_front()
		show()


var _pool: Array[Echo] = []
var _next := 0
var _wait := 0.0


func _ready() -> void:
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF


func advance(delta: float, actor: EmberGuard, state: Dictionary) -> void:
	if _pool.is_empty() and not state.sprinting:
		return
	# Sort just behind the hero, in front of props in the background.
	# Counter the sorting offset so old poses stay fixed on the street.
	var depth_change := actor.position.y - 1.0 - position.y
	position.y += depth_change
	for echo in _pool:
		if not echo.visible:
			continue
		echo.position.y -= depth_change
		echo.left = minf(echo.left - delta, state.lightning_sprint_left)
		if echo.left <= 0:
			echo.hide()
		else:
			echo.self_modulate.a = OPACITY * echo.left / LIFE
	if not state.sprinting:
		_wait = 0.0
		return
	_wait -= delta
	if _wait > 0.00001:
		return
	_wait = maxf(0.0, _wait + INTERVAL)
	if _next == _pool.size():
		var echo := Echo.new()
		_pool.append(echo)
		add_child(echo)
	var center := actor.global_position - Vector2(0, 80 + state.visual_height) * actor.titan_scale
	_pool[_next].stamp(actor, center, state.plane_velocity, state.lightning_sprint_left)
	_next = (_next + 1) % COUNT


func clear() -> void:
	for echo in _pool:
		echo.hide()
	_wait = 0.0


func visible_count() -> int:
	var count := 0
	for echo in _pool:
		if echo.visible:
			count += 1
	return count

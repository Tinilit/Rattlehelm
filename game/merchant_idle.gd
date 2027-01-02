extends MeshInstance2D
## Havel weighs a purchase, looks down at the pans and nods to his customer.
## Both the shop sign portrait and the full figure use the same joint poses.

const ART := preload("res://content/rooms/town/merchant.png")
const SKIN := preload("res://game/merchant_idle.gdshader")
const ART_SIZE := Vector2(1086, 1448) # Original joint coordinates, before texture import downscaling.
const CYCLE := 8.4
static var _surface: PlaneMesh
var _time := 0.0
var _skin := ShaderMaterial.new()
var priest := false:
	set(value):
		if priest == value:
			return
		priest = value
		name = "Priest" if priest else "Havel"
		texture = load("res://content/rooms/town/priest.png") if priest else ART
		_skin.set_shader_parameter(&"priest", priest)


func _init() -> void:
	if not _surface:
		_surface = PlaneMesh.new()
		_surface.orientation = PlaneMesh.FACE_Z
		_surface.size = ART_SIZE
		_surface.subdivide_width = 71
		_surface.subdivide_depth = 95
	mesh = _surface
	texture = ART
	_skin.shader = SKIN
	material = _skin
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_pose()


func _ready() -> void:
	visibility_changed.connect(_update_activity)
	_update_activity()


func _update_activity() -> void:
	set_process(is_visible_in_tree())


func _process(delta: float) -> void:
	_time = fmod(_time + delta, CYCLE)
	_pose()


func _blink(start: float) -> float:
	var t := _time - start
	return smoothstep(0.0, 0.066, t) - smoothstep(0.125, 0.235, t)


func _pose() -> void:
	var phase := TAU * _time / CYCLE
	var breath := sin(phase * 2.0) + 0.17 * sin(phase * 4.0)
	var lift := smoothstep(0.64, 1.25, _time) - smoothstep(2.12, 2.86, _time)
	# Each stop of the hand gives the hanging balance a short, damped swing.
	var swing := 0.013 * sin(phase * 6.0)
	for stop: float in [1.14, 2.68]:
		var t := _time - stop
		if t > 0:
			swing += (0.065 if stop < 2 else -0.065) * sin(t * 8.6) * exp(-t * 2.6)
	var look := smoothstep(0.86, 1.46, _time) - smoothstep(2.0, 2.47, _time)
	var nod := smoothstep(4.7, 4.99, _time) - smoothstep(5.02, 5.48, _time)
	var smile := smoothstep(4.10, 4.54, _time) - smoothstep(5.72, 6.64, _time)
	var blink := _blink(0.78) + _blink(2.30) + _blink(4.91) + _blink(7.48) + _blink(7.79)
	_skin.set_shader_parameter(&"stance", Vector4(breath, sin(phase), lift, swing))
	_skin.set_shader_parameter(&"expression", Vector4(look, nod, smile, blink))

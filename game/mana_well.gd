extends Node2D
## Back-of-street well. The origin is on the cobbles beneath the basin.

const PAINT := preload("res://content/rooms/town/well.png")
const SPRITE := Rect2(-102, -208, 210, 210)
const REACH := Rect2(-105, -12, 210, 127)

var spent := false:
	set(value):
		if spent == value:
			return
		spent = value
		_refresh()

var _time := 0.0
var _halo := GradientTexture2D.new()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_halo.width = 64
	_halo.height = 32
	_halo.fill = GradientTexture2D.FILL_RADIAL
	_halo.fill_from = Vector2(0.5, 0.5)
	_halo.fill_to = Vector2(1.0, 0.5)
	_halo.gradient = Gradient.new()
	_halo.gradient.colors = PackedColorArray([Color("71ffff"), Color("15ddff00")])
	visibility_changed.connect(_refresh)
	_refresh()


func in_reach(player_position: Vector2) -> bool:
	return not spent and is_visible_in_tree() and REACH.has_point(to_local(player_position))


func _refresh() -> void:
	set_process(not spent and is_visible_in_tree())
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2(0, -6), 0, Vector2(1, 0.16))
	draw_circle(Vector2.ZERO, 84, Color("1d111862"), true, -1, true)
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect(PAINT, SPRITE, false, Color("987974") if spent else Color.WHITE)
	if spent:
		return
	var pulse := 0.36 + 0.10 * sin(3.0 * _time)
	draw_texture_rect(_halo, Rect2(-68, -104, 136, 76), false, Color(1, 1, 1, pulse))
	draw_texture_rect(_halo, Rect2(-24, -53, 48, 48), false, Color(1, 1, 1, pulse))
	# Slow motes rise from the painted water and fade below the winch.
	for i in 6:
		var t := fposmod(_time * 0.55 + i / 6.0, 1.0)
		var x := -39.0 + 15.0 * ((i * 5) % 6) + 3.0 * sin(TAU * t)
		draw_circle(Vector2(x, -62 - 43 * t), 1.6, Color(0.66, 1, 1, sin(PI * t)), true, -1, true)

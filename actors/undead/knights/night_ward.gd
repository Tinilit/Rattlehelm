extends Node2D
## A soft backlight that follows the silhouette, including during a block.
## Driven by the combat clock so that pausing also freezes the wisps.

static var _light: GradientTexture2D
var _phase := 0.0
var _extent := Vector2.ZERO


func _init() -> void:
	show_behind_parent = true
	visible = false
	if _light != null:
		return
	_light = GradientTexture2D.new()
	_light.width = 128
	_light.height = 128
	_light.fill = GradientTexture2D.FILL_RADIAL
	_light.fill_from = Vector2(0.5, 0.5)
	_light.fill_to = Vector2(1.0, 0.5)
	_light.gradient = Gradient.new()
	_light.gradient.offsets = PackedFloat32Array([0.0, 0.49, 0.68, 1.0])
	_light.gradient.colors = PackedColorArray([Color("c3afff"), Color("bb98ffcc"),
		Color("945bf369"), Color("632fca00")])


func present(rig: EmberGuard, remaining: float) -> void:
	visible = remaining > 0.0
	if not visible:
		return
	var helmet := rig.get_part(&"head")
	var top := (rig.global_transform.affine_inverse() * helmet.global_transform * helmet.get_rect()).position.y
	var bottom := rig.to_local(rig.ground_impact_position()).y
	position = Vector2(4, (top + bottom) * 0.5)
	_phase = remaining
	_extent = Vector2(87, maxf(58.0, (bottom - top) * 0.5 + 38))
	modulate.a = (0.68 + 0.10 * sin(remaining * 5.5)) * smoothstep(0.0, 0.23, remaining)
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(_light, Rect2(-_extent, _extent * 2.0), false)
	for i in 14:
		var t := fposmod(_phase * 0.52 + i * 0.37, 1.0)
		var side := -1.0 if i % 2 else 1.0
		var offset := Vector2(side * (44 + 11 * sin(i + 4.5 * _phase)), (t - 0.53) * _extent.y * 1.55)
		var size := sin(PI * t)
		draw_texture_rect(_light, Rect2(offset - Vector2(6, 11), Vector2(12, 22)), false, Color(Color.WHITE, size))
		draw_line(offset, offset + Vector2(side, 4) * size, Color("e2d2ff", size), 1.2, true)

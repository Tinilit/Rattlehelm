extends Node2D
## The physical footprint is inset from the sprite. Sort at its back edge,
## so a hero standing on the lid paints in front and a walker behind it
## emerges along the other side. No accessories occupy the landing surface.
var _surface: Rect2
var _image: Texture2D
var _rise: float


func place(box: Rect2, design: int, height: float) -> void:
	var size := "low" if height < 50 else "high"
	if design <= 20:
		size = "solo"
	_image = load("res://content/platforms/%d_%s.png" % [design, size])
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	position = Vector2(box.get_center().x, box.position.y - 6.5)
	_surface = Rect2(-box.size.x * 0.5 - 12, box.get_center().y - position.y, box.size.x + 24, 0)
	_rise = height
	show()
	queue_redraw()


func _draw() -> void:
	var rect := _surface
	var depth := 16.0 if _rise > 50 else 10.0
	rect.position.y -= _rise + depth * 0.5
	rect.size.y = _rise + depth
	draw_set_transform(Vector2(0, _surface.position.y + depth * 0.3), 0, Vector2(_surface.size.x * 0.52, 12))
	draw_circle(Vector2.ZERO, 1.0, Color("160f204e"), true, -1, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_texture_rect(_image, rect, false, Color("e4dae1"))

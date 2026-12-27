extends Node2D
## Shopkeeper stays behind the walking lane, inside a peaceful house.
const PORTRAIT := preload("res://content/rooms/town/merchant.png")
const REACH := Vector2(146, 112)


func _ready() -> void:
	position = Vector2(538, 505)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func in_reach(point: Vector2) -> bool:
	return visible and ((position - point) / REACH).length_squared() <= 1.0


func _draw() -> void:
	draw_set_transform(Vector2(0,-1), 0.0, Vector2(1,0.19))
	draw_circle(Vector2.ZERO, 65, Color("25141b77"), true, -1, true)
	draw_set_transform(Vector2.ZERO)
	var size := PORTRAIT.get_size() * (176.0 / PORTRAIT.get_height())
	draw_texture_rect(PORTRAIT, Rect2(Vector2(-size.x/2,-size.y+4),size), false)
	for layer in [[15, "251819"], [12, "f9d476"], [9, "b26825"]]:
		draw_circle(Vector2(0,-193),layer[0],Color(layer[1]),true,-1,true)
	draw_rect(Rect2(-2,-199,4,12),Color("ffed9e"))

extends Node2D
## Shopkeeper stays behind the walking lane, inside a peaceful house.
const Idle := preload("res://game/merchant_idle.gd")
const REACH := Vector2(146, 112)


func _ready() -> void:
	position = Vector2(832, 505)
	var figure := Idle.new()
	figure.name = "Havel"
	figure.scale = Vector2.ONE * (176.0 / Idle.ART_SIZE.y)
	figure.position.y = -84.0
	add_child(figure)


func in_reach(point: Vector2) -> bool:
	return visible and ((position - point) / REACH).length_squared() <= 1.0


func _draw() -> void:
	draw_set_transform(Vector2(0,-1), 0.0, Vector2(1,0.19))
	draw_circle(Vector2.ZERO, 65, Color("25141b77"), true, -1, true)
	draw_set_transform(Vector2.ZERO)
	for layer in [[15, "251819"], [12, "f9d476"], [9, "b26825"]]:
		draw_circle(Vector2(0,-193),layer[0],Color(layer[1]),true,-1,true)
	draw_rect(Rect2(-2,-199,4,12),Color("ffed9e"))

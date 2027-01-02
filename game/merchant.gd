extends Node2D
## Shopkeeper stays behind the walking lane, inside a peaceful house.
const Idle := preload("res://game/merchant_idle.gd")
const Marker := preload("res://game/house_marker.gd")
const REACH := Vector2(146, 112)
var figure := Idle.new()


func _ready() -> void:
	position = Vector2(832, 505)
	figure.name = "Havel"
	figure.scale = Vector2.ONE * (176.0 / Idle.ART_SIZE.y)
	figure.position.y = -84.0
	add_child(figure)


func configure(active: bool, priest: bool) -> void:
	visible = active
	figure.priest = priest
	queue_redraw()


func in_reach(point: Vector2) -> bool:
	return visible and ((position - point) / REACH).length_squared() <= 1.0


func _draw() -> void:
	draw_set_transform(Vector2(0,-1), 0.0, Vector2(1,0.19))
	draw_circle(Vector2.ZERO, 65, Color("25141b77"), true, -1, true)
	if figure.priest:
		draw_set_transform(Vector2(0,-193), 0.0, Vector2(0.78, 0.78))
		draw_circle(Vector2.ZERO, 21, Color("251819"), true, -1, true)
		draw_circle(Vector2.ZERO, 18, Color("f9d476"), false, 2, true)
		Marker.draw_cross(self, Color("ffed9e"))
		return
	draw_set_transform(Vector2.ZERO)
	for layer in [[15, "251819"], [12, "f9d476"], [9, "b26825"]]:
		draw_circle(Vector2(0,-193),layer[0],Color(layer[1]),true,-1,true)
	draw_rect(Rect2(-2,-199,4,12),Color("ffed9e"))

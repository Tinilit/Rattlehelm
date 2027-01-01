extends Node2D
## The marked straw pad is the only hittable part of the practice stand.

const Sweep := preload("res://game/blade_sweep.gd")
const TARGET_OFFSET := Vector2(0.0, -74.0)
const TARGET_RADIUS := 24.0
const FOOTING := Rect2(-26, -4, 52, 8)
const STAND := preload("res://content/rooms/guild/target.png")

var hits := 0
var last_attack_id := -1


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func contact_center() -> Vector2:
	return to_global(TARGET_OFFSET)


func footprint() -> Rect2:
	return global_transform * FOOTING


func accept_sweep(attack_id: int, previous: PackedVector2Array, current: PackedVector2Array) -> bool:
	if attack_id == last_attack_id or not Sweep.circle_intersects(contact_center(), TARGET_RADIUS, previous, current):
		return false
	last_attack_id = attack_id
	hits += 1
	return true


func impact_point(segment: PackedVector2Array) -> Vector2:
	return Sweep.circle_contact(contact_center(), TARGET_RADIUS, segment)


func _draw() -> void:
	# The base stays on the same floor plane as the guard's support foot.
	draw_set_transform(Vector2(0.0, 0.8), 0.0, Vector2(1.0, 0.23))
	draw_circle(Vector2.ZERO, 34.0, Color(0.10, 0.07, 0.08, 0.28), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	# The bullseye is halfway across the sprite and one quarter down.
	var size := Vector2(56, 106)
	var corner := TARGET_OFFSET - size * Vector2(0.5, 0.25)
	draw_texture_rect(STAND, Rect2(corner, size), false, Color("e9d4c6"))

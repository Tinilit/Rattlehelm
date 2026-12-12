extends Node2D
## The marked straw pad is the only hittable part of the practice stand.

const Sweep := preload("res://game/blade_sweep.gd")
const TARGET_OFFSET := Vector2(0.0, -74.0)
const TARGET_RADIUS := 24.0
const FOOTING := Rect2(-26, -4, 52, 8)
const OUTLINE := Color("262020")
const WOOD := Color("6e4c3a")
const STRAW := Color("a47b50")

var hits := 0
var last_attack_id := -1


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
	draw_line(Vector2(0, -89), Vector2(0, -5), OUTLINE, 12.0, true)
	draw_line(Vector2(-1.5, -89), Vector2(-1.5, -5), WOOD, 6.0, true)
	draw_rect(FOOTING.grow(1), OUTLINE)
	draw_rect(FOOTING, WOOD)
	draw_line(FOOTING.position, Vector2(26, -4), Color("94715a"), 1.0, true)
	draw_circle(TARGET_OFFSET, TARGET_RADIUS + 2.0, OUTLINE, true, -1.0, true)
	draw_circle(TARGET_OFFSET, TARGET_RADIUS, STRAW, true, -1.0, true)
	draw_arc(TARGET_OFFSET, 20.0, 0.0, TAU, 32, Color("cab080"), 1.4, true)
	draw_arc(TARGET_OFFSET, 17.0, 0.0, TAU, 32, Color("97754e"), 1.0, true)
	draw_circle(TARGET_OFFSET, 13.0, Color("773f38"), true, -1.0, true)
	draw_circle(TARGET_OFFSET, 7.0, Color("bf9164"), true, -1.0, true)
	draw_circle(TARGET_OFFSET, 3.0, OUTLINE, true, -1.0, true)

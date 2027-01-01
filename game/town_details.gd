extends RefCounted
## Painted into the background once. Nothing here is a pickup or a collider.

const ATLAS := preload("res://content/rooms/town/details/town-props.png")
# Regions are in the artist's original pixels.
const SHEET_SIZE := Vector2(1774, 887)
const WHEEL := Rect2(22, 56, 347, 352)
const HORSESHOE := Rect2(396, 95, 286, 311)
const COAL := Rect2(715, 99, 271, 292)
const FLOWERS := Rect2(1006, 111, 506, 290)
const GARLIC := Rect2(1540, 34, 190, 412)
const WOOL := Rect2(11, 505, 340, 332)
const CAT := Rect2(367, 578, 363, 236)
const LUTE := Rect2(750, 437, 239, 419)
const APPLES := Rect2(983, 568, 423, 247)
const SCALES := Rect2(1421, 485, 337, 347)


static func decorate(canvas: Node2D, painting: String, wall: Rect2) -> void:
	# The furnishings in the other districts are part of their own paintings.
	var x := wall.position.x
	var y := wall.end.y + 5
	var tint := Color("c7b9bc")
	match painting:
		"hearth":
			_place(canvas, LUTE, wall.end.x - 12, y, 40, tint, 0.32)
		"smithy":
			_place(canvas, HORSESHOE, x + 277, y - 258, 30, tint)
			_place(canvas, COAL, x + 150, y, 39, tint, 0.46)
		"lantern-row":
			_place(canvas, GARLIC, x + 63, y - 230, 23, tint)
			_place(canvas, APPLES, x + 688, y, 63, tint, 0.46)


static func _place(canvas: Node2D, source: Rect2, x: float, y: float, width: float,
		tint: Color, footprint := 0.0) -> void:
	var height := roundf(width * source.size.y / source.size.x)
	var target := Rect2(roundf(x - width * 0.5), y - height, width, height)
	var scale := ATLAS.get_size() / SHEET_SIZE
	var region := Rect2(source.position * scale, source.size * scale)
	if footprint > 0.0:
		canvas.draw_set_transform(Vector2(x, y - 1), 0, Vector2(1, 0.17))
		canvas.draw_circle(Vector2.ZERO, width * footprint, Color("1a0d14b3"), true, -1, true)
		canvas.draw_set_transform(Vector2.ZERO)
	var shade := Rect2(target.position + Vector2(2, 2), target.size)
	canvas.draw_texture_rect_region(ATLAS, shade, region, Color("120a1099"))
	canvas.draw_texture_rect_region(ATLAS, target, region, tint)

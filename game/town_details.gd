extends RefCounted
## Painted into the background once. Nothing here is a pickup or a collider.

const Plan := preload("res://game/depth_room.gd")
const ATLAS := preload("res://content/rooms/town/details/town-props.png")
# Regions are in the artist's original pixels. The Web texture imports smaller.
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


static func decorate(canvas: Node2D, plan: Plan) -> void:
	# Bottom-centre anchors in painted world coordinates, measured against
	# the guard's 67 px belt height. All floor props stay behind the walk lane.
	if plan == null or (not plan.indoors and plan.theme % 2 != 0):
		var shift := 0.0 if plan == null else plan.house.x - Plan.YARD_HOUSE.x
		var forge := Color("cbbdbb")
		if plan == null: # The street version has an entrance arch here.
			_place(canvas, WHEEL, 73, 466, 82, forge, 0.34)
		_place(canvas, HORSESHOE, 578 + shift, 247, 29, Color("f6e4cf"))
		_place(canvas, COAL, 550 + shift, 466, 37, forge, 0.46)
		_place(canvas, FLOWERS, 742 + shift, 391, 87, forge)
	elif plan.indoors:
		_place(canvas, WOOL, 240, 466, 43, Color("c8bdbd"), 0.45)
		_place(canvas, CAT, 834, 469, 54, Color("ffccaa"), 0.50)
		_place(canvas, LUTE, 1483, 465, 44, Color("c8bdbd"), 0.32)
	else:
		var dusk := Color("c6c3d5") if plan.theme == 0 else Color("98b4ca")
		_place(canvas, GARLIC, 506, 248, 25, dusk)
		# Leave the right half of the counter clear when the well is in front.
		var by_well: bool = absf(plan.well.x - 1460) < 180
		_place(canvas, APPLES, 1277 if by_well else 1318, 396, 61, dusk, 0.46)
		_place(canvas, SCALES, 1338 if by_well else 1463, 396, 47, Color("f6e4cf"), 0.24)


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

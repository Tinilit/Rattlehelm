extends Node2D
## Measure the scenery up from the curb. Floor projection and the length
## of a generated street must never change the height of the furniture.
const Plan := preload("res://game/depth_room.gd")
const STREET := preload("res://content/rooms/town/lantern-row.png")
const FORGE := preload("res://content/rooms/town/smithy.png")
const HOME := preload("res://content/rooms/town/hearth.png")
const GRADES := [Color("c6c3d5"), Color("c4b7b5"), Color("98b4ca"), Color("e2c2a7")]
const CURB := 461.0
# In the hall painting, the table is 55 px tall and seats are 30–34 px.
# Match the guard's belt (~67 px above the floor) and knees (~38 px).
const HALL_SCALE := 1.22
const HALL_ORIGIN := Vector2(150, 490)
const FORGE_FLOOR := 530.0
const FORGE_DOOR := 1098.0
const FORGE_SCALE := 0.80
const DOOR_CROWN := CURB - (FORGE_FLOOR - 278.0) * FORGE_SCALE
var _plan: Plan


func setup(plan: Plan) -> void:
	_plan = plan
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	queue_redraw()


func _draw() -> void:
	if _plan == null:
		_smithy(Plan.YARD_HOUSE.x, 1280, Color("cbbdbb"))
	elif _plan.indoors:
		# Keep both dining areas clear of the spawn point and exit arch.
		var corner := Vector2(0, CURB) - HALL_ORIGIN * HALL_SCALE
		draw_texture_rect(HOME, Rect2(corner, HOME.get_size() * HALL_SCALE), false, Color("c8bdbd"))
	elif _plan.theme % 2 != 0:
		_smithy(_plan.house.x, _plan.width, GRADES[_plan.theme])
	else:
		# The tavern's existing counter is already at belt height.
		_front(STREET, -8, 2160, 2152, 524, GRADES[_plan.theme])
		if _plan.width > 2152:
			_front(STREET, 2151, -2152, 2152, 524, GRADES[_plan.theme])


func _smithy(door_x: float, width: int, tint: Color) -> void:
	# Pin the centre of the timber door to the same interaction point on
	# both maps. Continue the bakery to the left of the entrance and
	# mirror its counter on the right to avoid repeating the forge sign.
	const SEAM := 2144
	const SPAN := 1822
	var start := roundf(door_x - FORGE_DOOR * SPAN / SEAM)
	if start > -8:
		_front(FORGE, start - SPAN + 1, SPAN, SEAM, FORGE_FLOOR, tint)
	_front(FORGE, start, SPAN, SEAM, FORGE_FLOOR, tint)
	if width > start + SPAN - 8:
		_front(FORGE, start + SPAN - 1, -SPAN, SEAM, FORGE_FLOOR, tint)


func _front(art: Texture2D, x: float, width: float, crop: int, floor_y: float, tint: Color) -> void:
	var beam := 0.0
	var top := CURB - floor_y
	if art == FORGE:
		# Meet the upper storey at its lintel. Keep the door opening 180 px high.
		beam = 149.0
		top = roundf(CURB - (floor_y - beam) * FORGE_SCALE)
		draw_texture_rect_region(art, Rect2(x, -8, width, top + 9), Rect2(0, 0, crop, beam + 1), tint)
	draw_texture_rect_region(art, Rect2(x, top, width, CURB - top + 1), Rect2(0, beam, crop, floor_y - beam + 1), tint)
	draw_texture_rect_region(art, Rect2(x, CURB, width, 274), Rect2(0, floor_y, crop, art.get_height() - floor_y), tint)

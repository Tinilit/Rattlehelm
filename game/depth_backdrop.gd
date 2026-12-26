extends Node2D
## Fixed-size storefronts, with a separate ground projection so boots always
## meet the lane regardless of the height of each painted facade.
const Plan := preload("res://game/depth_room.gd")
const STREET := preload("res://content/rooms/town/lantern-row.png")
const FORGE := preload("res://content/rooms/town/smithy.png")
const HOME := preload("res://content/rooms/town/hearth.png")
const GRADES := [Color("c6c3d5"), Color("c4b7b5"), Color("98b4ca"), Color("e2c2a7")]
const CURB := 461.0
var _plan: Plan


func setup(plan: Plan) -> void:
	_plan = plan
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	queue_redraw()


func _draw() -> void:
	if _plan == null: # Market square outside the Workshop.
		_strip(FORGE, -194, 2172, 530, Color("cbbdbb"))
	elif _plan.indoors:
		_strip(HOME, -10, _plan.width + 20, 493, Color("c8bdbd"))
	else:
		var market := _plan.theme % 2 != 0
		var art := FORGE if market else STREET
		var curb := 530 if market else 524
		var tint: Color = GRADES[_plan.theme]
		# Place the join through a timber post. The mirrored strip continues
		# the course of cobbles, even on the longest generated street.
		var seam := 2144 if market else 2152
		_strip(art, -8, seam + 8, curb, tint, seam)
		if _plan.width > seam:
			_strip(art, seam - 1, -seam, curb, tint, seam)


func _strip(art: Texture2D, x: float, width: float, curb: float, tint: Color, crop := 2172) -> void:
	draw_texture_rect_region(art, Rect2(x, CURB - curb, width, curb + 1), Rect2(0, 0, crop, curb + 1), tint)
	draw_texture_rect_region(art, Rect2(x, CURB, width, 274), Rect2(0, curb, crop, art.get_height() - curb), tint)

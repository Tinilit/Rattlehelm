extends Node2D
## Measure the scenery up from the curb. Floor projection and the length
## of a generated street must never change the height of the furniture.
const Details := preload("res://game/town_details.gd")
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
# Measurements in each pair of source paintings. The sill is the centre
# of the plank door at street level. Indoors, align the feet of the furniture.
const PAINTINGS := {
	"herbs":   {"sill": Vector2(1097, 534), "floor": 490, "shed": "laundry"},
	"nets":    {"sill": Vector2(1093, 537), "floor": 492, "shed": "barn"},
	"coal":    {"sill": Vector2(1095, 534), "floor": 506, "shed": "wood"},
	"linen":   {"sill": Vector2(1098, 545), "floor": 515, "shed": "cart"},
	"ink":     {"sill": Vector2(1104, 542), "floor": 498, "shed": "laundry"},
	"hops":    {"sill": Vector2(1123, 542), "floor": 515, "shed": "cart"},
	"roots":   {"sill": Vector2(1098, 534), "floor": 515, "shed": "barn"},
	"staves":  {"sill": Vector2(1099, 534), "floor": 492, "shed": "wood"},
	"fiddle":  {"sill": Vector2(1089, 534), "floor": 490, "shed": "barn"},
	"thicket": {"sill": Vector2(1113, 532), "floor": 492, "shed": "wood"},
}
# Bottom edge of each outbuilding in the 724 px source, excluding alpha padding.
const SHED_BASE := {"laundry": 637, "wood": 686, "cart": 676, "barn": 675}
var _plan: Plan
var _art: Texture2D
var _shed: Texture2D


func setup(plan: Plan) -> void:
	_plan = plan
	if plan == null or plan.scenery < 0:
		_art = null
		_shed = null
	else:
		# Only keep the painting for this stage in memory.
		var folder := "homes" if plan.indoors else "streets"
		var id: String = Plan.DISTRICTS[plan.scenery].id
		_art = load("res://content/rooms/town/%s/%s.png" % [folder, id])
		_shed = null if plan.indoors else load("res://content/rooms/town/details/%s.png" % PAINTINGS[id].shed)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	queue_redraw()


func _draw() -> void:
	if _art != null:
		var painting: Dictionary = PAINTINGS[Plan.DISTRICTS[_plan.scenery].id]
		if _plan.indoors:
			var start := roundf((_plan.width - _art.get_width()) * 0.5)
			_front(_art, start, _art.get_width(), _art.get_width(), painting.floor, Color("c8bdbd"))
		else:
			_lane(painting.sill, painting.shed)
		return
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
	Details.decorate(self, _plan)


func _lane(sill: Vector2, shed: String) -> void:
	# Keep the main entrance under the house marker on every visit. Extend
	# either edge past the gates without scaling houses to the room length.
	const SPAN := 1940
	var start := roundf(Plan.HOUSE_X - sill.x * SPAN / _art.get_width())
	var tint: Color = GRADES[_plan.theme]
	_front(_art, start - SPAN + 1, -SPAN, _art.get_width(), sill.y, tint)
	_front(_art, start, SPAN, _art.get_width(), sill.y, tint)
	if _plan.width > start + SPAN - 8:
		_front(_art, start + SPAN - 1, -SPAN, _art.get_width(), sill.y, tint)
		# A low outbuilding masks the reflection and the second copy of the door.
		var base := roundf(SHED_BASE[shed] * 450.0 / 724.0)
		var corner := Vector2(start + SPAN - 182, CURB + 6 - base)
		draw_texture_rect(_shed, Rect2(corner, Vector2(1350, 450)), false, tint)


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
	if art == FORGE or (art == _art and not _plan.indoors):
		# Fit the door to the marker and the roof to the top of the screen.
		beam = 149.0 if art == FORGE else 205.0
		var wall_scale := FORGE_SCALE if art == FORGE else 0.78
		top = roundf(CURB - (floor_y - beam) * wall_scale)
		draw_texture_rect_region(art, Rect2(x, -8, width, top + 9), Rect2(0, 0, crop, beam + 1), tint)
	draw_texture_rect_region(art, Rect2(x, top, width, CURB - top + 1), Rect2(0, beam, crop, floor_y - beam + 1), tint)
	draw_texture_rect_region(art, Rect2(x, CURB, width, 274), Rect2(0, floor_y, crop, art.get_height() - floor_y), tint)

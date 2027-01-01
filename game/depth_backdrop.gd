extends Node2D
## Measure the scenery up from the curb. Floor projection and the length
## of a generated street must never change the height of the furniture.
const Details := preload("res://game/town_details.gd")
const Plan := preload("res://game/depth_room.gd")
const STREET := preload("res://content/rooms/town/lantern-row.png")
const FORGE := preload("res://content/rooms/town/smithy.png")
const HOME := preload("res://content/rooms/town/hearth.png")
const PAVING := preload("res://content/rooms/guild/paving.png")
const BANNER := preload("res://content/witch/moon-banner.svg")
const GRADES := [Color("c6c3d5"), Color("c4b7b5"), Color("98b4ca"), Color("e2c2a7")]
const CURB := 461.0
# Horizontal seams follow the mortar in the 2172 x 724 painting. Turn each
# strip near the middle of a stone so the mirrored ends form whole stones.
const COURSES := [
	Rect2(276, 25, 1520, 113), Rect2(309, 138, 1693, 80),
	Rect2(302, 218, 1641, 101), Rect2(165, 319, 1985, 133),
	Rect2(76, 452, 2020, 163), Rect2(206, 615, 1867, 109),
]
# In the hall painting, the table is 55 px tall and seats are 30–34 px.
# Match the guard's belt (~67 px above the floor) and knees (~38 px).
const HALL_SCALE := 1.22
const HALL_ORIGIN := Vector2(762, 490)
# Source columns for the two halves of a cottage, joined under the door.
# Preserve the original furniture scale and the landmarks on each side.
const HOME_CUTS := {
	"herbs": Vector2(530, 1225), "nets": Vector2(486, 1030),
	"coal": Vector2(505, 1320), "linen": Vector2(266, 1120),
	"ink": Vector2(182, 975), "hops": Vector2(522, 1115),
	"roots": Vector2(200, 1000), "staves": Vector2(458, 1010),
	"fiddle": Vector2(504, 1052), "thicket": Vector2(420, 1200),
}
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
var _light := GradientTexture2D.new()


func _init() -> void:
	_light.fill = GradientTexture2D.FILL_RADIAL
	_light.fill_from = Vector2(0.5, 0.5)
	_light.fill_to = Vector2(1, 0.5)
	_light.gradient = Gradient.new()
	_light.gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	_light.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])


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
	if _plan != null and not _plan.indoors:
		_pave_street()
	if _art != null:
		var painting: Dictionary = PAINTINGS[Plan.DISTRICTS[_plan.scenery].id]
		if _plan.indoors:
			_cottage(painting.floor)
		else:
			_lane(painting.sill, painting.shed)
		return
	if _plan == null:
		_smithy(Plan.YARD_HOUSE.x, 1280, Color("cbbdbb"))
	elif _plan.indoors:
		# Keep the dining areas on either side of the central threshold.
		var corner := Vector2(0, CURB) - HALL_ORIGIN * HALL_SCALE
		draw_texture_rect(HOME, Rect2(corner, HOME.get_size() * HALL_SCALE), false, Color("c8bdbd"))
		if _plan.combat_floor:
			_boards(HOME, Color("c8bdbd"))
		_frame_room()
	elif _plan.theme % 2 != 0:
		_smithy(_plan.house.x, _plan.width, GRADES[_plan.theme])
	else:
		# The tavern's existing counter is already at belt height.
		_front(STREET, -8, 2160, 2152, 524, GRADES[_plan.theme])
		if _plan.width > 2152:
			_front(STREET, 2151, -2152, 2152, 524, GRADES[_plan.theme])
	Details.decorate(self, _plan)


func _cottage(floor_y: int) -> void:
	var id: String = Plan.DISTRICTS[_plan.scenery].id
	# Frame the lit forge and the anvil on opposite sides of the doorway.
	var cuts: Vector2 = Vector2(835, 1295) if _plan.smithy else HOME_CUTS[id]
	var tint := Color("b4abcd") if _plan.herbalist else Color("c8bdbd")
	if _plan.smithy:
		tint = Color("f1d3b9")
	var half := _plan.width * 0.5
	for side in 2:
		draw_texture_rect_region(_art, Rect2(side * half, CURB - floor_y, half, floor_y),
			Rect2(cuts[side], 0, half, floor_y), tint)
	# Keep a continuous run of floorboards across the entire room.
	draw_texture_rect_region(_art, Rect2(-140, CURB, _plan.width + 280, 274),
		Rect2(430, floor_y, _plan.width + 280, _art.get_height() - floor_y), tint)
	if _plan.combat_floor:
		_boards(_art, tint)
	if _plan.herbalist:
		draw_texture_rect(BANNER, Rect2(705, 138, 180, 206), false, Color("160d1799"))
		draw_texture_rect(BANNER, Rect2(702, 134, 180, 206), false)
	draw_texture_rect_region(HOME, Rect2(half - 18, -5, 36, 250),
		Rect2(515, 111, 26, 230), Color("957b78"))
	_frame_room()


func _frame_room() -> void:
	# A pair of dark return walls closes off the ends of the timber frame.
	var end := _plan.bounds.end.y + 120 if _plan.combat_floor else 735.0
	for side: int in [1, -1]:
		draw_set_transform(Vector2(0 if side == 1 else _plan.width, 0), 0, Vector2(side, 1))
		draw_rect(Rect2(-155, -16, 158, CURB + 16), Color("140e14"))
		var panel := PackedVector2Array([Vector2(-145, -208), Vector2(6, -12), Vector2(6, CURB + 5), Vector2(-145, end + 41)])
		var uv := PackedVector2Array([Vector2(0.817, 0.34), Vector2(0.968, 0.34),
			Vector2(0.968, 0.673), Vector2(0.817, 0.673)])
		draw_polygon(panel, PackedColorArray([Color("433042"), Color("876061"), Color("674453"), Color("241929")]), uv, HOME)
		for i in 18:
			draw_rect(Rect2(-150, -12, 266 - i * 11, end + 25), Color(0.08, 0.03, 0.07, 0.072))
		draw_texture_rect_region(HOME, Rect2(-13, -10, 40, 487),
			Rect2(514, 110, 30, 381), Color("907678"))
		var skirting := PackedVector2Array([Vector2(-144, end - 7), Vector2(-12, 446), Vector2(27, 468), Vector2(-83, end)])
		var grain := PackedVector2Array([Vector2(0.08,0.68), Vector2(0.23,0.68),
			Vector2(0.23,0.714), Vector2(0.08,0.714)])
		draw_polygon(skirting, PackedColorArray([Color("493343")]), grain, HOME)
	draw_set_transform(Vector2.ZERO)


func _lane(sill: Vector2, shed: String) -> void:
	# Keep the main entrance under the house marker on every visit. Extend
	# either edge past the gates without scaling houses to the room length.
	const SPAN := 1940
	var door_x := _plan.house.x if not _plan.house.is_zero_approx() else float(Plan.HOUSE_X)
	var start := roundf(door_x - sill.x * SPAN / _art.get_width())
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
	if _plan == null:
		draw_texture_rect_region(art, Rect2(x, CURB, width, 274), Rect2(0, floor_y, crop, art.get_height() - floor_y), tint)
		return
	# Preserve the lantern reflections. Fade out before they interrupt the paving.
	var a := x if width > 0 else x - width
	var b := a + width
	var uv := Vector2(crop, floor_y) / art.get_size()
	var v := (floor_y + 44) / art.get_height()
	var dim := Color(tint, 0.0)
	draw_polygon(PackedVector2Array([Vector2(a, CURB), Vector2(b, CURB),
		Vector2(b, CURB + 54), Vector2(a, CURB + 54)]), PackedColorArray([tint, tint, dim, dim]),
		PackedVector2Array([Vector2(0, uv.y), uv, Vector2(uv.x, v), Vector2(0, v)]), art)
	var lamps := [458, 937, 1670, 1862] if art == STREET else [325, 820, 1574, 1790]
	for source_x: int in lamps:
		var cx := a + width * source_x / crop
		draw_texture_rect(_light, Rect2(cx - 114, CURB - 24, 228, 185), false, Color("ff9a393b"))


func _pave_street() -> void:
	var edge := _plan.bounds.end.y
	var tint: Color = GRADES[_plan.theme]
	var top := CURB
	for stones: Rect2 in COURSES:
		var bottom := roundf(remap(stones.end.y, 25, 724, CURB, edge))
		_course(stones, top, bottom - top, tint)
		top = bottom
	# The last course turns down at the lip to show the height of the kerb.
	var lip := Rect2(52, 452, 1992, 77)
	_course(lip, edge, 22, Color("ffe2c9"))
	_course(lip, edge + 22, 54, tint * Color("b599a8"))
	_course(Rect2(100, 529, 1794, 86), edge + 76, 55, tint * Color("866c85"))
	_shade(CURB, CURB + 18, Color("170e1772"), Color("170e1700"))
	# Pools of reflected light break up the paving without changing combat RNG.
	for x in range(270, _plan.width + 250, 635):
		var y := CURB + 120 + posmod(x + _plan.room_seed, 120)
		draw_texture_rect(_light, Rect2(x - 297, y - 143, 594, 286), false, Color("ffb26721"))
	_shade(edge - 155, edge, Color("120c1c00"), Color("120c1c70"))
	_shade(edge - 21, edge, Color("120c1c00"), Color("110a16aa"))
	_shade(edge + 22, edge + 126, Color("170e1735"), Color("0f0913ef"))


func _course(stones: Rect2, top: float, depth: float, tint: Color) -> void:
	var span := roundi(stones.size.x * 0.58)
	var start := -75 - posmod(int(stones.position.y) * 9 + _plan.room_seed, span - 150)
	var width := span + 1
	for x in range(start, _plan.width, span):
		draw_texture_rect_region(PAVING, Rect2(x, top, width, depth + 1), stones, tint)
		width *= -1


func _boards(art: Texture2D, tint: Color) -> void:
	# Keep the boards under the furniture. Continue with wider planks from
	# the same painting, shifting the end joints to avoid a repeating seam.
	var edge := _plan.bounds.end.y
	var span := _plan.width + 280
	var join := CURB + 222
	var source_x := 130 if art == HOME else 525
	draw_texture_rect_region(art, Rect2(-140, join, -span, edge - join + 1),
		Rect2(source_x, 585, 1190, 139), tint * Color("e5dbe6"))
	draw_texture_rect_region(art, Rect2(-140, edge, span, 124),
		Rect2(650, 595, 1202, 127), Color("59434f"))
	for i in 2:
		draw_texture_rect_region(HOME, Rect2(-140 + span * 0.5 * i, edge, span * 0.5, 32),
			Rect2(242, 74, 455, 35), Color("ceabb5"))
	_shade(join - 3, join + 3, Color("170d1500"), Color("170d1566"))
	_shade(edge - 170, edge, Color("190d1b00"), Color("190d1b83"))
	_shade(edge, edge + 122, Color("10091533"), Color("100915eb"))


func _shade(top: float, bottom: float, a: Color, b: Color) -> void:
	var right := _plan.width + 140.0
	draw_polygon(PackedVector2Array([Vector2(-140, top), Vector2(right, top),
		Vector2(right, bottom), Vector2(-140, bottom)]), PackedColorArray([a, a, b, b]))

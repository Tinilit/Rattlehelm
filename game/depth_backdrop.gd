extends Node2D
## Paint each wall at a fixed scale above the curb. Larger combat floors
## add paving and adjacent buildings without stretching the shopfront.
const Plan := preload("res://game/depth_room.gd")
const Burial := preload("res://game/burial_scenery.gd")
var _burial: Burial
const Details := preload("res://game/town_details.gd")
const BANNER := preload("res://content/witch/moon-banner.svg")
const ANNEX := preload("res://content/rooms/guild/annex.png")
const PAVING := preload("res://content/rooms/guild/paving.png")
const GRADES := [Color("c6c3d5"), Color("c4b7b5"), Color("98b4ca"), Color("e2c2a7")]
const CURB := 461.0
const DOOR_CROWN := CURB - 201.6
const FRONT := Vector2(846, 368)
const LANE_WIDTH := 194.0
# The worktops sit about a quarter of the way up the wall. Leave room
# for the rafters and jambs instead of enlarging all the furniture.
const ROOM_HEIGHT := 306.0
const JAMB := 52.0
const FLOOR_SPAN := Vector2(Plan.BAY * 3 + 280, 490)
const NEIGHBORS := ["cart", "wood", "barn", "laundry"]
# Horizontal seams follow the mortar in the 2172 x 724 painting. Turn each
# strip near the middle of a stone so the mirrored ends form whole stones.
const COURSES := [
	Rect2(276, 25, 1520, 113), Rect2(309, 138, 1693, 80),
	Rect2(302, 218, 1641, 101), Rect2(165, 319, 1985, 133),
	Rect2(76, 452, 2020, 163), Rect2(206, 615, 1867, 109),
]
var _plan: Plan
var _art: Texture2D
var _chapel: Texture2D
var _wings: Array[Texture2D] = []
var _ground: Texture2D
var _light := GradientTexture2D.new()


func _init() -> void:
	_light.fill = GradientTexture2D.FILL_RADIAL
	_light.fill_from = Vector2(0.5, 0.5)
	_light.fill_to = Vector2(1, 0.5)
	_light.gradient = Gradient.new()
	_light.gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	_light.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])


static func painting(plan: Plan) -> String:
	if plan.scenery >= 0:
		return Plan.DISTRICTS[plan.scenery].id
	if plan.indoors:
		return "hearth"
	return "smithy" if plan.theme % 2 else "lantern-row"


# Shared with the search markers. Portal streets move the whole shop.
static func wall(plan: Plan) -> Rect2:
	if plan.indoors:
		return Rect2(104, CURB - ROOM_HEIGHT, plan.width - 208, ROOM_HEIGHT)
	var door := plan.house.x if plan.house.x > 0 else float(Plan.HOUSE_X)
	return Rect2(door - FRONT.x * 0.5, CURB - FRONT.y, FRONT.x, FRONT.y)


func setup(plan: Plan) -> void:
	# Re-entering a parked street only changes its interactive objects.
	if plan == _plan:
		return
	_plan = plan
	_wings.clear()
	_art = null
	_chapel = null
	_burial = null
	_ground = null
	queue_redraw()
	if plan == null:
		return
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if plan.cemetery or plan.church:
		_burial = Burial.new(plan)
		return
	var folder := "homes/" if plan.indoors else "streets/"
	if plan.scenery < 0:
		folder = ""
	_art = load("res://content/rooms/town/%s%s.png" % [folder, painting(plan)])
	if plan.indoors:
		_ground = load("res://content/rooms/town/details/boards.png")
		return
	if plan.church_house:
		_chapel = load("res://content/contracts/views6.png")
	_ground = load("res://content/rooms/town/details/lane.png")
	# One building west of the shop, then only the buildings we need to
	# reach the east gate. Keep the order stable without drawing combat RNG.
	var count := 1 + ceili((plan.width + 8 - wall(plan).end.x) / (FRONT.x + LANE_WIDTH))
	for i in count:
		var id: String = NEIGHBORS[posmod(plan.room_seed + i, NEIGHBORS.size())]
		_wings.append(load("res://content/rooms/town/details/%s.png" % id))


func _draw() -> void:
	if _burial:
		_burial.paint(self, _plan)
		return
	if _art == null:
		return
	if _plan.indoors:
		_cottage()
	else:
		_pave_street()
		_street()
	Details.decorate(self, painting(_plan), wall(_plan))


func _street() -> void:
	var shop := wall(_plan)
	var tint: Color = GRADES[_plan.theme] * Color("eae1ed")
	var side := tint * Color("d5d4e3")
	var x := shop.position.x - LANE_WIDTH
	_facade(_wings[0], x - FRONT.x, side)
	_alley(x, tint, false)
	_facade(_art, shop.position.x, tint)
	if _chapel:
		# Keep the neighbouring town facades, cropping the cemetery and
		# sky from the chapel painting. Stone jambs close off both seams.
		var x_door := shop.get_center().x
		draw_texture_rect_region(_chapel, Rect2(x_door - 272, shop.position.y, 544, FRONT.y),
			Rect2(342, 107, 1088, 736), Color("dac8c4"))
		for edge in [-1, 1]:
			draw_texture_rect_region(ANNEX, Rect2(x_door + 272 * edge - 18, shop.position.y, 36, FRONT.y),
				Rect2(0, 0, 132, 1254), tint)
			draw_texture_rect(_light, Rect2(x_door + edge * 150 - 104, CURB - 10, 208, 116), false, Color("ffa53944"))
	x = shop.end.x
	for i in range(1, _wings.size()):
		_facade(_wings[i], x, side)
		x += FRONT.x
		if x < _plan.width + 8:
			_alley(x, tint, i % 2 == 1)
			x += LANE_WIDTH
	_shade(CURB - 17, CURB, Color("170e1700"), Color("170e175e"))


func _facade(art: Texture2D, x: float, tint: Color) -> void:
	# One pixel of overlap hides hairline seams during subpixel camera motion.
	draw_texture_rect(art, Rect2(x, CURB - FRONT.y, FRONT.x + 1, FRONT.y), false, tint)
	for dx in [174, 644]:
		draw_texture_rect(_light, Rect2(x + dx - 148, CURB - 7, 296, 143), false, Color("ff9a3933"))


func _alley(x: float, tint: Color, flip: bool) -> void:
	var span := LANE_WIDTH + 1
	draw_texture_rect(_ground, Rect2(x, CURB - FRONT.y, -span if flip else span, FRONT.y), false, tint)
	draw_texture_rect(_light, Rect2(x - 64, CURB - 8, LANE_WIDTH + 128, 142), false, Color("799aff42"))


func _cottage() -> void:
	var room := wall(_plan)
	var tint := Color("c4bbc3")
	if _plan.herbalist:
		tint = Color("b9b0d5")
	elif _plan.smithy:
		tint = Color("dac1af")
	for i in 3:
		draw_texture_rect_region(ANNEX, Rect2(i * Plan.BAY, -10, Plan.BAY + 1, room.position.y + 11),
			Rect2(129, 100, 1096, 358), Color("716476"))
	for x in [JAMB, room.end.x - 1]:
		draw_texture_rect_region(ANNEX, Rect2(x, room.position.y, room.position.x - JAMB + 1, ROOM_HEIGHT),
			Rect2(0, 377, 132, 877), Color("87757d"))
	draw_texture_rect(_art, room, false, tint)
	if _plan.herbalist:
		var banner := Rect2(room.get_center().x - 56, 34, 112, 128)
		draw_texture_rect(BANNER, Rect2(banner.position + Vector2(3, 4), banner.size), false, Color("160d1799"))
		draw_texture_rect(BANNER, banner, false)
	_shade(CURB - 15, CURB, Color("170d1500"), Color("170d155a"))
	_boards(tint)
	_frame_room()


func _boards(tint: Color) -> void:
	# The same board width and perspective in the short shops and deep
	# patrol rooms. The walkable edge falls between rows eleven and twelve.
	var edge := _plan.bounds.end.y if _plan.combat_floor else 735.0
	draw_texture_rect(_ground, Rect2(Vector2(-140, CURB), FLOOR_SPAN), false, tint * Color("c2bdce"))
	_shade(CURB, CURB + 33, Color("100916c7"), Color("10091600"))
	for x in [180, 825]:
		draw_texture_rect(_light, Rect2(x - 212, CURB - 12, 424, 197), false, Color("ffad4c34"))
	match painting(_plan):
		"hearth", "coal":
			draw_texture_rect(_light, Rect2(-65, CURB - 50, 566, 288), false, Color("ff901853"))
		"hops":
			draw_texture_rect(_light, Rect2(548, CURB - 37, 489, 235), false, Color("ff8b1c42"))
		"herbs", "nets", "thicket":
			draw_texture_rect(_light, Rect2(602, CURB - 15, 419, 285), false, Color("7679fb32"))
	_shade(edge - 170, edge, Color("190d1b00"), Color("190d1b79"))
	if _plan.combat_floor:
		for i in 3:
			draw_texture_rect_region(ANNEX, Rect2(i * Plan.BAY, edge, Plan.BAY + 1, 27),
				Rect2(170, 287, 886, 79), Color("b59aa5"))
		_shade(edge, edge + 111, Color("10091533"), Color("100915f3"))


func _frame_room() -> void:
	# A pair of dark return walls closes off the ends of the timber frame.
	var end := _plan.bounds.end.y + 120 if _plan.combat_floor else 735.0
	for side: int in [1, -1]:
		draw_set_transform(Vector2(0 if side == 1 else _plan.width, 0), 0, Vector2(side, 1))
		draw_rect(Rect2(-155, -16, 158, CURB + 16), Color("140e14"))
		var panel := PackedVector2Array([Vector2(-145, -208), Vector2(6, -12), Vector2(6, CURB + 5), Vector2(-145, end + 41)])
		var uv := PackedVector2Array([Vector2(0.23, 0.05), Vector2(0.84, 0.05),
			Vector2(0.84, 0.98), Vector2(0.23, 0.98)])
		draw_polygon(panel, PackedColorArray([Color("433042"), Color("876061"), Color("674453"), Color("241929")]), uv, ANNEX)
		for i in 18:
			draw_rect(Rect2(-150, -12, 266 - i * 11, end + 25), Color(0.08, 0.03, 0.07, 0.072))
		draw_texture_rect_region(ANNEX, Rect2(-3, -10, JAMB + 4, 487),
			Rect2(0, 0, 132, 1254), Color("977f85"))
		var skirting := PackedVector2Array([Vector2(-144, end - 7), Vector2(-3, 446), Vector2(JAMB, 468), Vector2(-83, end)])
		var grain := PackedVector2Array([Vector2(0.08,0.68), Vector2(0.23,0.68),
			Vector2(0.23,0.714), Vector2(0.08,0.714)])
		draw_polygon(skirting, PackedColorArray([Color("493343")]), grain, _ground if _ground else ANNEX)
	draw_set_transform(Vector2.ZERO)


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


func _shade(top: float, bottom: float, a: Color, b: Color) -> void:
	var right := _plan.width + 140.0
	draw_polygon(PackedVector2Array([Vector2(-140, top), Vector2(right, top),
		Vector2(right, bottom), Vector2(-140, bottom)]), PackedColorArray([a, a, b, b]))

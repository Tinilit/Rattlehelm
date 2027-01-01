extends Node2D
## The party shares one hall for the entire run. Only its painting changes.
const Backdrop := preload("res://game/depth_backdrop.gd")
const Contracts := preload("res://game/guild_contracts.gd")
const Plan := preload("res://game/depth_room.gd")
const DOOR := preload("res://content/rooms/guild/watchman.png")
const CONTRACTS := preload("res://content/contracts/board.png")
const PACK := preload("res://content/rooms/guild/pack.png")
const BASKET := preload("res://content/rooms/guild/basket.png")
const ANNEX := preload("res://content/rooms/guild/annex.png")
const PAVING := preload("res://content/rooms/guild/paving.png")
const SITES := [Vector2(570, 451), Vector2(164, 446)]

# Only the chosen wall is resident. The floor and doorway stay at the
# same scale and meet at the same curb, regardless of the wall painting.
const HALLS := [
	"hearth", "arcade", "tower", "harbour", "maps",
	"mill", "hunters", "courtyard", "cellar", "chapel",
]
const WALL := Rect2(43, 126, 722, Backdrop.CURB - 125)
const FLOOR := Rect2(-10, Backdrop.CURB, 1300, 730 - Backdrop.CURB)
const BOARD_RECT := Rect2(Contracts.BOARD.x - 109, Backdrop.CURB - 195, 218, 218)
var index := -1
var _art: Texture2D
var _light := GradientTexture2D.new()


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_light.fill = GradientTexture2D.FILL_RADIAL
	_light.fill_from = Vector2(0.5, 0.5)
	_light.fill_to = Vector2(1, 0.5)
	_light.gradient = Gradient.new()
	_light.gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	_light.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])


func start_run(run_seed: int) -> void:
	# Draw from the other nine after a wipe, without changing the combat RNG.
	if index < 0:
		index = posmod(run_seed, HALLS.size())
	else:
		index = (index + 1 + posmod(run_seed, HALLS.size() - 1)) % HALLS.size()
	_art = load("res://content/rooms/guild/%s.png" % HALLS[index])
	queue_redraw()


func _draw() -> void:
	if _art == null:
		return
	var curb := Backdrop.CURB
	var hall: String = HALLS[index]
	# Keep the furniture at the guard's scale. Frame the wall with the
	# annex's posts and beams, leaving the upper rafters behind the HUD.
	var wood := Color("ad9ea5")
	for x in [-10, 764]:
		draw_texture_rect_region(ANNEX, Rect2(x, -10, 54, curb + 11),
			Rect2(0, 377, 132, 877), wood)
	# The board stands against the planks to the right of the watchman's hut.
	draw_texture_rect_region(ANNEX, Rect2(817, -10, 473, curb + 11),
		Rect2(312, 0, 942, 1254), wood)
	for i in 2:
		draw_texture_rect_region(ANNEX, Rect2(43 + i * 361, -10, 362, WALL.position.y + 11),
			Rect2(129, 100, 1096, 358), Color("716476"))
	# End the chart room at its lower shelf, above the extra row of crates.
	var source := Rect2(Vector2.ZERO, _art.get_size())
	if hall == "maps":
		source.size.y = 814
	draw_texture_rect_region(_art, WALL, source, Color("c4bbc3"))
	_fade(curb - 13, curb, Color("12091200"), Color("12091250"))
	_floor(hall)
	var jamb := Rect2(Plan.YARD_HOUSE.x - 66, Backdrop.DOOR_CROWN - 8, 132, curb - Backdrop.DOOR_CROWN + 13)
	_prop(DOOR, jamb, Color("c4afb0"))
	_prop(CONTRACTS, BOARD_RECT, Color.WHITE)
	_prop(PACK, Rect2(SITES[0] - Vector2(29, 35), Vector2(58, 65)), Color("eedbd3"))
	_prop(BASKET, Rect2(SITES[1] - Vector2(28, 31), Vector2(56, 65)), Color("eedbd3"))


func _floor(hall: String) -> void:
	var daylight := hall in ["arcade", "harbour", "courtyard"]
	var tint := Color("efded0") if daylight else Color("d8c1bb")
	draw_texture_rect(PAVING, FLOOR, false, tint)
	# Contact shadow along the wall and falloff towards the near edge.
	var y := FLOOR.position.y
	_fade(y, y + 25, Color("110d1ac4"), Color("110d1a00"))
	_fade(y + 94, FLOOR.end.y, Color("100d1800"), Color("100d1859"))
	match hall:
		"cellar":
			draw_texture_rect(_light, Rect2(201, y - 15, 191, 73), false, Color("617eff6b"))
			draw_texture_rect(_light, Rect2(574, y - 18, 234, 94), false, Color("718eff46"))
			draw_texture_rect(_light, Rect2(324, y - 13, 232, 97), false, Color("ff9a322e"))
		"hearth", "chapel":
			var x := 490 if hall == "hearth" else 404
			draw_texture_rect(_light, Rect2(x - 242, y - 88, 484, 236), false, Color("ff902f56"))
		"tower", "arcade", "courtyard", "harbour":
			draw_texture_rect(_light, Rect2(190, y - 43, 737, 222), false, Color("ffe3ac25"))
		_:
			draw_texture_rect(_light, Rect2(30, y - 42, 434, 163), false, Color("ffad4c31"))
	draw_texture_rect(_light, Rect2(774, y - 24, 249, 95), false, Color("ff9f3e3e"))


func _fade(top: float, bottom: float, a: Color, b: Color) -> void:
	var left := FLOOR.position.x
	var right := FLOOR.end.x
	draw_polygon(PackedVector2Array([Vector2(left, top), Vector2(right, top),
		Vector2(right, bottom), Vector2(left, bottom)]), PackedColorArray([a, a, b, b]))


func _prop(texture: Texture2D, rect: Rect2, tint: Color) -> void:
	draw_set_transform(Vector2(rect.get_center().x, rect.end.y - 2), 0, Vector2(1, 0.16))
	draw_circle(Vector2.ZERO, rect.size.x * 0.57, Color("1a0d1477"))
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect(texture, Rect2(rect.position + Vector2(-3, 2), rect.size), false, Color("1a0d1499"))
	draw_texture_rect(texture, rect, false, tint)

extends Node2D
## The party shares one hall for the entire run. Only its painting changes.
const Backdrop := preload("res://game/depth_backdrop.gd")
const Plan := preload("res://game/depth_room.gd")
const DOOR := preload("res://content/rooms/guild/watchman.png")
const PACK := preload("res://content/rooms/guild/pack.png")
const BASKET := preload("res://content/rooms/guild/basket.png")
const SITES := [Vector2(570, 451), Vector2(164, 446)]

# Source pixels just beyond the last wall post and at the first row
# of flagstones. Align those landmarks to the same walkable area in all halls.
const HALLS := [
	["hearth", 884, 412], ["arcade", 884, 404],
	["tower", 855, 410], ["harbour", 864, 406],
	["maps", 930, 416], ["mill", 930, 410],
	["hunters", 931, 438], ["courtyard", 874, 413],
	["cellar", 878, 405], ["chapel", 878, 400],
]
var index := -1
var _art: Texture2D


func start_run(run_seed: int) -> void:
	# Draw from the other nine after a wipe, without changing the combat RNG.
	if index < 0:
		index = posmod(run_seed, HALLS.size())
	else:
		index = (index + 1 + posmod(run_seed, HALLS.size() - 1)) % HALLS.size()
	_art = load("res://content/rooms/guild/%s.png" % HALLS[index][0])
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	queue_redraw()


func _draw() -> void:
	if _art == null:
		return
	var post: int = HALLS[index][1]
	var sill: int = HALLS[index][2]
	# Keep a small bleed behind the camera during hit shake. The right
	# section is bare masonry for the two independently interactive doors.
	var tint := Color("cec5ca")
	var curb := Backdrop.CURB
	# Lower the trophies under the training HUD, using the hall's own
	# oak lintel to continue the ceiling above the hunters' wall.
	var top := -10
	if HALLS[index][0] == "hunters":
		top = 85
		draw_texture_rect_region(_art, Rect2(-10, -10, 842, top + 11),
			Rect2(918, 99, 288, 96), Color("928799"))
	draw_texture_rect_region(_art, Rect2(-10, top, 842, curb - top + 1),
		Rect2(0, 0, post + 1, sill + 1), tint)
	draw_texture_rect_region(_art, Rect2(831, -10, 624, curb + 11),
		Rect2(post, 0, _art.get_width() - post, sill + 1), tint)
	draw_texture_rect_region(_art, Rect2(-10, curb, 1300, 730 - curb),
		Rect2(0, sill, _art.get_width(), _art.get_height() - sill), tint)
	var jamb := Rect2(Plan.YARD_HOUSE.x - 66, Backdrop.DOOR_CROWN - 8, 132, curb - Backdrop.DOOR_CROWN + 13)
	_prop(DOOR, jamb, Color("c4afb0"))
	_prop(PACK, Rect2(SITES[0] - Vector2(29, 35), Vector2(58, 65)), Color("eedbd3"))
	_prop(BASKET, Rect2(SITES[1] - Vector2(28, 31), Vector2(56, 65)), Color("eedbd3"))


func _prop(texture: Texture2D, rect: Rect2, tint: Color) -> void:
	draw_set_transform(Vector2(rect.get_center().x, rect.end.y - 2), 0, Vector2(1, 0.16))
	draw_circle(Vector2.ZERO, rect.size.x * 0.57, Color("1a0d1477"))
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect(texture, Rect2(rect.position + Vector2(-3, 2), rect.size), false, Color("1a0d1499"))
	draw_texture_rect(texture, rect, false, tint)

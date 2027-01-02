extends RefCounted
## Each street loads its own sequence of full-resolution backgrounds.
## The four side rooms still share their original interior atlas.
const CURB := 461.0
const FLOOR := preload("res://content/contracts/floor.png")
const TILE := preload("res://game/chasm.gd").TILE
# Only the two tree trunks from the trim atlas belong on the open hillside.
const TREE_CENTRES := [157, 470]
const AUTUMN := [5, 6, 10, 11]
const WICKET_SIZE := Vector2(244, 223)
const STONE_TINT := [Color("c5ceef"), Color("d1c6e3"), Color("b9d6e3"), Color("c0b8dc")]
# Mortar joints along the straight back lip of the three pit paintings.
# Keep the iron grate out of the short corner and side pieces.
const PIT_ART := [1, 1, 0, 2]
const JOINTS := [
	[223, 289, 367, 446, 497, 591, 737, 857, 972, 1046, 1162, 1274, 1367, 1487, 1563],
	[189, 347, 447, 538, 610, 802, 912, 1051, 1177, 1261, 1393, 1519, 1624, 1751, 1875],
	[176, 312, 391, 483, 556, 682, 819, 965, 1096, 1250, 1397, 1559, 1636, 1732, 1804],
]
var wall: Texture2D
var pit: Texture2D
var variant: int
var ground: int
var _panels: Array[Texture2D] = []
var _trees: Texture2D
var _wicket: Texture2D
var _paving: Texture2D


func _init(plan) -> void:
	if plan.indoors:
		variant = 2 if plan.church else (plan.painting_id - 1) % 4
		wall = load("res://content/contracts/views17.png")
		return
	ground = (plan.painting_id - 1) / 4
	pit = load("res://content/contracts/pit%d.png" % PIT_ART[ground])
	_paving = load("res://content/contracts/paving.png")
	_trees = load("res://content/contracts/piers.png")
	if plan.merchant_house:
		_wicket = load("res://content/contracts/wicket.png")
	for panel in plan.burial_panels:
		_panels.append(load("res://content/contracts/views%d.png" % panel))


# Sample individual wall bays from the four illustrations, omitting the
# painted doors. The single playable arch occupies the centre. Dimensions
# here are in a 550 x 275 design grid per painting, at the guard's scale.
# The keeper's shovel spans 116 units, a counter 78, a full guard about 156.
const BAY_ART := [
	# Outer left, inner left, inner right, outer right (painting, from, to).
	[[1, 3, 151], [0, 4, 240], [0, 367, 546], [3, 370, 546]],
	[[3, 3, 163], [1, 3, 189], [1, 333, 546], [0, 393, 546]],
	[[3, 380, 546], [2, 4, 197], [2, 338, 546], [0, 393, 546]],
	[[0, 394, 546], [3, 4, 180], [3, 314, 546], [1, 4, 151]],
]
const ANNEX := preload("res://content/rooms/guild/annex.png")


func _refuge(canvas: Node2D, centre: float) -> void:
	var timber := Color("966f63")
	var eaves := CURB - 269
	var beam := Rect2(129, 100, 1096, 358)
	for i in 3:
		canvas.draw_texture_rect_region(ANNEX, Rect2(i * 344, -4, 345, eaves + 7), beam, Color("6a5160"))
	canvas.draw_texture_rect_region(ANNEX, Rect2(centre - 150, eaves, 300, 270),
		Rect2(292, 380, 755, 870), Color("836168"))
	var panels: Array = BAY_ART[variant]
	for side in [-1, 1]:
		var inner: Array = panels[1 if side < 0 else 2]
		var outer: Array = panels[0 if side < 0 else 3]
		var seam: float = centre + side * (122 + inner[2] - inner[1])
		var edge: float = centre + side * (centre - 38)
		_bay(canvas, inner, centre + side * 122, seam, Color("dbcbc1"))
		_bay(canvas, outer, seam, edge, Color("b9a5a3"))
		canvas.draw_texture_rect_region(ANNEX, Rect2(seam - 12, -6, 24, CURB + 8),
			Rect2(0, 0, 132, 1254), timber)
	canvas.draw_texture_rect_region(ANNEX, Rect2(25, eaves - 17, centre * 2 - 50, 24),
		Rect2(156, 281, 892, 72), timber)
	canvas._shade(eaves, eaves + 45, Color("190e15a0"), Color("190e1500"))


func _bay(canvas: Node2D, panel: Array, start: float, end: float, tint: Color) -> void:
	var tile := wall.get_size() / 2
	var scale := tile / Vector2(550, 275)
	var origin := Vector2(panel[0] % 2, panel[0] / 2) * tile
	var source := Rect2(origin + Vector2(panel[1], 4) * scale, Vector2(panel[2] - panel[1], 267) * scale)
	var target := Rect2(minf(start, end), CURB - 267, absf(end - start), 268)
	canvas.draw_texture_rect_region(wall, target, source, tint)


# The marker and the painted handles follow the same entrance, even when
# the room is wider or narrower than the neighboring stretch of path.
static func gate_rect(plan) -> Rect2:
	if not plan.cemetery or plan.indoors or not plan.merchant_house:
		return Rect2()
	return Rect2(Vector2(plan.house.x - WICKET_SIZE.x * 0.5, CURB + 9 - WICKET_SIZE.y), WICKET_SIZE)


func _street(canvas: Node2D, plan) -> void:
	var span := float(plan.width) / _panels.size()
	var autumn: bool = plan.painting_id in AUTUMN
	var tint := Color("c8b2b7") if autumn else Color("b4b9d0")
	for i in _panels.size():
		# Keep the stones round on long streets. Crop sky at the top when
		# the panel is wider, and trees at the edges when it is narrower.
		var art := _panels[i]
		var target := Rect2(i * span, 76, span + 1, CURB - 75)
		var factor := maxf(target.size.x / art.get_width(), target.size.y / art.get_height())
		var size := target.size / factor
		var origin := (art.get_size() - size) * Vector2(0.5, 1)
		canvas.draw_texture_rect_region(art, target, Rect2(origin, size), tint)
	# Mirror the path across its short edges. The cobbles are smaller
	# than the old indoor floor blocks and share one course under the trees.
	var paving_tint: Color = Color("d4b5ae") if autumn else STONE_TINT[ground]
	for i in ceili(plan.width / 800.0):
		var width := 801.0 if i % 2 == 0 else -801.0
		canvas.draw_texture_rect(_paving, Rect2(i * 800, CURB, width, 480), false, paving_tint)
	canvas._shade(CURB, CURB + 62, Color("100c1bd8"), Color("100c1b00"))
	canvas._shade(CURB + 260, CURB + 500, Color("0d0a1700"), Color("0d0a17c0"))
	for i in range(1, _panels.size()):
		var x := i * span
		var src := Rect2(TREE_CENTRES[int(autumn)] - 151, 0, 302, 1240)
		var w := 113.0 if i % 2 else -125.0
		canvas.draw_texture_rect(canvas._light, Rect2(x - 81, CURB - 10, 162, 32), false, Color("0d0816bb"))
		canvas.draw_texture_rect_region(_trees, Rect2(x - absf(w) * 0.5, 72, w, CURB - 66), src, tint)
	if _wicket:
		var gate := gate_rect(plan)
		canvas.draw_texture_rect(canvas._light, Rect2(plan.house.x - 148, CURB - 15, 296, 37), false, Color("120b1ccb"))
		canvas.draw_texture_rect(_wicket, gate, false, Color("eee1de"))
		for side in [-1, 1]:
			var lamp := Vector2(plan.house.x + side * 84, gate.position.y + 28)
			canvas.draw_texture_rect(canvas._light, Rect2(lamp - Vector2(62, 62), Vector2(124, 124)), false, Color("ff9a394a"))
		canvas.draw_texture_rect(canvas._light, Rect2(plan.house.x - 150, CURB - 9, 300, 132), false, Color("ff963c32"))
	if not plan.pits.is_empty():
		_opening(canvas, plan.pits)


func paint(canvas: Node2D, plan) -> void:
	if not plan.indoors:
		_street(canvas, plan)
		return
	_refuge(canvas, plan.exit.x)
	var floor_source := Rect2(4, 687, 1528, 332)
	# Keep the flagstones in proportion to the guard's boots. Alternate
	# adjacent strips at the edges of the painting to keep the joints aligned.
	for i in range(ceili((plan.width + 280.0) / 1040.0)):
		var w := 1041.0 if i % 2 == 0 else -1041.0
		for row in 2:
			canvas.draw_texture_rect_region(FLOOR, Rect2(i * 1040 - 140, CURB + row * 253, w, 254),
				floor_source, Color("aca1ac"))
	canvas._shade(CURB + 249, CURB + 255, Color("09071600"), Color("090716d8"))
	canvas._shade(CURB + 255, CURB + 258, Color("090716d8"), Color("09071600"))
	canvas._shade(CURB, CURB + 54, Color("0e0715d0"), Color("0e071500"))
	canvas._shade(CURB + 247, CURB + 500, Color("09071600"), Color("090716df"))
	canvas._frame_room()


# Follow the outer edges of joined rows. Keeping the geometry here and
# cutting from the painted rim gives inside bends and outside corners a
# continuous course of stones without seams across the dark shaft.
func _opening(canvas: Node2D, gaps: Array[Rect2]) -> void:
	var first := 0
	for i in gaps.size():
		if i + 1 < gaps.size() and gaps[i].end.y == gaps[i + 1].position.y \
				and gaps[i].position.x < gaps[i + 1].end.x and gaps[i].end.x > gaps[i + 1].position.x:
			continue
		var outline := PackedVector2Array()
		for row in range(first, i + 1):
			var edge := gaps[row]
			outline.append(Vector2(edge.end.x, edge.position.y))
			if row == i or edge.end.x != gaps[row + 1].end.x:
				outline.append(edge.end)
		for row in range(i, first - 1, -1):
			var edge := gaps[row]
			outline.append(Vector2(edge.position.x, edge.end.y))
			if row == first or edge.position.x != gaps[row - 1].position.x:
				outline.append(edge.position)
		_lining(canvas, outline)
		first = i + 1


func _lining(canvas: Node2D, tiles: PackedVector2Array) -> void:
	var rim := PackedVector2Array()
	for i in tiles.size():
		var tile := tiles[i]
		var before := tile.direction_to(tiles[i - 1])
		var after := tile.direction_to(tiles[(i + 1) % tiles.size()])
		if before.dot(after) > -0.99:
			var bevel := 11 + posmod(i * 7, 8)
			rim.append(tile + before * bevel)
			rim.append(tile + after * bevel)
		else:
			rim.append(tile)
	var outside := PackedVector2Array()
	var depth := PackedVector2Array()
	for i in rim.size():
		var prev := rim[i - 1].direction_to(rim[i])
		var next := rim[i].direction_to(rim[(i + 1) % rim.size()])
		var normal := (prev + next).orthogonal() / (1 + prev.dot(next))
		outside.append(rim[i] + normal * (14 + posmod(i * 3, 4)))
		depth.append(rim[i] - normal * 14 + Vector2.DOWN * 36)
	canvas.draw_colored_polygon(outside, Color("060411"))
	var border := outside.duplicate()
	border.append(outside[0])
	canvas.draw_polyline(border, Color("110c18ab"), 6.0, true)
	# The interior is behind the lower lip. Taper the visible rear wall
	# into shadow, using the lit niches near either end of the painting.
	const DIM := Color("9189c000")
	for i in rim.size():
		var a := rim[i - 1]
		var b := rim[i]
		if b.x < a.x:
			continue
		# Sample at a fixed scale, allowing the niches to run into the
		# painted darkness on wide spans. The side walls sit in shade.
		var side := b.x == a.x
		var light := Color("655b74") if side else Color("fff8f4")
		var span := a.distance_to(b) * (0.0012 if side else 0.00145)
		var edge := 0.10 + posmod(i * 7, 5) * 0.009
		var u := edge if i % 5 < 3 else 1.0 - edge - span
		var top := 0.38 if ground == 2 else 0.30
		canvas.draw_polygon([a, b, depth[i], depth[i - 1]], [light, light, DIM, DIM],
			[Vector2(u, top), Vector2(u + span, top), Vector2(u + span, 0.72), Vector2(u, 0.72)], pit)
	var lip := rim.duplicate()
	lip.append(lip[0])
	canvas.draw_polyline(lip, Color("090713bf"), 4.0, true)
	var joints: Array = JOINTS[PIT_ART[ground]]
	var crown := 0.01 if ground == 3 else 0.05
	var base := 0.27 if ground == 3 else 0.335
	for i in rim.size():
		var a := rim[i - 1]
		var b := rim[i]
		# Pick whole stones close to the target length. Include both
		# edges when sizing the trapezoid around a bend.
		var length := 0.5 * (a.distance_to(b) + outside[i - 1].distance_to(outside[i]))
		var span := length / TILE * 230.0
		var limit := joints.size() - 2
		while limit > 0 and joints.back() - joints[limit] < span:
			limit -= 1
		var first := posmod(hash(Vector2i(a)), limit + 1)
		var last := first + 1
		while last < joints.size() - 1 and (joints[last] + joints[last + 1]) * 0.5 - joints[first] < span:
			last += 1
		var u := float(joints[first]) / pit.get_width()
		var v := float(joints[last]) / pit.get_width()
		var tint := Color.WHITE if b.x >= a.x else Color("c4b4c3")
		canvas.draw_polygon([outside[i - 1], outside[i], b, a], [tint],
			[Vector2(u, crown), Vector2(v, crown), Vector2(v, base), Vector2(u, base)], pit)

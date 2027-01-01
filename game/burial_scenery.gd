extends RefCounted
## Each atlas contains a quartet of neighbouring paintings. Load only the
## current quartet, then draw the other views as wings of the same area.
const CURB := 461.0
const ENTRY := preload("res://content/rooms/guild/watchman.png")
const FLOOR := preload("res://content/contracts/floor.png")
const TILE := preload("res://game/chasm.gd").TILE
var wall: Texture2D
var pit: Texture2D
var variant: int
var ground: int


func _init(id: int) -> void:
	var group := (id - 1) / 4
	variant = (id - 1) % 4
	wall = load("res://content/contracts/views%d.png" % (1 + group * 4))
	ground = 0 if group < 2 else (1 if group == 2 else 2)
	if group < 4:
		pit = load("res://content/contracts/pit%d.png" % [1, 1, 0, 2][group])


func _section(index: int) -> Rect2:
	var size := wall.get_size() * 0.5
	return Rect2(Vector2(index % 2, index / 2) * size, size).grow(-5)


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


func paint(canvas: Node2D, plan) -> void:
	if plan.indoors:
		_refuge(canvas, plan.exit.x)
	else:
		var width := float(plan.width)
		var bays := maxi(2, roundi(width / 855.0))
		var span := width / bays
		for i in bays:
			var src := _section((i + variant) % 4)
			canvas.draw_texture_rect_region(wall, Rect2(i * span, 40, span + 1, CURB - 39), src, Color("b3b2cb"))
			if i:
				# A stone pier separates scenes at each bay, hiding the atlas join.
				var x := i * span
				canvas.draw_rect(Rect2(x - 21, 36, 42, CURB - 36), Color("16122177"))
				for j in 14:
					var brick := Rect2(x - 15, CURB - (j + 1) * 31, 30, 31)
					canvas.draw_texture_rect_region(FLOOR, brick, Rect2(172 + j % 4 * 166, 347, 65, 40), Color("68627a"))
					canvas.draw_rect(brick, Color("181322"), false, 1.5)
		if not plan.house.is_zero_approx():
			canvas.draw_texture_rect(ENTRY, Rect2(plan.house.x - 72, CURB - 212, 144, 220), false)
	var floor_source := Rect2(4, ground * 342 + 3, 1528, 332)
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
	if plan.indoors:
		canvas._frame_room()
	elif not plan.pits.is_empty():
		_opening(canvas, plan.pits)


# Follow the outer edges of joined rows. Keeping the geometry here and
# cutting from the painted rim gives inside bends and outside corners a
# continuous course of stones without seams across the dark shaft.
func _opening(canvas: Node2D, gaps: Array[Rect2]) -> void:
	var first := 0
	for i in gaps.size():
		if i + 1 < gaps.size() and gaps[i].end.y == gaps[i + 1].position.y:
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
		depth.append(rim[i] - normal * 11 + Vector2.DOWN * 31)
	canvas.draw_colored_polygon(outside, Color("080511"))
	var border := outside.duplicate()
	border.append(outside[0])
	canvas.draw_polyline(border, Color("110c18ab"), 6.0, true)
	# The interior is behind the lower lip. Taper the visible rear wall
	# into shadow, using the lit niches near either end of the painting.
	const DIM := Color("dad5f811")
	for i in rim.size():
		var a := rim[i - 1]
		var b := rim[i]
		if b.x < a.x:
			continue
		var u := 0.118 if i % 5 < 3 else 0.83
		var v := u + minf(0.088, a.distance_to(b) * 0.0016)
		canvas.draw_polygon([a, b, depth[i], depth[i - 1]], [Color("fff6ed"), Color("fff6ed"), DIM, DIM],
			[Vector2(u, 0.27), Vector2(v, 0.27), Vector2(v, 0.73), Vector2(u, 0.73)], pit)
	for i in rim.size():
		var a := rim[i - 1]
		var b := rim[i]
		var u := 0.102 + posmod(i * 5, 11) * 0.06
		var v := u + a.distance_to(b) / TILE * 0.125
		var tint := Color.WHITE if b.x >= a.x else Color("c4b4c3")
		canvas.draw_polygon([outside[i - 1], outside[i], b, a], [tint],
			[Vector2(u, 0.02), Vector2(v, 0.02), Vector2(v, 0.35), Vector2(u, 0.35)], pit)

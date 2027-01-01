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


func paint(canvas: Node2D, plan) -> void:
	if plan.indoors:
		var dst := Rect2(-140, -8, 1312, CURB + 9)
		canvas.draw_texture_rect_region(wall, dst, _section(variant), Color("d5c9c1"))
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
	for gap: Rect2 in plan.pits:
		_opening(canvas, gap)


# Keep the end caps intact, repeating a 72-unit run of the central stone
# courses for every extra tile. One continuous fall area spans all joins.
func _opening(canvas: Node2D, gap: Rect2) -> void:
	var size := pit.get_size()
	var y := gap.position.y - 35.0
	var height := gap.size.y + 59.0
	var cap := size.x * 0.15
	var span := size.x * 0.10
	var n := roundi(gap.size.x / TILE)
	canvas.draw_rect(gap, Color("0c0711"))
	# The smallest gap consists of two facing end pieces. Each includes
	# a full tile inside the opening and the bevel outside the fall zone.
	canvas.draw_texture_rect_region(pit, Rect2(gap.position.x - 39, y, TILE + 40, height), Rect2(0, 0, cap, size.y))
	for i in n - 2:
		var src := Rect2(cap + (i % 7) * span, 0, span, size.y)
		canvas.draw_texture_rect_region(pit, Rect2(gap.position.x + TILE * (i + 1), y, TILE + 1, height), src)
	canvas.draw_texture_rect_region(pit, Rect2(gap.end.x - TILE, y, TILE + 39, height), Rect2(size.x - cap, 0, cap, size.y))

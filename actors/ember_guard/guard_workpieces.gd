extends Node2D
## Small crafting props sit above the supporting palm and below the working fingers.

enum Kind { GEAR, SPOOL, STRAP, LOCK, SCROLL, POTION, RING, FLINTLOCK, HERBS, COMPASS, COUNT }

const INK := Color("261a1e")
const BRASS := Color("e6a543")
const GOLD := Color("ffe392")
const BRONZE := Color("915024")
const STEEL := Color("a5becc")
const PALE := Color("f3fcff")
const BLUE := Color("48d4ff")

var item := Kind.GEAR


func fit(rig: Node2D, pose: Dictionary) -> void:
	var weight: float = pose.get(&"craft_weight", 0.0)
	visible = weight > 0.0
	if not visible:
		return
	var selected: int = pose.get(&"craft_item", Kind.GEAR)
	if selected != item:
		item = selected as Kind
		queue_redraw()
	var palm: Vector2 = rig.get_grip_point(&"far").global_position
	var turn := deg_to_rad(pose.far_hand_deg + 38.0)
	var center := rig.to_local(palm) + Vector2(1, -5.5).rotated(turn)
	var roll := turn * 2.5 if item == Kind.GEAR else turn
	global_transform = rig.global_transform * Transform2D(roll, center)
	modulate.a = weight


func _draw() -> void:
	# Two drawing units per game pixel, with the palm contact near y = 10.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * 0.5)
	match item:
		Kind.GEAR: _gear()
		Kind.SPOOL: _spool()
		Kind.STRAP: _strap()
		Kind.LOCK: _lock()
		Kind.SCROLL: _scroll()
		Kind.POTION: _potion()
		Kind.RING: _ring()
		Kind.FLINTLOCK: _flintlock()
		Kind.HERBS: _herbs()
		Kind.COMPASS: _compass()


func _gear() -> void:
	var rim := PackedVector2Array()
	for tooth in 8:
		var angle := tooth * TAU / 8.0
		rim.append(Vector2.from_angle(angle - 0.25) * 9)
		rim.append(Vector2.from_angle(angle - 0.18) * 13)
		rim.append(Vector2.from_angle(angle + 0.18) * 13)
		rim.append(Vector2.from_angle(angle + 0.25) * 9)
	draw_colored_polygon(rim, BRASS)
	rim.append(rim[0])
	draw_polyline(rim, INK, 1.8, true)
	for tooth in 8:
		var ray := Vector2.from_angle(tooth * TAU / 8.0)
		draw_line(ray * 9, ray * 12, GOLD if ray.y <= 0 else BRONZE, 1.9, true)
	draw_arc(Vector2.ZERO, 7, PI, TAU, 12, GOLD, 2.0, true)
	draw_arc(Vector2.ZERO, 7, 0, PI, 12, BRONZE, 2.0, true)
	_disc(0, 0, 5.5, INK)
	_disc(0, 0, 4, Color("2280a5"))
	_disc(0, -0.7, 3.2, BLUE)
	_disc(-1, -1, 1.7, PALE)


func _spool() -> void:
	_shape(BRONZE, [-12,-10, 12,-10, 12,-6, 8,-5, 8,5, 12,6, 12,10, -12,10, -12,6, -8,5, -8,-5, -12,-6])
	_shape(Color("ad4123"), [-9,-6, 9,-6, 9,6, -9,6], 1.5)
	for y in [-4, 0, 4]:
		_line(Color("fb8544"), 2.6, [-8,y+1, 8,y-1])
		_line(GOLD, 2.0, [-5,y+0.5, 0,y])
		_line(Color("cc542c"), 2.0, [4,y-0.5, 8,y-1])
	_line(BRASS, 2, [-11,-8, 10,-8])
	_line(BRASS, 2, [-10,8, 6,8])
	_line(INK, 3.5, [8,-4, 14,-1, 13,4, 16,7])
	_line(Color("ee8246"), 2, [7,-4, 14,-1, 13,4, 16,7])


func _strap() -> void:
	_shape(Color("8b4226"), [-15,-6, 11,-6, 16,0, 11,7, -15,7])
	_line(Color("c47441"), 2, [-14,-4, 9,-4, 13,0])
	_line(Color("552a21"), 2, [-14,5, 10,5, 14,1])
	_line(INK, 6.5, [6,8, -5,8, -5,-8, 7,-8, 7,8, 6,8])
	_line(BRASS, 3.4, [6,8, -5,8, -5,-8, 7,-8, 7,8, 6,8])
	_line(BRONZE, 1.5, [7,4, 7,8, -1,8])
	_line(GOLD, 2.0, [-5,3, -5,-8, 6,-8])
	_disc(2, 0, 2, INK)
	_line(GOLD, 2.2, [2,0, 8,0])
	_disc(-11, 0, 1.4, INK)


func _lock() -> void:
	for width in [7, 3]:
		var color := INK if width == 7 else STEEL
		draw_arc(Vector2(-2,-5), 5, PI, TAU, 14, color, width, true)
		_line(color, width, [-7,-5, -7,-2])
		_line(color, width, [3,-5, 3,-2])
	_shape(BRASS, [-11,-4, 7,-4, 7,7, 4,10, -8,10, -11,7])
	_shape(Color("ac6023"), [-9,8, 6,3, 6,6, 4,9, -8,9], 0)
	_line(GOLD, 2, [-9,5, -9,-2, 6,-2])
	_disc(-2, 1, 2.3, INK)
	_line(INK, 2.7, [-2,1, -2,7])
	_shape(STEEL, [8,9, 12,-4, 15,-4, 13,3, 16,4, 14,9], 1.7)
	_disc(14, -5, 4.7, INK)
	_disc(14, -5, 3, GOLD)
	_disc(14, -5, 1.5, INK)


func _scroll() -> void:
	_shape(Color("ebc77b"), [-14,-6, 11,-8, 14,-5, 14,5, 11,7, -14,6])
	_line(Color("fff1bd"), 3, [-12,-3, 11,-5])
	_line(Color("ae7036"), 2, [-12,4, 10,4])
	_shape(Color("af743e"), [10,-4, 12,-7, 14,-5, 14,4, 12,6, 10,4], 1.4)
	_line(INK, 1.3, [12,4, 12,-1])
	_shape(Color("ae2430"), [-3,-7, 3,-7, 3,5, 6,11, 1,9, -3,12], 1.4)
	_disc(0, 1, 5.5, Color("621723"))
	_disc(0, 0, 4.3, Color("ea3833"))
	draw_arc(Vector2.ZERO, 3.5, 0, PI, 10, Color("a82125"), 1.3, true)
	_disc(-1, -1, 1.7, GOLD)


func _potion() -> void:
	_shape(Color("c47b3b"), [-4,-16, 4,-16, 3,-10, -3,-10])
	_line(GOLD, 1.4, [-3,-14, 1,-14])
	_shape(Color("9fdfec"), [-5,-11, 5,-11, 5,-6, 10,-1, 10,6, 6,10, -6,10, -10,6, -10,-1, -5,-6])
	_shape(Color("bc2367"), [-8,-1, -1,0, 8,-2, 8,5, 5,8, -5,8, -8,5], 0)
	_shape(Color("83154b"), [-6,7, 4,4, 8,0, 8,5, 5,8, -5,8], 0)
	_line(Color("ff6590"), 2.5, [-8,0, 0,1, 8,-1])
	_line(PALE, 2.4, [-6,4, -6,0, -3,-3])
	_disc(2, 2.5, 1.2, Color("ffb1be"))
	_line(PALE, 1.7, [-4,-9, 3,-9])


func _ring() -> void:
	draw_circle(Vector2.ZERO, 8, INK, false, 8.5, true)
	draw_circle(Vector2.ZERO, 8, STEEL, false, 5, true)
	draw_arc(Vector2.ZERO, 9.2, 0, PI, 16, Color("536482"), 2, true)
	draw_arc(Vector2.ZERO, 8.7, PI, TAU, 16, PALE, 2, true)
	_shape(Color("24487b"), [6,-8, 14,-2, 10,7, 3,5, 2,-3])
	_line(PALE, 1.5, [3,-3, 6,-6, 10,-4])
	_line(BLUE, 1.9, [5,-1, 8,-4, 8,4])
	_line(BLUE, 1.9, [8,1, 11,-2])


func _flintlock() -> void:
	_shape(STEEL, [-12,-3, -6,-9, -9,-12, -7,-15, -1,-13, 1,-8, -4,-1])
	_shape(Color("658096"), [4,-1, 9,-11, 14,-11, 12,-7, 9,-6, 9,0])
	_line(PALE, 2, [-6,-11, -3,-10, -2,-8])
	_line(STEEL, 1.7, [7,-4, 10,-9, 12,-9])
	_shape(BRASS, [-15,-3, 13,-3, 16,1, 12,6, -7,8, -15,4])
	_line(GOLD, 2.2, [-11,-1, 12,-1])
	_disc(-5, 1, 5.7, INK)
	_disc(-5, 1, 4.0, STEEL)
	draw_arc(Vector2(-5, 1), 3.5, PI, TAU, 12, PALE, 1.6, true)
	_disc(-5, 1, 1.6, INK)
	_line(BRONZE, 2, [1,4, 10,3])
	_disc(10, 1, 1.8, INK)


func _herbs() -> void:
	_line(INK, 6, [-11,9, 4,-3])
	_line(Color("88ad46"), 3.5, [-11,9, 4,-3])
	_shape(Color("689847"), [-3,2, -7,-7, -4,-16, 2,-10, 3,-4, 9,-2, 15,3, 6,6])
	_line(Color("afcf66"), 1.5, [-4,-12, -2,-5, 0,0, 9,3])
	_shape(Color("9ecd49"), [-3,3, 1,-8, 12,-13, 12,-6, 8,0])
	_line(Color("e5f796"), 1.6, [0,0, 8,-8])
	_line(INK, 7, [-9,0, -2,9])
	_line(Color("d4482e"), 4.8, [-9,0, -2,9])
	_line(GOLD, 1.8, [-9,0, -2,9])


func _compass() -> void:
	_shape(BRASS, [-9,-7, -6,-13, 1,-16, 7,-14, 10,-9, 9,-4, -8,-4])
	_line(BRONZE, 2, [-6,-7, -4,-11, 2,-13, 6,-11])
	_disc(0, 1, 11.5, INK)
	_disc(0, 1, 9.8, BRASS)
	draw_arc(Vector2(0,1), 9, PI, TAU, 16, GOLD, 1.8, true)
	_disc(0, 1, 8, Color("53312b"))
	_disc(0, 1, 6.8, Color("fff1c8"))
	for ray: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		draw_line(Vector2(0, 1) + ray * 5, Vector2(0, 1) + ray * 7, BRONZE, 1.3, true)
	_shape(Color("db302c"), [-2,0, 6,-5, 2,3], 0)
	_shape(Color("214268"), [-2,0, 2,3, -6,7], 0)
	_disc(0, 1, 1.45, INK)


func _disc(x: float, y: float, radius: float, color: Color) -> void:
	draw_circle(Vector2(x, y), radius, color, true, -1.0, true)


func _line(color: Color, width: float, xy: Array) -> void:
	draw_polyline(_points(xy), color, width, true)


func _shape(fill: Color, xy: Array, width := 2.0) -> void:
	var path := _points(xy)
	draw_colored_polygon(path, fill)
	if width > 0.0:
		path.append(path[0])
		draw_polyline(path, INK, width, true)


func _points(xy: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(0, xy.size(), 2):
		points.append(Vector2(xy[i], xy[i+1]))
	return points

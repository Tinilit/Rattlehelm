extends Node2D
## The seams are in the shield's own atlas cell. They stay on the metal
## while the hand turns and become the actual edges of the four fragments.

const DURABILITY := 500
const HUB := Vector2(277, 331)
const SEAMS := [
	[HUB, Vector2(310,304), Vector2(333,308), Vector2(364,254), Vector2(383,261),
		Vector2(394,231), Vector2(457,212), Vector2(461,188), Vector2(502,191), Vector2(556,154)],
	[HUB, Vector2(252,387), Vector2(269,398), Vector2(247,449), Vector2(275,474),
		Vector2(283,510), Vector2(316,519), Vector2(307,548), Vector2(360,565), Vector2(397,610)],
	[HUB, Vector2(230,309), Vector2(217,332), Vector2(166,334), Vector2(137,372),
		Vector2(115,363), Vector2(96,392), Vector2(57,385), Vector2(44,409)],
	[HUB, Vector2(247,269), Vector2(257,251), Vector2(218,222), Vector2(193,157),
		Vector2(207,154), Vector2(171,112), Vector2(182,87), Vector2(154,54)],
]
const FORKS := [
	[Vector2(364,254), Vector2(353,201), Vector2(366,186), Vector2(359,140)],
	[Vector2(247,449), Vector2(192,487), Vector2(196,509), Vector2(163,531)],
	[Vector2(166,334), Vector2(148,282), Vector2(124,285), Vector2(101,237)],
	[Vector2(193,157), Vector2(157,174), Vector2(147,201), Vector2(103,210)],
]
const CORNERS := [Vector2(568,732), Vector2(0,732), Vector2.ZERO, Vector2(568,0)]
const KICKS := [Vector2(161,-104), Vector2(-76,-144), Vector2(-177,-216), Vector2(82,-247)]
var _wear := 0.0
var _age := 0.0
var _floor := 0.0
var _speed := PackedVector2Array()


func mark(hp: int) -> void:
	_wear = 1.0 - float(hp) / DURABILITY
	queue_redraw()


func _draw() -> void:
	if _wear >= 1.0:
		return
	for i in SEAMS.size():
		var growth := clampf(0.22 + 4.0 * _wear - i, 0.0, 1.0)
		if growth > 0.0:
			_crack(SEAMS[i], growth, 9.0 + _wear * 11.0)
		if growth > 0.58:
			_crack(FORKS[i], (growth - 0.58) / 0.42, 7.0)


func _crack(line: Array, growth: float, width: float) -> void:
	var count := growth * (line.size() - 1)
	var path := PackedVector2Array(line.slice(0, floori(count) + 1))
	if path.size() < line.size():
		path.append(path[-1].lerp(line[path.size()], fmod(count, 1.0)))
	# A pale exposed lip on one side, a deep shadow on the other.
	draw_polyline(path, Color("150e13"), width + 6.0, true)
	draw_set_transform(Vector2(-2, 4))
	draw_polyline(path, Color("edbf91"), width, true)
	draw_set_transform(Vector2.ZERO)
	draw_polyline(path, Color("0b0710"), width * 0.83, true)


func shatter(rig: EmberGuard) -> void:
	var sprite := get_parent() as Sprite2D
	var cell := sprite.texture as AtlasTexture
	var frame := global_transform
	reparent(rig)
	top_level = true
	global_transform = frame
	z_index = 2
	_floor = rig.global_position.y
	for i in SEAMS.size():
		var next: Array = SEAMS[(i + 1) % SEAMS.size()]
		var path := PackedVector2Array(SEAMS[i])
		path.append(CORNERS[i])
		path.append_array(PackedVector2Array(next.slice(next.size() - 1, 0, -1)))
		var pivot: Vector2 = (HUB + CORNERS[i]) * 0.5
		var piece := Polygon2D.new()
		piece.polygon = Transform2D(0.0, -pivot) * path
		piece.uv = Transform2D(0.0, cell.region.position) * path
		piece.texture = cell.atlas
		piece.position = pivot
		add_child(piece)
		_speed.append(Vector2(KICKS[i].x * signf(frame.x.x), KICKS[i].y))


func advance(delta: float) -> bool:
	_age += delta
	for i in _speed.size():
		var piece := get_child(i) as Polygon2D
		var velocity := _speed[i]
		velocity.y += 1300.0 * delta
		piece.global_position += velocity * delta
		piece.rotation += delta * velocity.x * 0.036
		var ground := _floor - 10.0 + i * 3.0
		if piece.global_position.y > ground and velocity.y > 0.0:
			piece.global_position.y = ground
			velocity *= Vector2(0.45, -0.29)
			# Flatten parallel to the flagstones even if the shield was
			# mirrored or a shard was spinning end-over-end on impact.
			var rest := -transform.x.angle() * signf(transform.determinant())
			rest += roundf((piece.rotation - rest) / PI) * PI
			piece.rotation = lerp_angle(piece.rotation, rest, 0.67)
			piece.scale.y = maxf(0.27, piece.scale.y * 0.48)
		_speed[i] = velocity
	modulate.a = 1.0 - smoothstep(0.73, 1.07, _age)
	return _age >= 1.07

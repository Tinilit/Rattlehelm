extends Node2D
## A world-space pickup list, advanced by the same clock as damage numbers.

const FONT := preload("res://ui/fonts/InterfaceSans.ttf")
const INK := Color("170f14")
const BRASS := Color("bd7941")
const GOLD := Color("ffca76")
const PAPER := Color("fff1d6")
const HEIGHT := 44.0
const STEP := 50.0
const ROWS := 4
const DURATION := 1.75
const HEADROOM := 206.0
const MARGIN := 14.0
const HUD_CLEARANCE := 230.0
const RISE := 38.0


class Pickup:
	var point: Vector2
	var icon: Texture2D
	var label: String
	var name_color: Color
	var count: int
	var age := 0.0
	var title := TextLine.new()
	var amount := TextLine.new()
	var width: float
	var offset := Vector2.INF
	var target_y: float


var _live: Array[Pickup] = []
var _new_item := false


func _init() -> void:
	z_index = 225
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func active_count() -> int:
	return _live.size()


func show_item(point: Vector2, icon: Texture2D, label: String, count := 1, name_color := PAPER) -> void:
	if count < 1 or label.is_empty() or not point.is_finite():
		return
	var item := Pickup.new()
	item.point = point
	item.icon = icon
	item.label = label
	item.name_color = name_color
	item.count = count
	item.title.add_string(label, FONT, 20)
	item.amount.add_string("×%d" % count, FONT, 21)
	item.width = 90 + item.title.get_size().x + item.amount.get_size().x
	if _live.size() == ROWS:
		_live.pop_front()
	if not _live.is_empty():
		# A chest yields a short cascade rather than four simultaneous flashes.
		item.age = minf(0.0, _live.back().age - 0.085)
	_live.append(item)
	_new_item = true
	queue_redraw()


func clear() -> void:
	_live.clear()
	queue_redraw()


func advance(delta: float) -> void:
	if _live.is_empty():
		return
	for item in _live:
		item.age += delta
		if item.offset.is_finite():
			item.offset.y = move_toward(item.offset.y, item.target_y, 420.0 * delta)
	while not _live.is_empty() and _live.front().age >= DURATION:
		_live.pop_front()
	queue_redraw()


func _draw() -> void:
	var view := get_viewport_rect().size
	var camera := get_canvas_transform()
	var inverse := get_global_transform_with_canvas().affine_inverse()
	var previous := 0.0
	for i in _live.size():
		var item := _live[i]
		var feet := camera * item.point
		var half := item.width * 0.5
		var above := feet.y - HEADROOM - STEP * (_live.size() - i - 1)
		var top := HUD_CLEARANCE + RISE + STEP * i
		var target := maxf(above, top) - feet.y
		if not item.offset.is_finite():
			# Decide once, after the camera scrolls. A pan across the midpoint
			# must never flip a visible stack to the other side of the hero.
			var side := 0.0
			if top > above:
				side = 1.0 if feet.x < view.x * 0.5 else -1.0
			item.offset = Vector2(side * (half + 68), target)
			item.target_y = target
		# Make room for new arrivals smoothly. Never pull a row down or
		# shift it into a vacated slot while the rest of the stack fades.
		if _new_item:
			item.target_y = minf(item.target_y, target)
		var x := clampf(feet.x + item.offset.x, half + MARGIN, view.x - half - MARGIN)
		var t := clampf(item.age / DURATION, 0.0, 1.0)
		var rise := RISE * (1.0 - (1.0 - t) * (1.0 - t))
		var y := maxf(previous + STEP, maxf(HUD_CLEARANCE, feet.y + item.offset.y - rise))
		previous = y
		if item.age < 0.0:
			continue
		var a := lerpf(0.45, 1.0, smoothstep(0.0, 0.13, item.age)) * (1.0 - smoothstep(DURATION - 0.4, DURATION, item.age))
		var corner := Vector2(x - half, y - HEIGHT * 0.5)
		draw_set_transform_matrix(inverse * Transform2D(0, corner.round()))
		_card(item, a)
	_new_item = false


func _card(item: Pickup, a: float) -> void:
	var box := Rect2(0, 0, item.width, HEIGHT)
	draw_rect(Rect2(0, 3, item.width, HEIGHT).grow(2), Color(INK, a * 0.55))
	draw_rect(box.grow(2), Color(INK, a))
	draw_rect(box, Color("281c1c", a * 0.96))
	draw_rect(box, Color(BRASS, a), false, 2)
	draw_rect(box.grow(-4), Color("64432c", a), false, 1)
	draw_rect(Rect2(5, 5, 48, 34), Color(INK, a))
	draw_line(Vector2(54, 5), Vector2(54, 39), Color(BRASS, a))
	if item.icon != null:
		var size := item.icon.get_size()
		size *= minf(44 / size.x, 32 / size.y)
		draw_texture_rect(item.icon, Rect2(Vector2(29, 22) - size * 0.5, size), false, Color(Color.WHITE, a))
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(29, 9), Vector2(40, 22), Vector2(29, 35), Vector2(18, 22)]), Color(GOLD, a))
	var canvas := get_canvas_item()
	item.title.draw(canvas, Vector2(64, (HEIGHT - item.title.get_size().y) * 0.5), Color(item.name_color, a))
	item.amount.draw(canvas, Vector2(item.width - 13 - item.amount.get_size().x,
		(HEIGHT - item.amount.get_size().y) * 0.5), Color(GOLD, a))

extends Node2D
## Low market platforms and a cottage workbench. The near edge is the
## sorting origin, so an actor behind the counter keeps its feet hidden.
const Details := preload("res://game/town_details.gd")
const TIMBER := preload("res://content/rooms/watch_gate/crate.png")
const IRON := Color("483234")
const INK := Color("1d1018")
const LINEN := [Color("762d21"), Color("294052"), Color("5c4822")]
var _size: Vector2
var _bench: bool
var _variant: int


func place(box: Rect2, indoors: bool, variant: int) -> void:
	position = Vector2(box.position.x, box.end.y)
	_size = box.size
	_bench = indoors
	_variant = posmod(variant, 3)
	show()
	queue_redraw()


func _plank(rect: Rect2, tint: Color) -> void:
	# Sample a clean part of the grain between the crate's corner irons.
	var grain := TIMBER.get_size() / Vector2(160, 224)
	draw_texture_rect_region(TIMBER, rect, Rect2(Vector2(36, 64) * grain, Vector2(40, 19) * grain), tint)
	draw_line(rect.position, rect.position + Vector2(rect.size.x, 0), Color("e6b67894"), 1)
	draw_rect(rect, Color("250e0ed0"), false, 1.5)


func _draw() -> void:
	var w := _size.x
	var rise := 49.0 if _bench else 34.0
	var back := -_size.y - rise
	for i in range(1, 5):
		draw_rect(Rect2(2, -_size.y + 3, w, _size.y).grow(3.0 * i), Color("1309122c"))
	draw_rect(Rect2(0, back, w, -back).grow(2), INK)
	var broad := _size.y > 100
	var rows := roundi(_size.y / 17.0)
	var dh := _size.y / rows
	for i in rows:
		var tint := Color("b7a195") if i % 2 else Color("9e8580")
		_plank(Rect2(0, back + i * dh, w, dh), tint)
	if broad:
		for x: float in [0, w - 10]:
			draw_rect(Rect2(x, back, 10, _size.y), IRON)
			draw_rect(Rect2(x, back, 10, _size.y), INK, false, 2)
			draw_line(Vector2(x + 2, back), Vector2(x + 2, -rise), Color("9a7360"), 1)
			for i in range(0, rows, 2):
				draw_circle(Vector2(x + 5, back + (i + 0.5) * dh), 2, Color("c89164"))
	for i in 2:
		_plank(Rect2(0, -rise + i * rise * 0.5, w, rise * 0.5), Color("765f62") if i else Color("97746c"))
	for x: float in [4, w - 20]:
		draw_rect(Rect2(x, -rise - 2, 16, rise + 2), IRON)
		draw_rect(Rect2(x, -rise - 2, 16, rise + 2), INK, false, 2)
		draw_line(Vector2(x, -rise), Vector2(x + 16, -rise), Color("e6b27a"), 1.5)
		for y: float in [-rise + 6, -7]:
			draw_circle(Vector2(x + 8, y), 4, INK, true, -1, true)
			draw_circle(Vector2(x + 8, y - 1), 2.6, Color("b77b4c"), true, -1, true)
			draw_circle(Vector2(x + 7, y - 2), 1.4, Color("efd495"))
	var stripe := Rect2(w * 0.48, back + 3, w * 0.28, -back - 12)
	var cloth: Color = LINEN[_variant]
	draw_rect(stripe.grow(2), INK)
	draw_rect(stripe, cloth)
	draw_rect(Rect2(stripe.position.x, -rise, stripe.size.x, rise - 9), Color("1506175e"))
	draw_rect(stripe.grow(-4), Color("d69c50"), false, 1.5)
	draw_line(Vector2(stripe.position.x, -rise), Vector2(stripe.end.x, -rise), cloth.lightened(0.3), 2)
	for x in range(int(stripe.position.x + 4), int(stripe.end.x), 5):
		draw_line(Vector2(x, -10), Vector2(x, -4 - x % 3), Color("ca9357"), 2)
	var y := -rise - 12
	if broad:
		var shelf := back + _size.y * 0.46
		draw_rect(Rect2(0, shelf, w, 20), Color("1e0e1277"))
		_plank(Rect2(0, shelf - 9, w, 17), Color("846868"))
		Details._place(self, Details.FLOWERS, w * 0.47, shelf - 6, minf(w - 18, 143), Color("efd1a7"), 0.46)
		if w > 210:
			Details._place(self, Details.WOOL, w * 0.84, shelf - 1, 53, Color("dfb887"), 0.48)
	var trade: Rect2 = [Details.WOOL, Details.APPLES, Details.COAL][_variant]
	Details._place(self, trade, w * 0.26, y - 7, minf(61, w * 0.38), Color("d3b599"), 0.47)
	var ware: Rect2 = [Details.CAT, Details.SCALES, Details.WHEEL][_variant]
	Details._place(self, ware, w * 0.64, y, minf(72, w * 0.39), Color("d6b693"), 0.45)

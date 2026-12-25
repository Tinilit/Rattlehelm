extends Node2D
## A pair of staggered spike ranks. The plate stays below feet while each
## rank independently sorts in front of actors standing behind its sockets.

const PLATE := preload("res://content/rooms/depths/spike-plate.svg")
const STEEL := preload("res://content/rooms/depths/spike.svg")
const GLOW := preload("res://actors/demon/art/aura.png")
const PERIOD := 3.0
const WARNING := 1.15
const LIFT := 1.96
const STRIKE := 2.02
const LOWER := 2.48
const SAFE := 2.58
const REST := 2.73

var cycle := 0
var _clock := 0.0
var _plate := Node2D.new()
var _back := Node2D.new()
var _front := Node2D.new()


func _init() -> void:
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_plate.position.y = -36.0
	_back.position.y = -10.5
	_front.position.y = 10.5
	add_child(_plate)
	add_child(_back)
	add_child(_front)
	_plate.draw.connect(_draw_base)
	_back.draw.connect(_draw_row.bind(_back, 5, 24.0))
	_front.draw.connect(_draw_row.bind(_front, 4, 25.0))


func configure(rect: Rect2, phase_offset: float) -> void:
	position = rect.get_center()
	_clock = fposmod(phase_offset, 1.0) * PERIOD
	cycle = int(active())
	_redraw()


func advance(delta: float) -> void:
	if delta <= 0.0:
		return
	var next := _clock + delta
	cycle += floori((next - STRIKE) / PERIOD) - floori((_clock - STRIKE) / PERIOD)
	var previous := _clock
	_clock = fposmod(next, PERIOD)
	if visible and ((_clock >= WARNING and _clock < REST) or (previous >= WARNING and previous < REST)):
		_redraw()


func active() -> bool:
	return _clock >= STRIKE and _clock < SAFE


func _redraw() -> void:
	_plate.queue_redraw()
	_back.queue_redraw()
	_front.queue_redraw()


func _heat() -> float:
	if _clock < WARNING or _clock >= REST:
		return 0.0
	if _clock >= LIFT:
		return 1.0 - smoothstep(LIFT, REST, _clock)
	var t := (_clock - WARNING) / (LIFT - WARNING)
	return smoothstep(0.0, 0.12, t) * (0.52 + 0.34 * t + 0.14 * cos(t * TAU * 3.0))


func _draw_base() -> void:
	_plate.draw_texture_rect(PLATE, Rect2(-72, 0, 144, 72), false)
	var heat := _heat()
	if heat > 0:
		_plate.draw_texture_rect(GLOW, Rect2(-103, -14, 206, 101), false, Color(1.0, 0.35, 0.22, 0.44 * heat))
		_plate.draw_line(Vector2(-48, 10), Vector2(48, 10), Color(1, 0.28, 0.04, heat), 1.6, true)
		_plate.draw_line(Vector2(-37, 57), Vector2(37, 57), Color(1, 0.28, 0.04, heat), 1.6, true)
		_plate.draw_circle(Vector2(0, 59), 3.0, Color(1, 0.73, 0.22, heat), true, -1.0, true)


func _draw_row(row: Node2D, count: int, spacing: float) -> void:
	var heat := _heat()
	var thrust := smoothstep(LIFT, LIFT + 0.095, _clock) * (1.0 - smoothstep(LOWER, REST, _clock))
	var flash := smoothstep(LIFT, STRIKE, _clock) * (1.0 - smoothstep(STRIKE, STRIKE + 0.13, _clock))
	for i in count:
		var x := (i - (count - 1) * 0.5) * spacing
		if heat > 0:
			row.draw_texture_rect(GLOW, Rect2(x - 17, -10, 34, 18), false, Color(1, 0.72, 0.35, heat))
			row.draw_line(Vector2(x - 6, -1), Vector2(x + 6, -1), Color(1.0, 0.58, 0.14, heat), 2, true)
		if thrust <= 0.0:
			continue
		# Reveal the rigid blade progressively from its tip.
		var length := (58.0 if row == _back else 51.0) + (i % 2) * 3.0
		var height := length * thrust + 4.0 * flash
		var dest := Rect2(x - 9.5, 2.0 - height, 19, height)
		var source := Rect2(0, 0, STEEL.get_width(), STEEL.get_height() * height / (length + 4.0))
		row.draw_texture_rect_region(STEEL, dest, source, Color.WHITE.lerp(Color(1.46, 1.21, 1.09), flash))
		if flash > 0.0:
			var spark := Vector2(x + 3, -height * 0.56)
			row.draw_line(spark, spark + Vector2(3, 13), Color(1, 0.91, 0.72, flash), 1.6, true)

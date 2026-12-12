extends Node2D
## A brief ash burst on the defeated skeleton's floor-sorting plane.

const DURATION := 0.48
const CENTER_TINT := Color("#e9d7b7")
const SMOKE_SHADOW := Color("#565360")
const SMOKE_LIGHT := Color("#d0c6bc")
const PUFFS := [
	[Vector2(-33, -8), Vector2(-27, -14), 17.0, 0.56],
	[Vector2(30, -9), Vector2(28, -15), 16.5, 0.54],
	[Vector2(-20, -15), Vector2(-20, -29), 19.0, 0.69],
	[Vector2(18, -14), Vector2(17, -31), 20.0, 0.72],
	[Vector2(-5, -22), Vector2(-4, -32), 22.0, 0.82],
	[Vector2(-16, -4), Vector2(-20, -10), 20.0, 0.55],
	[Vector2(20, -3), Vector2(24, -11), 18.0, 0.50],
	[Vector2(1, -7), Vector2(6, -19), 21.0, 0.63],
]

static var _billow: Texture2D = _make_billow()

var _age := 0.0
var _center: Vector2
var _variation: float


func _init(center: Vector2, slot: int) -> void:
	_center = center
	_variation = float(slot) * 0.89


func advance(delta: float) -> bool:
	_age += maxf(0.0, delta)
	queue_redraw()
	return _age >= DURATION


func _draw() -> void:
	var progress := clampf(_age / DURATION, 0.0, 1.0)
	var bloom := 1.0 - pow(1.0 - progress, 3.0)
	var fade := 1.0 - smoothstep(0.10, 1.0, progress)
	for index in PUFFS.size():
		var puff: Array = PUFFS[index]
		var variation := _variation + float(index) * 1.37
		var curl := Vector2(sin(variation + progress * 2.8), -progress) * progress * 5.4
		var place := _center + (puff[0] as Vector2) * lerpf(0.70, 1.0, bloom) + (puff[1] as Vector2) * progress + curl
		var radius: float = puff[2] * lerpf(0.93, 1.67, bloom)
		var stretch: float = puff[3] + 0.23 * progress
		var half_size := Vector2(radius, radius * stretch)
		draw_texture_rect(_billow, Rect2(place - half_size, half_size * 2.0), false,
			Color(1.0, 1.0, 1.0, fade * (0.86 - 0.11 * sin(variation))))
	_draw_flash(progress)


static func _make_billow() -> ImageTexture:
	const SIZE := 64
	var paint := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for row in SIZE:
		for column in SIZE:
			var point := Vector2(column + 0.5, row + 0.5) / (SIZE * 0.5) - Vector2.ONE
			var ripple := 0.08 * sin(point.x * 8.0 + point.y * 5.1) + 0.045 * cos(point.y * 11.3 - point.x * 3.8)
			var shape := 1.0 - smoothstep(0.45, 0.96, point.length() + ripple)
			var light := clampf(0.63 - point.y * 0.44 - point.x * 0.14 + 0.44 * ripple, 0.0, 1.0)
			paint.set_pixel(column, row, Color(SMOKE_SHADOW.lerp(SMOKE_LIGHT, light), shape * 0.83))
	return ImageTexture.create_from_image(paint)


func _draw_flash(progress: float) -> void:
	var intensity := 1.0 - smoothstep(0.015, 0.20, progress)
	if intensity > 0.0:
		var center := _center + Vector2(0, -10)
		var width := lerpf(36.0, 68.0, progress / 0.20)
		var glare := PackedVector2Array([center + Vector2(-width, 0), center + Vector2(-12, -6),
			center + Vector2(0, -15), center + Vector2(12, -6), center + Vector2(width, 0),
			center + Vector2(11, 4), center + Vector2(0, 8), center + Vector2(-11, 4)])
		draw_colored_polygon(glare, Color(CENTER_TINT, intensity * 0.84))

	var ember_fade := 1.0 - smoothstep(0.16, 0.72, progress)
	for index in 8:
		var angle := -PI + PI * float(index) / 7.0 + 0.10 * sin(_variation + float(index))
		var distance := (26.0 + 3.0 * float(index % 3)) * (0.72 + 2.1 * progress)
		var point := _center + Vector2(cos(angle), sin(angle) * 0.52) * distance + Vector2(0, -4)
		var size := 1.6 - progress * 0.84
		if ember_fade > 0.0:
			draw_circle(point, size, Color(CENTER_TINT, 0.68 * ember_fade), true, -1.0, true)

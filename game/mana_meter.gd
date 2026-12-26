extends Control
## Each brass division marks the amount restored by one execution.

const FONT := preload("res://ui/fonts/InterfaceSans.ttf")
const CYAN := Color("9ce3ff")
const BRASS := Color("a2744f")

var _amount: int
var _capacity: int
var _cost: int
var _pulse: bool
var _touch: bool


func display(amount: int, capacity: int, cost: int, pulse: bool, touch: bool) -> void:
	_amount = amount
	_capacity = capacity
	_cost = cost
	_pulse = pulse
	_touch = touch
	custom_minimum_size = Vector2(280, 28) if touch else Vector2(314, 20)
	accessibility_name = "Mana %d of %d" % [amount, capacity]
	queue_redraw()


func _draw() -> void:
	if not _capacity:
		return
	var pixels := 21 if _touch else 14
	var mid := roundf(size.y * 0.5)
	var baseline := roundf(mid + (FONT.get_ascent(pixels) - FONT.get_descent(pixels)) * 0.5)
	var low := _amount < _cost
	var tint := Color("ff9e76") if low else CYAN
	var label := "Mana  %d / %d" % [_amount, _capacity]
	draw_string(FONT, Vector2(0, baseline), label, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, tint)

	var left := 154.0 if _touch else 104.0
	var height := 14.0 if _touch else 10.0
	var amount := float(_amount) / _capacity * 3.0
	for i in 3:
		var track := Rect2(left + i * 42, mid - height * 0.5, 38, height)
		draw_rect(track.grow(1), BRASS)
		draw_rect(track, Color("101428"))
		var fill := track.grow(-1)
		fill.size.x = roundf(fill.size.x * clampf(amount - i, 0, 1))
		if fill.size.x > 0:
			draw_rect(fill, Color("2361b6"))
			draw_rect(Rect2(fill.position, Vector2(fill.size.x, fill.size.y * 0.6)), Color("399ee8"))
			draw_rect(Rect2(fill.position, Vector2(fill.size.x, 1)), CYAN)
	if not _touch:
		var price := "%d / pulse" % _cost if _pulse else "%d / cast" % _cost
		draw_string(FONT, Vector2(left + 135, baseline), price, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, tint)

extends Control
## The two HUD rows share the same scale, baseline and brass divisions.

const FONT := preload("res://ui/fonts/InterfaceSans.ttf")
const MANA := [Color("2361b6"), Color("399ee8"), Color("9ce3ff")]
const HEALTH := [Color("a52331"), Color("ed4e43"), Color("ffb59d")]
const BRASS := Color("a2744f")

@export var health := false

var _amount: int
var _capacity: int
var _cost: int
var _touch: bool
var _staff: bool


func display(amount: int, capacity: int, touch: bool, cost := 0, staff := false) -> void:
	if _amount == amount and _capacity == capacity and _touch == touch and _cost == cost and _staff == staff:
		return
	_amount = amount
	_capacity = capacity
	_cost = cost
	_touch = touch
	_staff = staff
	custom_minimum_size = Vector2(280, 28) if touch else Vector2(314, 20)
	accessibility_name = "%s %d of %d" % ["Health" if health else "Mana", amount, capacity]
	queue_redraw()


func _draw() -> void:
	if not _capacity:
		return
	var pixels := 21 if _touch else 14
	var mid := roundf(size.y * 0.5)
	var baseline := roundf(mid + (FONT.get_ascent(pixels) - FONT.get_descent(pixels)) * 0.5)
	var palette := HEALTH if health else MANA
	var tint: Color = Color("ff9e76") if _amount < _cost else palette[2]
	var label := "%s  %d/%d" % ["HP" if health else "Mana", _amount, _capacity]
	draw_string(FONT, Vector2(0, baseline), label, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, tint)

	var left := 154.0 if _touch else 104.0
	var height := 14.0 if _touch else 10.0
	var amount := float(_amount) / _capacity * 3.0
	for i in 3:
		var track := Rect2(left + i * 42, mid - height * 0.5, 38, height)
		draw_rect(track.grow(1), BRASS)
		draw_rect(track, Color("291518") if health else Color("101428"))
		var fill := track.grow(-1)
		fill.size.x = roundf(fill.size.x * clampf(amount - i, 0, 1))
		if fill.size.x > 0:
			draw_rect(fill, palette[0])
			draw_rect(Rect2(fill.position, Vector2(fill.size.x, fill.size.y * 0.6)), palette[1])
			draw_rect(Rect2(fill.position, Vector2(fill.size.x, 1)), palette[2])
	if not health and not _touch and _cost > 0:
		var price := ("%d / cast" if _staff else "%d / pulse") % _cost
		draw_string(FONT, Vector2(left + 135, baseline), price, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, tint)

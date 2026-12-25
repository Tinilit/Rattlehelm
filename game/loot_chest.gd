extends Node2D
## The yard controls the approach and awards the item at the pickup pose.

const CHEST := preload("res://content/rooms/training/loot-chest.png")
const GUNS := preload("res://actors/ember_guard/guard_firearms.gd")
const LOOT := preload("res://actors/ember_guard/guard_loot.gd")
const REWARD := GUNS.RIFLE
const BOX_SOURCE := Rect2(42, 744, 1170, 435)
const LID_SOURCE := Rect2(81, 132, 1090, 394)
const FOOTING := Rect2(-39, -16, 78, 19)
const REACH := Vector2(84, 40)
const OPEN_TIME := 0.18

@onready var _hint: Label = $Hint

var _open := false
var _taken := false
var _lift := 0.0
var _item_facing := 1.0


func footprint() -> Rect2:
	return global_transform * FOOTING


func in_reach(player_position: Vector2) -> bool:
	return (to_local(player_position) / REACH).length_squared() <= 1.0


func update_context(player_position: Vector2, show_hint: bool, gamepad := false) -> void:
	var nearby := in_reach(player_position)
	if _open and not nearby:
		close()
	if nearby and not _open:
		_item_facing = -1.0 if player_position.x > global_position.x else 1.0
	_hint.visible = show_hint and nearby and has_loot()
	if _hint.visible:
		var key := "RT" if gamepad else "Enter"
		_hint.text = "%s   %s" % [key, "Take rifle" if _open else "Open chest"]


func is_open() -> bool:
	return _open


func has_loot() -> bool:
	return not _taken


func open() -> void:
	_hint.hide()
	_open = true


func advance(delta: float) -> void:
	if _open and _lift < 1.0:
		_lift = move_toward(_lift, 1.0, delta / OPEN_TIME)
		queue_redraw()


func take_loot() -> bool:
	if not _open or _taken:
		return false
	_taken = true
	queue_redraw()
	return true


func close() -> void:
	_open = false
	_taken = false
	_lift = 0.0
	_hint.hide()
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.22))
	draw_circle(Vector2.ZERO, 50.0, Color(0.10, 0.07, 0.08, 0.28), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	var raised := smoothstep(0.0, 1.0, _lift)
	# The front of the lid turns away, exposing the inside above the rear hinge.
	if raised > 0.0:
		draw_set_transform(Vector2(0, -31), 0.0, Vector2(1.0, raised))
		draw_rect(Rect2(-39, -26, 78, 27), Color("241821"))
		draw_rect(Rect2(-37, -24, 74, 23), Color("80452c"))
		draw_texture_rect_region(CHEST, Rect2(-34, -22, 68, 22),
			Rect2(364, 955, 526, 184), Color(0.54, 0.54, 0.62))
		for x: float in [-26.0, 26.0]:
			draw_texture_rect_region(CHEST, Rect2(x - 4, -24, 8, 24),
				Rect2(246, 815, 105, 312), Color(0.75, 0.72, 0.76))
		draw_set_transform(Vector2.ZERO)
	draw_texture_rect_region(CHEST, Rect2(-45, -33, 90, 34), BOX_SOURCE)
	var lid := Rect2(-42, -54 - raised * 8, 84, 31 - raised * 25)
	draw_texture_rect_region(CHEST, lid, LID_SOURCE)
	if _open and not _taken:
		var reveal := smoothstep(0.3, 1.0, raised)
		var center := Vector2(0, -30 - reveal * 15)
		draw_set_transform(center, 0.0, Vector2(1.0, 0.55))
		for radius in range(25, 3, -2):
			draw_circle(Vector2.ZERO, radius, Color(1.0, 0.64, 0.20, 0.045 * reveal))
		var rifle: Dictionary = GUNS.ITEMS[REWARD]
		var grip := LOOT.PICKUP_GRIP - LOOT.CHEST_OFFSET
		grip.x *= _item_facing
		grip.y += (1.0 - reveal) * 16.0
		draw_set_transform(grip, deg_to_rad(LOOT.PICKUP_DEG) * _item_facing,
			Vector2(_item_facing, 1.0) * float(rifle.units_per_px))
		draw_texture(rifle.texture, -rifle.pivot_px, Color(1, 1, 1, reveal))

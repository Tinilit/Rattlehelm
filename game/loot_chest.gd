extends Node2D
## Share the lid and weapon handoff sequence with authored and generated rooms.

const GRIMOIRE := preload("res://content/rooms/training/lightning-book.png")
const GLOW := preload("res://actors/demon/art/aura.png")
const CHEST := preload("res://content/rooms/training/loot-chest.png")
const LOOT := preload("res://actors/ember_guard/guard_loot.gd")
const REWARDS := LOOT.REWARDS
const BOX_SOURCE := Rect2(42, 744, 1170, 435)
const LID_SOURCE := Rect2(81, 132, 1090, 394)
const FOOTING := Rect2(-39, -16, 78, 19)
const REACH := Vector2(84, 40)
const OPEN_TIME := 0.18
const FLIGHT_TIME := 0.62
const BOUNCE_TIME := 0.26

@onready var _hint: Label = $Hint

var has_grimoire := false
var _book_age := 0.0
var _open := false
var _taken := false
var _lift := 0.0
var _item_facing := 1.0
var _reward: StringName
var _pool: Array[StringName] = []
var _advanced_gear := false
var _refill_after_take := true
var _air_time := 0.0
var _from := Vector2.ZERO
var _destination := Vector2.ZERO


func _ready() -> void:
	if visible:
		_refill()


func set_advanced_gear(enabled: bool) -> void:
	if enabled != _advanced_gear:
		_advanced_gear = enabled
		_pool.clear()
		_refill()


func _refill(portal_reward := false) -> void:
	# Random order without long streaks. An interrupted opening never rerolls.
	if _pool.is_empty():
		_pool.assign(REWARDS if portal_reward or _advanced_gear else LOOT.BASIC_REWARDS)
		_pool.shuffle()
		if _pool.back() == _reward:
			_pool.push_front(_pool.pop_back())
	_reward = _pool.pop_back()
	_taken = false


func reward() -> StringName:
	return _reward


func reset_boss() -> void:
	_refill_after_take = false
	_air_time = 0.0
	z_index = 0
	hide()
	close()


func place_room_chest(point: Vector2, item_id: StringName) -> void:
	_refill_after_take = false
	_air_time = 0.0
	z_index = 0
	_reward = item_id
	_taken = false
	_item_facing = 1.0
	position = point
	close()
	show()
	reset_physics_interpolation()


func launch(from: Vector2, destination: Vector2) -> void:
	reset_boss()
	_refill(true)
	_from = from
	_destination = destination
	global_position = from
	_air_time = FLIGHT_TIME + BOUNCE_TIME
	z_index = 1
	show()
	reset_physics_interpolation()


func landed() -> bool:
	return visible and _air_time <= 0.0


func footprint() -> Rect2:
	return global_transform * FOOTING if landed() else Rect2()


func in_reach(player_position: Vector2) -> bool:
	return landed() and (to_local(player_position) / REACH).length_squared() <= 1.0


func update_context(player_position: Vector2, show_hint: bool, gamepad := false) -> void:
	var nearby := in_reach(player_position)
	if _open and not nearby and (_refill_after_take or not _taken):
		close()
	if nearby and not _open:
		_item_facing = -1.0 if player_position.x > global_position.x else 1.0
	_hint.visible = show_hint and nearby and has_loot()
	if _hint.visible:
		var key := "RT" if gamepad else "F"
		var label: String = LOOT.item(_reward).get(&"label", str(_reward).capitalize()) if _open else "Open chest"
		_hint.text = "%s   %s" % [key, label]


func is_open() -> bool:
	return _open


func has_loot() -> bool:
	return landed() and not _taken


func open(with_grimoire := false) -> void:
	if not has_loot():
		return
	_hint.hide()
	has_grimoire = with_grimoire
	_book_age = 0.0
	_open = true


func advance(delta: float) -> void:
	if _air_time > 0.0:
		_air_time = maxf(0, _air_time - delta)
		var t := 1.0 - maxf(0, _air_time - BOUNCE_TIME) / FLIGHT_TIME
		var bounce := minf(1.0, _air_time / BOUNCE_TIME)
		var lift := 4.0 * (92.0 * t * (1.0 - t) + 21.0 * bounce * (1.0 - bounce))
		global_position = _from.lerp(_destination, t) - Vector2(0, lift)
		if landed():
			z_index = 0
		queue_redraw()
	if _open and has_grimoire and _book_age < 1.25:
		_book_age += delta
		queue_redraw()
	if _open and _lift < 1.0:
		_lift = move_toward(_lift, 1.0, delta / OPEN_TIME)
		queue_redraw()


func take_loot() -> bool:
	if not _open or not has_loot():
		return false
	_taken = true
	queue_redraw()
	return true


func close() -> void:
	has_grimoire = false
	_open = false
	if _taken and _refill_after_take:
		_refill()
	_lift = 0.0
	_hint.hide()
	queue_redraw()


func _draw() -> void:
	var height := maxf(0, _destination.y - global_position.y) if _air_time > 0.0 else 0.0
	var size := 1.0 - 0.56 * smoothstep(0, 200, height)
	draw_set_transform(Vector2(0, height), 0.0, Vector2(1.0, 0.22) * size)
	draw_circle(Vector2.ZERO, 50.0, Color(0.10, 0.07, 0.08, 0.28), true, -1.0, true)
	var tilt := -0.19 * signf(_destination.x - _from.x) * sin(PI * maxf(0, _air_time - BOUNCE_TIME) / FLIGHT_TIME)
	draw_set_transform(Vector2.ZERO, tilt)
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
		var item := LOOT.item(_reward)
		var shared := item.has(&"grip_px")
		var grip := (LOOT.PICKUP_GRIP if shared else LOOT.SINGLE_GRIP) - LOOT.CHEST_OFFSET
		grip.x *= _item_facing
		grip.y += (1.0 - reveal) * 16.0
		draw_set_transform(grip, deg_to_rad(LOOT.PICKUP_DEG) * _item_facing,
			Vector2(_item_facing, 1.0) * float(item.units_per_px))
		var pivot: Vector2 = item.grip_px.near if shared else item.pivot_px
		draw_texture(item.texture, -pivot, Color(1, 1, 1, reveal))
	if has_grimoire and _open and _book_age < 1.25:
		var rise := smoothstep(0.0, 0.38, _book_age)
		var alpha := rise * (1.0 - smoothstep(0.76, 1.25, _book_age))
		var point := Vector2(_item_facing * 10 * rise, -55 - rise * 70 - _book_age * 20)
		draw_set_transform(point, 0, Vector2.ONE * (0.7 + 0.30 * rise))
		draw_texture_rect(GLOW, Rect2(-52, -52, 104, 104), false, Color(0.18, 0.65, 1, alpha))
		draw_texture_rect(GRIMOIRE, Rect2(-30, -30, 60, 60), false, Color(1, 1, 1, alpha))

extends Node2D
## Shared world-space HUD. Follow the actual helmet even in jump and roll poses.

const Vitals := preload("res://game/enemy_vitals.gd")
const Meter := preload("res://game/vital_meter.gd")
const COLOURS := [Color("ffcd71"), Color("66ebce"), Color("98c5ff"), Color("f79ac4")]
const INK := Color("170f16")
var yard


func _ready() -> void:
	yard = get_parent()
	z_index = 195


func _process(_delta: float) -> void:
	if yard.show_controls:
		queue_redraw()


func _draw() -> void:
	if not yard.show_controls:
		return
	var taken: Array[Rect2] = []
	_display(yard.guard, yard.motion, 1 if yard.party else 0, yard._health.player, yard.mana, yard.max_mana(), taken)
	if yard.party:
		for hero in yard.party.guests.values():
			_display(hero.rig, hero.motion, hero.slot, hero.health, hero.mana, hero.max_mana, taken)


func _display(rig: EmberGuard, motion, slot: int, health: int, mana: int, capacity: int, taken: Array[Rect2]) -> void:
	if motion.descent.active or not rig.is_visible_in_tree():
		return
	if health <= 0:
		if yard.party and not yard.party.guests.is_empty() and motion.combat_state() == &"dead":
			_patient(rig, slot, taken)
		return
	var pos := to_local(Vitals.head_top(rig)).round() - Vector2(35, 24)
	# Keep the strips above the captive during the overhead hold.
	if motion.combat_state() == &"lift":
		pos.y -= yard._throws.overhead(slot) * smoothstep(0.15, 0.43, motion.brawl_time())
	elif motion.combat_state() == &"throw":
		pos.y -= yard._throws.overhead(slot) * (1.0 - smoothstep(0.12, 0.35, motion.brawl_time()))
	# Keep two players on the same lane legible when they cross.
	var ready: bool = slot != 0 and yard.party.doors.ready.has(slot)
	var bounds := Rect2(pos - Vector2(25, 2), Vector2(99, 18))
	if ready:
		bounds = bounds.grow_side(SIDE_TOP, 19)
	for i in taken.size():
		if not taken.any(func(other: Rect2) -> bool: return other.intersects(bounds)):
			break
		bounds.position.y -= bounds.size.y + 1
		pos.y -= bounds.size.y + 1
	taken.append(bounds)
	if ready:
		draw_rect(Rect2(pos - Vector2(22, 21), Vector2(94, 18)), INK)
		draw_string(Meter.FONT, pos + Vector2(-22, -7), yard.party.doors.label(slot), HORIZONTAL_ALIGNMENT_CENTER, 94, 13, Color("aff397"))
	if slot:
		draw_rect(Rect2(pos - Vector2(22, 2), Vector2(21, 17)), INK)
		draw_string(Meter.FONT, pos + Vector2(-19, 11), "P%d" % slot, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COLOURS[slot-1])
	_row(pos, float(health) / yard.MAX_HEALTH, Meter.HEALTH)
	_row(pos + Vector2(0, 8), float(mana) / capacity, Meter.MANA)


func _patient(rig: EmberGuard, slot: int, taken: Array[Rect2]) -> void:
	var rect := Rect2(to_local(rig.global_position).round() - Vector2(22, 91), Vector2(44, 20))
	for i in taken.size():
		if not taken.any(func(other: Rect2) -> bool: return other.intersects(rect)):
			break
		rect.position.y -= rect.size.y + 1
	taken.append(rect)
	draw_rect(rect, INK)
	var pos := rect.position
	draw_string(Meter.FONT, pos + Vector2(4, 14), "P%d" % slot, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COLOURS[slot-1])
	var ratio: float = yard.party.rescue.progress(slot)
	var tint := Color("9aeaab") if ratio > 0 else Color("ffbd60")
	draw_rect(Rect2(pos + Vector2(28, 7), Vector2(11, 3)), tint)
	draw_rect(Rect2(pos + Vector2(32, 3), Vector2(3, 11)), tint)
	if ratio > 0:
		draw_rect(Rect2(pos + Vector2(1, 16), Vector2(42 * ratio, 3)), tint)


func _row(pos: Vector2, ratio: float, palette: Array) -> void:
	draw_rect(Rect2(pos - Vector2(2, 2), Vector2(74, 9)), INK)
	for i in 3:
		var bar := Rect2(pos + Vector2(i * 24, 0), Vector2(22, 5))
		draw_rect(bar.grow(1), Color("886344"))
		draw_rect(bar, Color("261d28"))
		bar.size.x = roundf(22 * clampf(3 * ratio - i, 0, 1))
		if bar.size.x > 0:
			draw_rect(bar, palette[0])
			bar.size.y = 3
			draw_rect(bar, palette[1])
			bar.size.y = 1
			draw_rect(bar, palette[2])

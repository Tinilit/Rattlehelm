extends Node2D
## One world-space draw list for the encounter, including reused demon slots.

const HEAD_LAYERS := [&"helmet", &"helmet_rear", &"hair_front", &"hair_rear"]
const INK := Color("170f14")
const BRASS := Color("ac7948")
const BLOOD := Color("d82c32")
const MANA := Color("257ece")

var _enemies: Array = []


func _init() -> void:
	z_index = 190 # Above weapons, below floating damage numbers.


func update_vitals(enemies: Array) -> void:
	_enemies = enemies
	queue_redraw()


static func shows_health(enemy) -> bool:
	return enemy.health > 0 and enemy.health < enemy.health_max


static func shows_mana(enemy) -> bool:
	return enemy.health > 0 and enemy.mana_max > 0


static func head_top(rig: EmberGuard) -> Vector2:
	# Use the final paint transforms, including mirrored and scaled poses.
	# Keep the centre over the skull even if a plume projects to one side.
	var head := rig.get_part(&"head")
	var bounds := head.global_transform * head.get_rect()
	var top := bounds.position.y if head.visible else INF
	for layer: StringName in HEAD_LAYERS:
		var part := rig.get_part(layer)
		if part.visible and part.texture != null:
			top = minf(top, (part.global_transform * part.get_rect()).position.y)
	var crown := head.get_node_or_null(^"Crown") as Node2D
	if crown != null and crown.visible:
		# The Sovereign's tallest point extends above the head texture.
		top = minf(top, crown.to_global(Vector2(266, -99)).y)
	# Keep the staff wielder's strips clear of the ward even as the head
	# lowers to release a spell. Casting the ward must not move the strips.
	if rig.held_item(&"far") == EmberGuard.RITUAL_STAFF:
		top = minf(top, rig.global_position.y - 193.0)
	return Vector2(bounds.get_center().x, top if is_finite(top) else bounds.position.y)


func _draw() -> void:
	var local := global_transform.affine_inverse()
	for enemy in _enemies:
		var hurt := shows_health(enemy)
		var caster := shows_mana(enemy)
		if not hurt and not caster:
			continue
		var rig: EmberGuard = enemy.rig
		if not rig.is_visible_in_tree():
			continue
		var anchor := (local * head_top(rig)).round()
		var half := roundf(28.0 * rig.transform.x.length())
		var left := anchor - Vector2(half, 11)
		if caster:
			_strip(Rect2(left, Vector2(half * 2, 3)), float(enemy.mana) / enemy.mana_max, MANA, Color("90deff"))
			left.y -= 6
		if hurt:
			_strip(Rect2(left, Vector2(half * 2, 4)), float(enemy.health) / enemy.health_max, BLOOD, Color("ff7863"))


func _strip(track: Rect2, fraction: float, color: Color, highlight: Color) -> void:
	draw_rect(track.grow_individual(2, 1, 2, 1), INK)
	draw_rect(track, Color("392329"))
	for x in [track.position.x - 1, track.end.x]:
		draw_rect(Rect2(x, track.position.y, 1, track.size.y), BRASS)
	if fraction <= 0.0:
		return
	track.size.x = clampf(roundf(track.size.x * fraction), 1, track.size.x)
	draw_rect(track, color)
	draw_rect(Rect2(track.position, Vector2(track.size.x, 1)), highlight)

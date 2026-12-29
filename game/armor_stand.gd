extends Node2D
## A static fitting stand. Reuse the guard's paint and registration without
## adding another character, skeleton or collision body to the party.
const INK := Color("201216")
const BRASS := Color("e9a048")
const HELM := EmberGuard.HELMET_EQUIPMENT
var family: StringName:
	set(value):
		if family != value:
			family = value
			queue_redraw()


static func upgrade_for(weakest: int, includes_smith := false) -> StringName:
	# The Workshop's display order is independent of protection.
	var offer := &"forge" if includes_smith else &"plate"
	var best := INF
	for id: StringName in EmberGuard.ARMOR_EQUIPMENT.IDS:
		if id == EmberGuard.ARMOR_EQUIPMENT.DEFAULT_ID or (includes_smith and id in EmberGuard.EMBER_GUARD_ONLY):
			continue
		var pieces: Vector3i = EmberGuard.ARMOR_PROTECTION[id]
		var protection := pieces.x + pieces.y + pieces.z
		if weakest < protection and protection < best:
			offer = id
			best = protection
	return offer


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.19))
	for i in 6:
		draw_circle(Vector2.ZERO, 80 - i * 6, Color("140d133a"))
	draw_set_transform(Vector2.ZERO)
	# Hardwood pedestal, iron feet and a brass-capped shoulder yoke.
	_timber(Rect2(-9, -179, 18, 166))
	_timber(Rect2(-47, -132, 94, 13))
	_timber(Rect2(-34, -89, 68, 10))
	for side in [-1, 1]:
		_peg(Vector2(side * 40, -126))
		_peg(Vector2(side * 27, -84))
		_timber(Rect2(side * 42 - 10, -12, 20, 16))
	_timber(Rect2(-61, -19, 122, 15))
	for side in [-1, 1]:
		draw_rect(Rect2(side * 51 - 7, -20, 14, 17), INK)
		draw_rect(Rect2(side * 51 - 5, -18, 10, 13), Color("5c504a"))
		_peg(Vector2(side * 51, -12))
	_peg(Vector2(0, -179))
	if family.is_empty():
		return
	var legs: Dictionary = EmberGuard.LEG_EQUIPMENT.TEXTURES[family]
	var coat: Dictionary = EmberGuard.ARMOR_EQUIPMENT.SETS[family]
	_part(legs, &"far_thigh", Vector2(12, -63))
	_part(legs, &"far_lower_leg", Vector2(13, -38))
	_part(legs, &"near_thigh", Vector2(-11, -63))
	_part(legs, &"near_lower_leg", Vector2(-16, -38))
	_part(coat, &"far_upper_arm", Vector2(22, -104), -0.32)
	_part(coat, &"far_pauldron", Vector2(22, -104), -0.32)
	_part(coat, &"far_bracer", Vector2(28, -93), 0.32)
	_part(coat, &"torso", Vector2(0, -72))
	_paint(EmberGuard.WAIST_ARMOR.texture_for(family, false), EmberGuard.ART.PARTS.belt, Vector2(0, -62))
	_part(coat, &"near_upper_arm", Vector2(-21, -104), 0.18)
	_part(coat, &"near_pauldron", Vector2(-21, -104), 0.18)
	_part(coat, &"near_bracer", Vector2(-27, -93), 0.49)
	var helmet := HELM.for_armor(family)
	for layer: StringName in HELM.LAYERS:
		var spec := HELM.paint_spec(helmet, layer)
		if not spec.is_empty():
			_paint(spec.texture, spec, Vector2(0, -140))


func _part(parts: Dictionary, id: StringName, at: Vector2, angle := 0.0) -> void:
	if parts.has(id):
		var socket := &"far_upper_arm" if id == &"far_pauldron" else id
		_paint(parts[id], EmberGuard.ART.PARTS[socket], at, angle)


func _paint(texture: Texture2D, spec: Dictionary, at: Vector2, angle := 0.0) -> void:
	var scale_px: float = spec.units_per_px * 1.05
	draw_set_transform(Vector2(-at.x, at.y) * 1.05 + Vector2(0, -19), -angle, Vector2(-scale_px, scale_px))
	draw_texture(texture, -spec.pivot_px)


func _timber(box: Rect2) -> void:
	draw_rect(box.grow(2), INK)
	draw_rect(box, Color("6a301d"))
	draw_rect(box.grow(-2), Color("a45126"))
	draw_line(box.position, Vector2(box.end.x, box.position.y), Color("f8ad53"), 2)
	draw_line(box.position, Vector2(box.position.x, box.end.y), Color("d08037"), 2)
	for i: float in [0.34, 0.72]:
		var point := box.position + box.size * i
		var offset := Vector2(box.size.x * 0.24, 1) if box.size.x > box.size.y else Vector2(1, box.size.y * 0.24)
		draw_line(point - offset, point + offset, Color("753113"), 1.3, true)


func _peg(point: Vector2) -> void:
	draw_circle(point, 4, INK, true, -1, true)
	draw_circle(point, 2.6, BRASS, true, -1, true)
	draw_circle(point - Vector2.ONE, 1.4, Color("fff5a3"), true, -1, true)

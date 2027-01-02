extends Node2D
## A house keeps its own supply. Both the contents and the glint disappear
## on the hand-contact frame, leaving the furniture in place.
const Plan := preload("res://game/depth_room.gd")
const Loot := preload("res://actors/ember_guard/guard_loot.gd")
const Search := preload("res://game/scenery_search.gd")
const ArmorStand := preload("res://game/armor_stand.gd")
const AURA := preload("res://actors/demon/art/aura.png")
const REACH := Vector2(148, 85)
const SIZE := Vector2(256, 160)
const FEET := Vector2(128, 148)
const RACK := {
	&"oak_buckler": [Vector2(73,80), 70.0, 0.0],
	&"falchion": [Vector2(167,57), 106.0, -0.14],
	&"pistol": [Vector2(166,108), 75.0, 0.0],
}
var _plan: Plan
var _base: Texture2D
var _stand: ArmorStand
var _weakest := -1
var _advanced_gear := false
var _time := 0.0


func configure(plan: Plan) -> void:
	_plan = plan
	visible = plan.watchman or plan.herbalist or plan.smithy or plan.church
	if _stand != null:
		_stand.visible = plan.smithy
	if not visible:
		return
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if plan.smithy:
		_weakest = -1
		position = Vector2(870, 483)
		if _stand == null:
			_stand = ArmorStand.new()
			add_child(_stand)
		_stand.family = &"" if plan.stand_items.is_empty() else plan.stand_items[0]
	else:
		position = Vector2(220 if plan.church else (250 if plan.watchman else 792), 483)
		_base = load("res://content/witch/weapon-rack.svg" if plan.watchman else "res://content/witch/altar.svg")
	queue_redraw()


func fit_armor(weakest: int, advanced_gear: bool) -> void:
	if (weakest != _weakest or advanced_gear != _advanced_gear) and not _plan.stand_items.is_empty():
		_weakest = weakest
		_advanced_gear = advanced_gear
		_stand.family = ArmorStand.upgrade_for(weakest, advanced_gear)
		_plan.stand_items[0] = _stand.family


func approach(facing: int) -> Vector2:
	return position + Vector2(-110 * facing, 12)


func in_reach(feet: Vector2) -> bool:
	return visible and not _plan.stand_items.is_empty() and ((feet - position - Vector2(0, 22)) / REACH).length_squared() <= 1.0


func take() -> Array[StringName]:
	var items := _plan.stand_items.duplicate()
	_plan.stand_items.clear()
	if _plan.smithy:
		_stand.family = &""
	queue_redraw()
	return items


func advance(delta: float) -> void:
	if not visible or _plan.stand_items.is_empty():
		return
	var before := _time
	_time += delta
	if int(_time * 18) != int(before * 18):
		queue_redraw()


func _draw() -> void:
	if _plan != null and _plan.smithy:
		if not _plan.stand_items.is_empty():
			_glint(Vector2(0, -209), Color("ffb452"))
		return
	if _base == null:
		return
	draw_texture_rect(_base, Rect2(-FEET, SIZE), false)
	if _plan.church:
		if not _plan.stand_items.is_empty():
			var flask: Texture2D = Plan.Pack.CONSUMABLES[Plan.Pack.HOLY_WATER].icon
			draw_texture_rect(AURA, Rect2(-55, -171, 110, 110), false, Color("76ebffa3"))
			draw_texture_rect(flask, Rect2(-20, -139, 40, 50), false)
			_glint(Vector2(8, -140), Color("80ebff"))
		return
	for id in _plan.stand_items:
		var spec: Dictionary = Loot.GRIP_ART.SHIELDS[id] if Loot.GRIP_ART.SHIELDS.has(id) else Loot.item(id)
		var slot: Array = RACK.get(id, [Vector2(128, 55), 158.0, -0.035])
		var art: Texture2D = spec.texture
		var size := art.get_size() * (float(slot[1]) / art.get_width())
		draw_set_transform(slot[0] - FEET, slot[2])
		draw_texture_rect(art, Rect2(-size / 2 + Vector2(1, 3), size), false, Color("170c10c7"))
		draw_texture_rect(art, Rect2(-size / 2, size), false)
	if _plan.stand_items.is_empty():
		return
	var glint := Vector2(130, 9) if _plan.watchman else Vector2(186, 31)
	var color := Color("ffb452")
	match _plan.stand_items[0]:
		EmberGuard.CRYSTAL_STAFF:
			color = Color("8beaff")
		EmberGuard.EMERALD_STAFF:
			color = Color("74ff9c")
	_glint(glint - FEET, color)


func _glint(at: Vector2, color: Color) -> void:
	var pulse := sin(_time * 4.5)
	draw_set_transform(at, 0.0, Vector2.ONE * (0.94 + 0.17 * pulse))
	draw_texture_rect(AURA, Rect2(-37, -37, 74, 74), false, Color(color, 0.8))
	draw_colored_polygon(PackedVector2Array(Search.GLINT), Color("fff8cf"))

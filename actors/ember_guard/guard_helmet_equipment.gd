extends RefCounted
## Helmet paint shares the head rotation and the existing HelmetMount marker.

const HEADS := preload("res://actors/ember_guard/guard_head_equipment.gd")
const BODY_ART := preload("res://actors/ember_guard/guard_art.gd")
const ART := preload("res://actors/ember_guard/guard_helmet_textures.gd")
const HEAD_SCALE: float = BODY_ART.PARTS[&"head"].units_per_px
const MOUNT := Vector2(0.0, -28.0)
const CANVAS_OFFSET := Vector2(64.0, 48.0)
const MOUNT_ON_HEAD := HEADS.HEAD_PIVOT + MOUNT / HEAD_SCALE
const SHELL_FITS := {
	&"leather_hood": {&"ratio": 0.92, &"anchor_px": Vector2(210.0, 320.0)},
	&"open_iron": {&"ratio": 0.91, &"anchor_px": Vector2(215.0, 165.0)},
	&"heavy_knight": {&"ratio": 0.89, &"anchor_px": HEADS.HEAD_PIVOT},
}
const LAYERS: Array[StringName] = [&"helmet_rear", &"helmet"]
const IDS: Array[StringName] = [&"leather_hood", &"open_iron", &"heavy_knight"]
const LABELS := {
	&"leather_hood": "Leather Hood",
	&"open_iron": "Open Iron Helmet",
	&"heavy_knight": "Heavy Knight Helmet",
}
const NAPE := ART.NAPE


static func info(id: StringName) -> Dictionary:
	if id.is_empty():
		return {&"label": "No helmet", &"hair_policy": &"as_selected", &"face_policy": &"visible"}
	if not LABELS.has(id):
		return {}
	return {
		&"label": LABELS[id],
		&"icon": ART.FRONT.get(id),
		&"hair_policy": &"hidden" if closed(id) else &"nape",
		&"face_policy": &"covered" if closed(id) else &"visible",
		&"pivot_px": _paint_pivot(id),
		&"reference_scale": paint_scale(id),
		&"helmet_mount": MOUNT,
		&"front_layer": &"helmet",
		&"rear_layer": &"helmet_rear" if ART.REAR.has(id) else &"",
	}


static func closed(id: StringName) -> bool:
	return id == &"heavy_knight"


static func shows_nape(id: StringName, hairstyle: StringName) -> bool:
	return hairstyle == &"long_hair" and id in [&"leather_hood", &"open_iron"]


static func paint_spec(id: StringName, layer: StringName) -> Dictionary:
	var texture: Texture2D = ART.FRONT.get(id) if layer == &"helmet" else ART.REAR.get(id)
	if texture == null:
		return {}
	return {&"texture": texture, &"pivot_px": _paint_pivot(id), &"units_per_px": paint_scale(id)}


static func paint_scale(id: StringName) -> float:
	return HEAD_SCALE * float(SHELL_FITS[id].ratio)


static func contact_outline(id: StringName, head: StringName, hairstyle: StringName) -> Array:
	if id.is_empty():
		return HEADS.assembly_outline(head, hairstyle)
	var fit := _shell_fit(id)
	var outline := []
	for point: Vector2 in ART.OUTLINES[id]:
		outline.append(fit * point)
	if not closed(id):
		outline.append_array(HEADS.face_outline(head))
	if shows_nape(id, hairstyle):
		outline.append_array(ART.NAPE_OUTLINE)
	return outline


static func _paint_pivot(id: StringName) -> Vector2:
	# Convert the mount back to the source atlas after fitting the shell in head space.
	return _shell_fit(id).affine_inverse() * MOUNT_ON_HEAD + CANVAS_OFFSET


static func _shell_fit(id: StringName) -> Transform2D:
	var fit: Dictionary = SHELL_FITS[id]
	var ratio: float = fit.ratio
	return Transform2D(0.0, Vector2.ONE * ratio, 0.0, (fit.anchor_px as Vector2) * (1.0 - ratio))

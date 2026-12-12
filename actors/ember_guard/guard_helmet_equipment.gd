extends RefCounted
## Helmet paint shares the head rotation and the existing HelmetMount marker.

const HEADS := preload("res://actors/ember_guard/guard_head_equipment.gd")
const BODY_ART := preload("res://actors/ember_guard/guard_art.gd")
const ART := preload("res://actors/ember_guard/guard_helmet_textures.gd")
const REFERENCE_SCALE: float = BODY_ART.PARTS[&"head"].units_per_px
const MOUNT := Vector2(0.0, -28.0)
const CANVAS_OFFSET := Vector2(64.0, 48.0)
# Express the fixed helmet mount in head pixels so the shell scales around the neck with the face.
const PIVOT := HEADS.HEAD_PIVOT + CANVAS_OFFSET + MOUNT / REFERENCE_SCALE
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
		&"pivot_px": PIVOT,
		&"reference_scale": REFERENCE_SCALE,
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
	return {&"texture": texture, &"pivot_px": PIVOT, &"units_per_px": REFERENCE_SCALE}


static func contact_outline(id: StringName, head: StringName, hairstyle: StringName) -> Array:
	if id.is_empty():
		return HEADS.assembly_outline(head, hairstyle)
	var outline: Array = ART.OUTLINES[id].duplicate()
	if not closed(id):
		outline.append_array(HEADS.face_outline(head))
	if shows_nape(id, hairstyle):
		outline.append_array(ART.NAPE_OUTLINE)
	return outline

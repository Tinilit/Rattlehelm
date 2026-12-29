extends RefCounted
## Helmet paint shares the head rotation and the existing HelmetMount marker.

const HEADS := preload("res://actors/ember_guard/guard_head_equipment.gd")
const BODY_ART := preload("res://actors/ember_guard/guard_art.gd")
const ART := preload("res://actors/ember_guard/guard_helmet_textures.gd")
const HEAD_SCALE: float = BODY_ART.PARTS[&"head"].units_per_px
const MOUNT := Vector2(0.0, -28.0)
const CANVAS_OFFSET := Vector2(64.0, 48.0)
const MOUNT_PX := HEADS.HEAD_PIVOT + MOUNT / HEAD_SCALE
const ARMOR_MATCHES := {
	&"ember_guard": &"ember_guard_helmet",
	&"leather": &"leather_cap",
	&"chainmail": &"chainmail_coif",
	&"plate": &"plate_helmet",
	&"forge": &"forge_helmet",
	&"grove": &"grove_helmet",
	&"frostfang": &"frostfang_helmet",
	&"bone": &"bone_helmet",
	&"hauberk": &"hauberk_helmet",
	&"scale": &"scale_helmet",
	&"blacksteel": &"blacksteel_helmet",
}
const LAYERS: Array[StringName] = [&"helmet_rear", &"helmet"]
const IDS: Array[StringName] = [
	&"ember_guard_helmet", &"leather_cap", &"chainmail_coif", &"plate_helmet",
	&"forge_helmet", &"grove_helmet", &"frostfang_helmet", &"bone_helmet",
	&"hauberk_helmet", &"scale_helmet", &"blacksteel_helmet",
]
const LABELS := {
	&"ember_guard_helmet": "Ember Guard Helmet",
	&"leather_cap": "Leather Cap",
	&"chainmail_coif": "Chainmail Coif",
	&"plate_helmet": "Plate Helmet",
	&"forge_helmet": "Forge Helmet",
	&"grove_helmet": "Grove Helmet",
	&"frostfang_helmet": "Frostfang Helmet",
	&"bone_helmet": "Bone Helmet",
	&"hauberk_helmet": "Hauberk Helmet",
	&"scale_helmet": "Scale Helmet",
	&"blacksteel_helmet": "Blacksteel Helmet",
}


static func for_armor(armor_id: StringName) -> StringName:
	return ARMOR_MATCHES.get(armor_id, &"")


static func canvas_offset(id: StringName) -> Vector2:
	# Both the curled horn and the sallet's tail extend past the left margin.
	return CANVAS_OFFSET + Vector2(96.0, 0.0) if id in [&"bone_helmet", &"blacksteel_helmet"] else CANVAS_OFFSET


static func info(id: StringName) -> Dictionary:
	if id.is_empty():
		return {&"label": "No helmet", &"hair_policy": &"as_selected", &"face_policy": &"visible"}
	if not LABELS.has(id):
		return {}
	return {
		&"label": LABELS[id],
		&"armor_id": ARMOR_MATCHES.find_key(id),
		&"icon": ART.FRONT.get(id),
		&"hair_policy": &"hidden" if closed(id) else (&"nape_or_forelock" if id == &"scale_helmet" else &"nape"),
		&"face_policy": &"covered" if closed(id) else &"visible",
		&"pivot_px": MOUNT_PX + canvas_offset(id),
		&"reference_scale": HEAD_SCALE,
		&"helmet_mount": MOUNT,
		&"front_layer": &"helmet",
		&"rear_layer": &"helmet_rear" if ART.REAR.has(id) else &"",
	}


static func closed(id: StringName) -> bool:
	return id in [&"plate_helmet", &"forge_helmet", &"blacksteel_helmet"]


static func shows_nape(id: StringName, hairstyle: StringName) -> bool:
	return hairstyle == &"long_hair" and ART.REAR.has(id)


static func hair_layers(id: StringName, hairstyle: StringName) -> Dictionary:
	if id.is_empty():
		return HEADS.hair_layers(hairstyle)
	if shows_nape(id, hairstyle):
		return {&"rear": ART.NAPE}
	# The silver lock fits inside the brow opening and inherits the hair dye.
	if id == &"scale_helmet" and hairstyle == &"ember_guard":
		return {&"front": ART.FORELOCK}
	return {}


static func paint_spec(id: StringName, layer: StringName) -> Dictionary:
	var texture: Texture2D = ART.FRONT.get(id) if layer == &"helmet" else ART.REAR.get(id)
	if texture == null:
		return {}
	return {&"texture": texture, &"pivot_px": MOUNT_PX + canvas_offset(id), &"units_per_px": HEAD_SCALE}


static func paint_scale(_id: StringName) -> float:
	return HEAD_SCALE


static func contact_outline(id: StringName, head: StringName, hairstyle: StringName, fit := Transform2D.IDENTITY) -> Array:
	if id.is_empty():
		return HEADS.assembly_outline(head, hairstyle)
	var outline: Array = ART.OUTLINES[id].duplicate()
	if fit != Transform2D.IDENTITY:
		for i in outline.size():
			outline[i] = fit * outline[i]
	if not closed(id):
		outline.append_array(HEADS.face_outline(head))
	if shows_nape(id, hairstyle):
		outline.append_array(ART.NAPE_OUTLINE)
	return outline

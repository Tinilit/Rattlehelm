extends RefCounted
## Equipment and painted demon heads share Ember Guard's animation sockets.

const FLESH := preload("res://actors/demon/art/demon_flesh.gdshader")
const SKINS := {
	&"imp": {head = preload("res://actors/demon/art/imp.png"), size = 0.91,
		armor = &"leather", tone = Color("db5b22")},
	&"fiend": {head = preload("res://actors/demon/art/fiend.png"), size = 1.0,
		armor = &"chainmail", tone = Color("c13830")},
	&"brute": {head = preload("res://actors/demon/art/brute.png"), size = 1.08,
		armor = &"plate", tone = Color("915076")},
}
const EXPOSED := [
	&"neck", &"near_upper_arm", &"far_upper_arm", &"near_forearm", &"far_forearm",
	&"near_hand", &"far_hand", &"near_thumb", &"far_thumb", &"near_fingers", &"far_fingers",
]

static var _materials: Dictionary[StringName, ShaderMaterial] = {}


static func apply(rig: EmberGuard, kind: StringName = &"fiend") -> bool:
	if not is_instance_valid(rig) or not rig.is_node_ready() or not SKINS.has(kind):
		return false
	var skin: Dictionary = SKINS[kind]
	if not rig.equip_hairstyle(&"bald") or not rig.equip_armor(skin.armor) \
			or not rig.equip_leg_set(skin.armor) or not rig.set_part_texture(&"head", skin.head) \
			or not rig.equip_hand(&"far", &"") or not rig.set_hand_pose(&"far", &"closed") \
			or not rig.equip_hand(&"near", &"falchion"):
		return false
	rig.set_equipment_visible(&"scarf_tail", false)
	rig.get_part(&"head").texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	if not _materials.has(kind):
		var material := ShaderMaterial.new()
		material.shader = FLESH
		material.set_shader_parameter(&"tone", skin.tone)
		_materials[kind] = material
	for part: StringName in EXPOSED:
		rig.get_part(part).material = _materials[kind]
	# Preserve facing when a pool slot changes archetype.
	var basis := rig.transform
	basis.x = basis.x.normalized() * skin.size
	basis.y = basis.y.normalized() * skin.size
	rig.transform = basis
	rig.set_meta(&"demon_skin", kind)
	return true

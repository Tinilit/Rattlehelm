extends RefCounted
## Painted bone modules share Ember Guard's registered pivots and equipment sockets.

const HELMETS := preload("res://actors/ember_guard/guard_helmet_equipment.gd")
const LEGS := preload("res://actors/ember_guard/guard_leg_equipment.gd")
const DEFAULT_OUTFIT := &"unarmored"
const ROOM_OUTFITS: Array[StringName] = [&"leather", &"chainmail", &"plate"]
const OUTFITS := {
	&"leather": {&"hair": &"long_hair", &"color": &"silver"},
	&"chainmail": {&"hair": &"bald", &"color": &"dark_brown", &"beard": &"short_boxed", &"moustache": &"trimmed"},
	&"plate": {&"hair": &"bald", &"color": &"original"},
}
const BEARD_ANCHOR_PX := Vector2(290, 378)
const MOUSTACHE_ANCHOR_PX := Vector2(334, 243)
const BODY := {
	&"head": preload("res://actors/skeleton_swordsman/art/head.png"),
	&"neck": preload("res://actors/skeleton_swordsman/art/neck.png"),
	&"torso": preload("res://actors/skeleton_swordsman/art/torso.png"),
	&"pelvis": preload("res://actors/skeleton_swordsman/art/pelvis.png"),
	&"near_upper_arm": preload("res://actors/skeleton_swordsman/art/near-upper-arm.png"),
	&"far_upper_arm": preload("res://actors/skeleton_swordsman/art/far-upper-arm.png"),
	&"near_forearm": preload("res://actors/skeleton_swordsman/art/near-forearm.png"),
	&"far_forearm": preload("res://actors/skeleton_swordsman/art/far-forearm.png"),
	&"near_thigh": preload("res://actors/skeleton_swordsman/art/near-thigh.png"),
	&"far_thigh": preload("res://actors/skeleton_swordsman/art/far-thigh.png"),
	&"near_lower_leg": preload("res://actors/skeleton_swordsman/art/near-lower-leg.png"),
	&"far_lower_leg": preload("res://actors/skeleton_swordsman/art/far-lower-leg.png"),
}
const NEAR_CLOSED := preload("res://actors/skeleton_swordsman/art/near-closed.png")
const FAR_CLOSED := preload("res://actors/skeleton_swordsman/art/far-closed.png")
const FAR_SUPPORT := preload("res://actors/skeleton_swordsman/art/far-support.png")
const GRIP := {
	&"near_hand": preload("res://actors/skeleton_swordsman/art/near-grip-palm.png"),
	&"near_thumb": preload("res://actors/skeleton_swordsman/art/near-grip-thumb.png"),
	&"near_fingers": preload("res://actors/skeleton_swordsman/art/near-grip-fingers.png"),
}
const BARE_OVERLAYS: Array[StringName] = [
	&"belt", &"scarf_tail", &"near_pauldron", &"far_pauldron", &"near_bracer", &"far_bracer",
]
const EXPOSED_BONES: Array[StringName] = [&"head", &"neck", &"near_forearm", &"far_forearm"]
const LEATHER_ARMS: Array[StringName] = [&"near_upper_arm", &"far_upper_arm"]


static func apply(rig: EmberGuard, outfit: StringName = DEFAULT_OUTFIT) -> bool:
	if not is_instance_valid(rig) or not rig.is_node_ready():
		return false
	if rig.has_meta(&"skeleton_swordsman_skin"):
		return rig.get_meta(&"skeleton_swordsman_skin") == outfit
	if outfit != DEFAULT_OUTFIT and not OUTFITS.has(outfit):
		return false
	if not _fit_outfit(rig, outfit) or not rig.equip_hand(&"near", &"") or not rig.equip_hand(&"far", &""):
		return false
	if not _fit_empty_hand(rig, &"near", &"closed", NEAR_CLOSED) \
			or not _fit_empty_hand(rig, &"far", &"closed", FAR_CLOSED) \
			or not _fit_empty_hand(rig, &"far", &"support", FAR_SUPPORT) \
			or not rig.set_hand_pose(&"far", &"closed") or not rig.equip_hand(&"near", &"falchion"):
		return false
	for part: StringName in GRIP:
		if not rig.set_part_texture(part, GRIP[part]):
			push_error("The skeleton grip module %s does not match its shared registration." % part)
			return false
	rig.set_meta(&"skeleton_swordsman_skin", outfit)
	return true


static func _fit_outfit(rig: EmberGuard, outfit: StringName) -> bool:
	var bone_parts: Array[StringName] = EXPOSED_BONES.duplicate()
	rig.set_facial_hair_anchors(BEARD_ANCHOR_PX, MOUSTACHE_ANCHOR_PX)
	if outfit == DEFAULT_OUTFIT:
		bone_parts.assign(BODY.keys())
		if not rig.equip_hairstyle(&"bald"):
			return false
		for part: StringName in BARE_OVERLAYS:
			rig.set_equipment_visible(part, false)
	else:
		var kit: Dictionary = OUTFITS[outfit]
		if not rig.equip_armor(outfit) or not rig.equip_leg_set(LEGS.for_armor(outfit)) \
				or not rig.equip_helmet(HELMETS.for_armor(outfit)) or not rig.equip_hairstyle(kit.hair) \
				or not rig.equip_hair_color(kit.color) or not rig.equip_beard(kit.get(&"beard", &"")) \
				or not rig.equip_moustache(kit.get(&"moustache", &"")):
			return false
		rig.set_equipment_visible(&"scarf_tail", false)
		if outfit == &"leather":
			bone_parts.append_array(LEATHER_ARMS)
	for part: StringName in bone_parts:
		if not rig.set_part_texture(part, BODY[part]):
			push_error("The skeleton module %s does not match its shared registration." % part)
			return false
	return true


static func _fit_empty_hand(rig: EmberGuard, side: StringName, pose: StringName, paint: Texture2D) -> bool:
	return rig.set_hand_pose(side, pose) and rig.set_part_texture(StringName(str(side) + "_hand"), paint)

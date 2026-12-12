extends RefCounted
## Painted bone modules share Ember Guard's registered pivots and equipment sockets.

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
const ARMOR: Array[StringName] = [
	&"belt", &"scarf_tail", &"near_pauldron", &"far_pauldron", &"near_bracer", &"far_bracer",
]


static func apply(rig: EmberGuard) -> bool:
	if not is_instance_valid(rig) or not rig.is_node_ready():
		return false
	if rig.has_meta(&"skeleton_swordsman_skin"):
		return true
	if not rig.equip_hairstyle(&"bald") or not rig.equip_hand(&"near", &"") or not rig.equip_hand(&"far", &""):
		return false
	for part: StringName in BODY:
		if not rig.set_part_texture(part, BODY[part]):
			push_error("The skeleton module %s does not match its shared registration." % part)
			return false
	for part: StringName in ARMOR:
		rig.set_equipment_visible(part, false)
	if not _fit_empty_hand(rig, &"near", &"closed", NEAR_CLOSED) \
			or not _fit_empty_hand(rig, &"far", &"closed", FAR_CLOSED) \
			or not _fit_empty_hand(rig, &"far", &"support", FAR_SUPPORT) \
			or not rig.set_hand_pose(&"far", &"closed") or not rig.equip_hand(&"near", &"falchion"):
		return false
	for part: StringName in GRIP:
		if not rig.set_part_texture(part, GRIP[part]):
			push_error("The skeleton grip module %s does not match its shared registration." % part)
			return false
	rig.set_meta(&"skeleton_swordsman_skin", true)
	return true


static func _fit_empty_hand(rig: EmberGuard, side: StringName, pose: StringName, paint: Texture2D) -> bool:
	return rig.set_hand_pose(side, pose) and rig.set_part_texture(StringName(str(side) + "_hand"), paint)

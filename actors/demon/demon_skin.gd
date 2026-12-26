extends RefCounted
## Demon heads and costumes share Ember Guard's animation sockets.

const FLESH := preload("res://actors/demon/art/demon_flesh.gdshader")
const STAFF := preload("res://actors/demon/art/summoner/ritual-staff.png")
const SKINS := {
	&"imp": {head = preload("res://actors/demon/art/imp.png"), size = 0.91,
		armor = &"leather", tone = Color("db5b22")},
	&"fiend": {head = preload("res://actors/demon/art/fiend.png"), size = 1.0,
		armor = &"chainmail", tone = Color("c13830")},
	&"boss": {head = preload("res://actors/demon/art/brute.png"), size = 1.46,
		armor = &"plate", tone = Color("c44638")},
	&"brute": {head = preload("res://actors/demon/art/brute.png"), size = 1.08,
		armor = &"plate", tone = Color("915076")},
	&"summoner": {head = preload("res://actors/demon/art/summoner.png"), size = 1.03,
		armor = &"ember_guard", tone = Color("d04e35")},
}
# The summoner's cuffs are painted into his forearms. Omit both stock
# overlays so the fire inlays stay visible through every casting pose.
const SUMMONER_PAINT := {
	&"neck": EmberGuard.GORGET,
	&"torso": preload("res://actors/demon/art/summoner/torso.png"),
	&"belt": preload("res://actors/demon/art/summoner/belt-module.png"),
	&"near_upper_arm": preload("res://actors/demon/art/summoner/near-upper-arm.png"),
	&"far_upper_arm": preload("res://actors/demon/art/summoner/far-upper-arm.png"),
	&"near_pauldron": preload("res://actors/demon/art/summoner/near-pauldron.png"),
	&"far_pauldron": preload("res://actors/demon/art/summoner/far-pauldron.png"),
	&"near_forearm": preload("res://actors/demon/art/summoner/near-forearm.png"),
	&"far_forearm": preload("res://actors/demon/art/summoner/far-forearm.png"),
	&"near_hand": {
		EmberGuard.GRIP_ART.HANDS.near.closed.palm.texture: preload("res://actors/demon/art/summoner/near-closed.png"),
		EmberGuard.GRIP_ART.HANDS.near.support.palm.texture: preload("res://actors/demon/art/summoner/near-support.png"),
	},
	&"far_hand": {
		EmberGuard.GRIP_ART.HANDS.far.closed.palm.texture: preload("res://actors/demon/art/summoner/far-closed.png"),
		EmberGuard.GRIP_ART.HANDS.far.support.palm.texture: preload("res://actors/demon/art/summoner/far-support.png"),
		EmberGuard.GRIP_ART.HANDS.far.weapon_grip.palm.texture: preload("res://actors/demon/art/summoner/far-grip-palm.png"),
	},
	&"far_fingers": preload("res://actors/demon/art/summoner/far-grip-fingers.png"),
	&"far_thumb": preload("res://actors/demon/art/summoner/far-grip-thumb.png"),
	&"near_bracer": null,
	&"far_bracer": null,
	&"near_lower_leg": preload("res://actors/demon/art/summoner/near-lower-leg.png"),
	&"far_lower_leg": preload("res://actors/demon/art/summoner/far-lower-leg.png"),
}
const SUMMONER_PROFILE := {
	&"torso": preload("res://actors/demon/art/summoner/profile-torso.png"),
	&"belt": preload("res://actors/demon/art/summoner/belt-module-profile.png"),
	&"near_lower_leg": preload("res://actors/demon/art/summoner/near-lower-leg-profile.png"),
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
	var sovereign := kind == &"boss"
	var summoner := kind == &"summoner"
	var weapon := &"battle_axe" if sovereign else &"falchion"
	if summoner:
		weapon = &""
	if not rig.equip_hairstyle(&"bald") or not rig.equip_armor(skin.armor) \
			or not rig.equip_leg_set(skin.armor) or not rig.set_part_texture(&"head", skin.head) \
			or not rig.equip_hand(&"far", &"") or not rig.set_hand_pose(&"far", &"closed") \
			or not rig.equip_hand(&"near", weapon):
		return false
	rig.set_costume(SUMMONER_PAINT if summoner else {}, SUMMONER_PROFILE if summoner else {})
	if summoner:
		# Register once on this actor. Grip in the leather wrap, tip at the gem's core.
		if rig.held_item_info(EmberGuard.RITUAL_STAFF).is_empty() and not rig.register_held_item(
				EmberGuard.RITUAL_STAFF, STAFF, Vector2(88, 521), Vector2(88, 86), 0.14, &"none"):
			return false
		if not rig.equip_hand(&"far", EmberGuard.RITUAL_STAFF):
			return false
	rig.set_equipment_visible(&"scarf_tail", false)
	var head := rig.get_part(&"head")
	head.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var crown := head.get_node_or_null(^"Crown") as Crown
	if sovereign and crown == null:
		crown = Crown.new()
		crown.name = "Crown"
		head.add_child(crown)
	if crown != null:
		crown.position = head.get_rect().position
		crown.visible = sovereign
	var tint := Color(1.55, 1.01, 0.67) if sovereign else Color.WHITE
	for part: StringName in [&"torso", &"belt", &"near_pauldron", &"far_pauldron", &"near_bracer", &"far_bracer"]:
		rig.get_part(part).self_modulate = tint
	for part: StringName in [&"neck", &"pelvis", &"near_thigh", &"far_thigh"]:
		rig.get_part(part).self_modulate = Color(0.81, 0.76, 0.75) if summoner else Color.WHITE
	if not _materials.has(kind):
		var material := ShaderMaterial.new()
		material.shader = FLESH
		material.set_shader_parameter(&"tone", skin.tone)
		_materials[kind] = material
	for part: StringName in EXPOSED:
		# The summoner's arms and hands already have painted brick-red skin.
		var painted := summoner and SUMMONER_PAINT.has(part)
		var sprite := rig.get_part(part)
		sprite.use_parent_material = painted
		sprite.material = null if painted else _materials[kind]
	# Preserve facing when a pool slot changes archetype.
	var basis := rig.transform
	basis.x = basis.x.normalized() * skin.size
	basis.y = basis.y.normalized() * skin.size
	rig.transform = basis
	rig.set_meta(&"demon_skin", kind)
	return true


# Faceted gold and a burning diamond echo the keystone above the portal.
# Draw on the head canvas so the crown follows every turn and hit reaction.
class Crown extends Node2D:
	const GLOW := preload("res://actors/demon/art/aura.png")

	func _draw() -> void:
		var rim := PackedVector2Array([Vector2(85, 58), Vector2(183, 102), Vector2(173, 21),
			Vector2(234, 69), Vector2(266, -94), Vector2(324, 62), Vector2(375, 3),
			Vector2(361, 111), Vector2(426, 68), Vector2(391, 164), Vector2(320, 193),
			Vector2(296, 229), Vector2(264, 197), Vector2(138, 165)])
		draw_colored_polygon(rim, Color("71341f"))
		draw_colored_polygon(PackedVector2Array([Vector2(85, 58), Vector2(182, 132), Vector2(238, 105),
			Vector2(173, 21), Vector2(183, 102)]), Color("f9a242"))
		draw_colored_polygon(PackedVector2Array([Vector2(266, -94), Vector2(234, 69), Vector2(173, 21),
			Vector2(238, 133), Vector2(286, 104)]), Color("ffc568"))
		draw_colored_polygon(PackedVector2Array([Vector2(266, -94), Vector2(286, 104),
			Vector2(335, 131), Vector2(375, 3), Vector2(324, 62)]), Color("ba5935"))
		draw_polyline(PackedVector2Array([Vector2(146, 151), Vector2(223, 166), Vector2(284, 130),
			Vector2(337, 166), Vector2(394, 145)]), Color("ffc068"), 13, true)
		rim.append(rim[0])
		draw_polyline(rim, Color("241222"), 10, true)
		var gem := PackedVector2Array([Vector2(274, 8), Vector2(326, 100), Vector2(290, 192), Vector2(235, 102)])
		draw_colored_polygon(gem, Color("eb4c1a"))
		gem.append(gem[0])
		draw_polyline(gem, Color("34142a"), 13, true)
		draw_texture_rect(GLOW, Rect2(162, -8, 236, 233), false)
		draw_colored_polygon(PackedVector2Array([Vector2(276, 39), Vector2(301, 102),
			Vector2(289, 158), Vector2(257, 98)]), Color("fff3b3"))

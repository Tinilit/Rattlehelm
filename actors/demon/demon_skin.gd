extends RefCounted
## Demon heads and costumes share Ember Guard's animation sockets.

const FLESH := preload("res://actors/demon/art/demon_flesh.gdshader")
const STAFF := preload("res://actors/demon/art/summoner/ritual-staff.png")
# Both portal bosses use the same armored torso, cloven hooves and breath sockets.
const SOVEREIGN_PAINT := {
	&"torso": preload("res://actors/demon/art/sovereign/torso.png"),
	&"belt": preload("res://actors/demon/art/sovereign/waist.png"),
	&"near_forearm": preload("res://actors/demon/art/warriors/bare-forearm.png"),
	&"far_forearm": preload("res://actors/demon/art/warriors/bare-forearm-far.png"),
	&"near_bracer": preload("res://actors/demon/art/sovereign/near-bracer.png"),
	&"far_bracer": preload("res://actors/demon/art/sovereign/far-bracer.png"),
	&"far_fingers": preload("res://actors/demon/art/summoner/far-grip-fingers.png"),
	&"far_thumb": preload("res://actors/demon/art/summoner/far-grip-thumb.png"),
	&"near_lower_leg": preload("res://actors/demon/art/sovereign/near-lower-leg.png"),
	&"far_lower_leg": preload("res://actors/demon/art/sovereign/far-lower-leg.png"),
}
const SOVEREIGN_PROFILE := {
	&"torso": preload("res://actors/demon/art/sovereign/torso-profile.png"),
	&"belt": preload("res://actors/demon/art/sovereign/waist-profile.png"),
	&"near_lower_leg": preload("res://actors/demon/art/sovereign/near-lower-leg-profile.png"),
}
const SKINS := {
	&"gate_lord": {
		head = preload("res://actors/demon/art/sovereign/head.png"), size = 1.82,
		beard = preload("res://actors/demon/art/gate-lord/warbraid.svg"),
		roar = preload("res://actors/demon/art/sovereign/roar.png"), mouth = Vector2(305, 270),
		armor = &"plate", weapon = &"greatsword", tone = Color("cc241b"),
		arm_tint = Color(1.06, 0.48, 0.56), head_tint = Color(1.13, 0.81, 0.77),
		cloth_tint = Color(0.59, 0.34, 0.46),
		paint = {
			&"near_pauldron": preload("res://actors/ember_guard/art/armor/bone/near-pauldron.png"),
			&"far_pauldron": preload("res://actors/ember_guard/art/armor/bone/far-pauldron.png"),
			&"near_item": preload("res://actors/demon/art/gate-lord/dawnfall.svg"),
		},
		profile = SOVEREIGN_PROFILE,
	},
	&"boss": {
		head = preload("res://actors/demon/art/sovereign/head.png"), size = 1.64,
		roar = preload("res://actors/demon/art/sovereign/roar.png"), mouth = Vector2(305, 270),
		armor = &"plate", weapon = &"battle_axe", tone = Color("aa2e20"), arm_tint = Color(0.86, 0.66, 0.76),
		cloth_tint = Color(0.76, 0.68, 0.72),
		paint = {
			&"near_pauldron": preload("res://actors/demon/art/sovereign/near-pauldron.png"),
			&"far_pauldron": preload("res://actors/demon/art/sovereign/far-pauldron.png"),
			&"near_item": preload("res://actors/demon/art/sovereign/battle-axe.png"),
		},
		profile = SOVEREIGN_PROFILE,
	},
	&"summoner": {head = preload("res://actors/demon/art/summoner.png"), size = 1.03,
		armor = &"ember_guard", weapon = &"", tone = Color("d04e35"), cloth_tint = Color(0.81, 0.76, 0.75)},
	&"brute": {
		head = preload("res://actors/demon/art/brute/head.png"), size = 1.46,
		roar = preload("res://actors/demon/art/brute/roar.png"), mouth = Vector2(309, 270),
		armor = &"ember_guard", weapon = &"battle_axe", tone = Color("cf4834"), arm_tint = Color(1.0, 0.82, 0.88),
		cloth_tint = Color(0.76, 0.86, 1.0),
		paint = {
			&"torso": preload("res://actors/demon/art/brute/torso.png"),
			&"belt": preload("res://actors/demon/art/brute/waist.png"),
			&"near_forearm": preload("res://actors/demon/art/warriors/cloth-forearm.png"),
			&"far_forearm": preload("res://actors/demon/art/warriors/cloth-forearm-far.png"),
			&"near_pauldron": null,
			&"far_fingers": preload("res://actors/demon/art/summoner/far-grip-fingers.png"),
			&"far_thumb": preload("res://actors/demon/art/summoner/far-grip-thumb.png"),
		},
		profile = {
			&"torso": preload("res://actors/demon/art/brute/torso-profile.png"),
			&"belt": preload("res://actors/demon/art/brute/waist-profile.png"),
		},
	},
	&"butcher": {
		head = preload("res://actors/demon/art/warriors/butcher-head.png"), size = 1.08,
		armor = &"ember_guard", tone = Color("bf4636"), arm_tint = Color(1.0, 0.90, 0.91),
		paint = {
			&"torso": preload("res://actors/demon/art/warriors/butcher-torso.png"),
			&"belt": preload("res://actors/demon/art/warriors/butcher-waist.png"),
			&"near_forearm": preload("res://actors/demon/art/warriors/bare-forearm.png"),
			&"far_forearm": preload("res://actors/demon/art/warriors/bare-forearm-far.png"),
			&"near_pauldron": null,
		},
		profile = {
			&"torso": preload("res://actors/demon/art/warriors/butcher-torso-profile.png"),
			&"belt": preload("res://actors/demon/art/warriors/butcher-waist-profile.png"),
		},
	},
	&"fiend": {
		head = preload("res://actors/demon/art/warriors/gladiator-head.png"), size = 1.0,
		armor = &"ember_guard", tone = Color("e96d3a"), arm_tint = Color(1.13, 1.16, 0.96),
		paint = {
			&"torso": preload("res://actors/demon/art/warriors/gladiator-torso.png"),
			&"belt": preload("res://actors/demon/art/warriors/gladiator-waist.png"),
			&"near_forearm": preload("res://actors/demon/art/warriors/leather-forearm.png"),
			&"far_forearm": preload("res://actors/demon/art/warriors/leather-forearm-far.png"),
			&"near_pauldron": preload("res://actors/demon/art/warriors/pauldron.png"),
		},
		profile = {
			&"torso": preload("res://actors/demon/art/warriors/gladiator-torso-profile.png"),
			&"belt": preload("res://actors/demon/art/warriors/gladiator-waist-profile.png"),
		},
	},
	&"imp": {
		head = preload("res://actors/demon/art/warriors/broken-horn-head.png"), size = 0.91,
		armor = &"ember_guard", tone = Color("cd5143"), arm_tint = Color(1.06, 0.95, 0.97),
		paint = {
			&"torso": preload("res://actors/demon/art/warriors/broken-horn-torso.png"),
			&"belt": preload("res://actors/demon/art/warriors/broken-horn-waist.png"),
			&"near_forearm": preload("res://actors/demon/art/warriors/cloth-forearm.png"),
			&"far_forearm": preload("res://actors/demon/art/warriors/cloth-forearm-far.png"),
			&"near_pauldron": null,
		},
		profile = {
			&"torso": preload("res://actors/demon/art/warriors/broken-horn-torso-profile.png"),
			&"belt": preload("res://actors/demon/art/warriors/broken-horn-waist-profile.png"),
		},
	},
	&"smith": {
		head = preload("res://actors/demon/art/warriors/smith-head.png"), size = 1.0,
		armor = &"ember_guard", tone = Color("985441"), arm_tint = Color(0.81, 0.97, 1.03),
		paint = {
			&"torso": preload("res://actors/demon/art/warriors/smith-torso.png"),
			&"belt": preload("res://actors/demon/art/warriors/smith-waist.png"),
			&"near_forearm": preload("res://actors/demon/art/warriors/leather-forearm.png"),
			&"far_forearm": preload("res://actors/demon/art/warriors/leather-forearm-far.png"),
			&"near_pauldron": null,
		},
		profile = {
			&"torso": preload("res://actors/demon/art/warriors/smith-torso-profile.png"),
			&"belt": preload("res://actors/demon/art/warriors/smith-waist-profile.png"),
		},
	},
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
# Red upper arms and the bare offhand use the same rig as the caster.
const WARRIOR_PAINT := {
	&"neck": EmberGuard.GORGET,
	&"near_upper_arm": SUMMONER_PAINT.near_upper_arm,
	&"far_upper_arm": SUMMONER_PAINT.far_upper_arm,
	&"far_hand": SUMMONER_PAINT.far_hand,
	&"near_hand": {
		EmberGuard.GRIP_ART.HANDS.near.closed.palm.texture: preload("res://actors/demon/art/summoner/near-closed.png"),
		EmberGuard.GRIP_ART.HANDS.near.weapon_grip.palm.texture: preload("res://actors/demon/art/warriors/grip-palm.png"),
	},
	&"near_thumb": preload("res://actors/demon/art/warriors/grip-thumb.png"),
	&"near_fingers": preload("res://actors/demon/art/warriors/grip-fingers.png"),
	&"near_bracer": null,
	&"far_bracer": null,
	&"far_pauldron": null,
}
const EXPOSED := [
	&"neck", &"near_upper_arm", &"far_upper_arm", &"near_forearm", &"far_forearm",
	&"near_hand", &"far_hand", &"near_thumb", &"far_thumb", &"near_fingers", &"far_fingers",
]

static var _materials: Dictionary[StringName, ShaderMaterial] = {}


static func breathe(rig: EmberGuard, opened: bool) -> void:
	var skin: Dictionary = SKINS.get(rig.get_meta(&"demon_skin", &""), {})
	if not skin.has(&"roar"):
		return
	var paint: Texture2D = skin.roar if opened else skin.head
	if rig.get_part(&"head").texture != paint:
		rig.set_part_texture(&"head", paint)


static func mouth(rig: EmberGuard) -> Vector2:
	# At the opening between the tusks, in the roar frame's pixel space.
	var head := rig.get_part(&"head")
	var skin: Dictionary = SKINS[rig.get_meta(&"demon_skin")]
	return head.to_global(head.get_rect().position + skin.mouth)


static func apply(rig: EmberGuard, kind: StringName = &"fiend") -> bool:
	if not is_instance_valid(rig) or not rig.is_node_ready() or not SKINS.has(kind):
		return false
	var skin: Dictionary = SKINS[kind]
	var summoner := kind == &"summoner"
	var weapon: StringName = skin.get(&"weapon", &"falchion")
	if not rig.equip_hairstyle(&"bald") or not rig.equip_armor(skin.armor) \
			or not rig.equip_leg_set(skin.armor) or not rig.set_part_texture(&"head", skin.head) \
			or not rig.equip_hand(&"far", &"") or not rig.set_hand_pose(&"far", &"closed") \
			or not rig.equip_hand(&"near", weapon):
		return false
	var paint := SUMMONER_PAINT if summoner else {}
	var profile := SUMMONER_PROFILE if summoner else {}
	if skin.has(&"paint"):
		paint = WARRIOR_PAINT.merged(skin.paint, true)
		if kind in [&"boss", &"gate_lord"]:
			paint.merge(SOVEREIGN_PAINT, true)
		profile = skin.profile
	rig.set_costume(paint, profile, Vector2(-6, 56) if skin.has(&"paint") else Vector2.ZERO)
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
	head.self_modulate = skin.get(&"head_tint", Color.WHITE)
	# The braid is drawn in sovereign head space. Its own socket follows
	# the skull through both breath frames and is cleared on pool reuse.
	if skin.has(&"beard"):
		var beard := rig.get_part(&"beard")
		beard.texture = skin.beard
		beard.offset = head.offset
		beard.global_transform = head.global_transform
		beard.show()
	elif rig.get_meta(&"demon_skin", &"") == &"gate_lord":
		rig.equip_beard(&"")
	for part: StringName in [&"neck", &"pelvis", &"near_thigh", &"far_thigh"]:
		rig.get_part(part).self_modulate = skin.get(&"cloth_tint", Color.WHITE)
	if not _materials.has(kind):
		var material := ShaderMaterial.new()
		material.shader = FLESH
		material.set_shader_parameter(&"tone", skin.tone)
		_materials[kind] = material
	for part: StringName in EXPOSED:
		var painted := paint.has(part)
		var sprite := rig.get_part(part)
		if part != &"neck":
			sprite.self_modulate = skin.get(&"arm_tint", Color.WHITE) if painted else Color.WHITE
		sprite.use_parent_material = painted
		sprite.material = null if painted else _materials[kind]
	# Preserve facing when a pool slot changes archetype.
	var basis := rig.transform
	basis.x = basis.x.normalized() * skin.size
	basis.y = basis.y.normalized() * skin.size
	rig.transform = basis
	rig.set_meta(&"demon_skin", kind)
	return true

extends RefCounted
## Demon heads and costumes share Ember Guard's animation sockets.

const FLESH := preload("res://actors/demon/art/demon_flesh.gdshader")
const STAFF := preload("res://actors/demon/art/summoner/ritual-staff.png")
const LORD_REACH := 104.0
const WARRIOR_OFFSETS := {&"head": Vector2(-6, 56)}
# The flared elbow rims need extra canvas to the left of the arm's pivot.
const LORD_OFFSETS := {&"near_bracer": Vector2(-32, 0), &"far_bracer": Vector2(-32, 0)}
const LORD_BUILD := {
	&"near_upper_arm": Vector2(1.33, 1.02), &"far_upper_arm": Vector2(1.29, 1.02),
	&"near_hand": Vector2(1.33, 1.23),
	&"far_hand": Vector2(1.19, 1.19), &"far_fingers": Vector2(1.19, 1.19), &"far_thumb": Vector2(1.19, 1.19),
}
# Both portals use the same bare forearms and overlapping fingers on the far grip.
const BOSS_HANDS := {
	&"near_forearm": preload("res://actors/demon/art/warriors/bare-forearm.png"),
	&"far_forearm": preload("res://actors/demon/art/warriors/bare-forearm-far.png"),
	&"far_fingers": preload("res://actors/demon/art/summoner/far-grip-fingers.png"),
	&"far_thumb": preload("res://actors/demon/art/summoner/far-grip-thumb.png"),
}
const SOVEREIGN_PROFILE := {
	&"torso": preload("res://actors/demon/art/sovereign/torso-profile.png"),
	&"belt": preload("res://actors/demon/art/sovereign/waist-profile.png"),
	&"near_lower_leg": preload("res://actors/demon/art/sovereign/near-lower-leg-profile.png"),
}
const SKINS := {
	&"kragmol": {
		head = preload("res://actors/demon/art/lords/kragmol/head.png"), size = 1.82,
		armor = &"plate", weapon = &"", tone = Color("c72c1d"),
		offsets = {
			&"head": Vector2(20, 78), &"neck": Vector2(0, 9),
			&"belt": Vector2(-60, 0),
			&"near_pauldron": Vector2(-129, -175), &"far_pauldron": Vector2(-6, -102),
		},
		scales = {
			&"head": Vector2(0.92, 0.92), &"torso": Vector2(1.11, 1.12),
		},
		arm_tint = Color(0.97, 0.59, 0.56), cloth_tint = Color(0.59, 0.34, 0.46),
		sword = preload("res://actors/demon/art/lords/kragmol/sword.png"),
		grip = Vector2(291, 132), tip = Vector2(1489, 115),
		paint = {
			&"neck": preload("res://actors/demon/art/lords/kragmol/collar.png"),
			&"torso": preload("res://actors/demon/art/lords/kragmol/torso.png"),
			&"belt": preload("res://actors/demon/art/lords/kragmol/waist.png"),
			&"near_pauldron": preload("res://actors/demon/art/lords/kragmol/near-pauldron.png"),
			&"far_pauldron": preload("res://actors/demon/art/lords/kragmol/far-pauldron.png"),
			&"near_bracer": preload("res://actors/demon/art/lords/kragmol/near-bracer.png"),
			&"far_bracer": preload("res://actors/demon/art/lords/kragmol/far-bracer.png"),
			&"near_lower_leg": preload("res://actors/demon/art/lords/kragmol/near-lower-leg.png"),
			&"far_lower_leg": preload("res://actors/demon/art/lords/kragmol/far-lower-leg.png"),
		},
		profile = {
			&"torso": preload("res://actors/demon/art/lords/kragmol/torso-profile.png"),
			&"belt": preload("res://actors/demon/art/lords/kragmol/waist-profile.png"),
		},
	},
	&"velzar": {
		head = preload("res://actors/demon/art/lords/velzar/head.png"), size = 1.82,
		armor = &"plate", weapon = &"", tone = Color("c72c1d"),
		offsets = {
			&"head": Vector2(-51, 74), &"neck": Vector2(-3, 4),
			&"torso": Vector2(5, 49), &"belt": Vector2(-7, -4),
			&"near_pauldron": Vector2(-149, -155), &"far_pauldron": Vector2(-8, -95),
		},
		scales = {
			&"head": Vector2(0.93, 0.93), &"torso": Vector2(1.05, 1.3),
		},
		arm_tint = Color(1.07, 0.58, 0.65), cloth_tint = Color(0.45, 0.33, 0.56),
		sword = preload("res://actors/demon/art/lords/velzar/sword.png"),
		cape = preload("res://actors/demon/art/lords/velzar/cape.png"),
		grip = Vector2(222, 150), tip = Vector2(1481, 146),
		paint = {
			&"neck": preload("res://actors/demon/art/lords/velzar/collar.png"),
			&"torso": preload("res://actors/demon/art/lords/velzar/torso.png"),
			&"belt": preload("res://actors/demon/art/lords/velzar/waist.png"),
			&"near_pauldron": preload("res://actors/demon/art/lords/velzar/near-pauldron.png"),
			&"far_pauldron": preload("res://actors/demon/art/lords/velzar/far-pauldron.png"),
			&"near_bracer": preload("res://actors/demon/art/lords/velzar/near-bracer.png"),
			&"far_bracer": preload("res://actors/demon/art/lords/velzar/far-bracer.png"),
			&"near_lower_leg": preload("res://actors/demon/art/lords/velzar/near-lower-leg.png"),
			&"far_lower_leg": preload("res://actors/demon/art/lords/velzar/far-lower-leg.png"),
		},
		profile = {
			&"torso": preload("res://actors/demon/art/lords/velzar/torso-profile.png"),
			&"belt": preload("res://actors/demon/art/lords/velzar/waist-profile.png"),
		},
	},
	&"gornox": {
		head = preload("res://actors/demon/art/lords/gornox/head.png"), size = 1.87,
		armor = &"plate", weapon = &"", tone = Color("c72c1d"),
		offsets = {
			&"head": Vector2(20, 67), &"neck": Vector2(-10, 13),
			&"torso": Vector2(-7, 10), &"belt": Vector2(-83, -22),
			&"near_pauldron": Vector2(-146, -258), &"far_pauldron": Vector2(-11, -173),
		},
		scales = {
			&"head": Vector2(0.95, 0.95), &"torso": Vector2(1.15, 1.2),
			&"belt": Vector2(1.05, 1.10), &"pelvis": Vector2(1.45, 1.10),
			&"near_thigh": Vector2(1.38, 1.04), &"far_thigh": Vector2(1.38, 1.04),
		},
		arm_tint = Color(1.13, 0.57, 0.55), cloth_tint = Color(0.45, 0.52, 0.43),
		sword = preload("res://actors/demon/art/lords/gornox/sword.png"),
		grip = Vector2(201, 141), tip = Vector2(1489, 132),
		paint = {
			&"neck": preload("res://actors/demon/art/lords/gornox/collar.png"),
			&"torso": preload("res://actors/demon/art/lords/gornox/torso.png"),
			&"belt": preload("res://actors/demon/art/lords/gornox/waist.png"),
			&"near_pauldron": preload("res://actors/demon/art/lords/gornox/near-pauldron.png"),
			&"far_pauldron": preload("res://actors/demon/art/lords/gornox/far-pauldron.png"),
			&"near_bracer": preload("res://actors/demon/art/lords/gornox/near-bracer.png"),
			&"far_bracer": preload("res://actors/demon/art/lords/gornox/far-bracer.png"),
			&"near_lower_leg": preload("res://actors/demon/art/lords/gornox/near-lower-leg.png"),
			&"far_lower_leg": preload("res://actors/demon/art/lords/gornox/far-lower-leg.png"),
		},
		profile = {
			&"torso": preload("res://actors/demon/art/lords/gornox/torso-profile.png"),
			&"belt": preload("res://actors/demon/art/lords/gornox/waist-profile.png"),
		},
	},
	&"boss": {
		head = preload("res://actors/demon/art/sovereign/head.png"), size = 1.64,
		roar = preload("res://actors/demon/art/sovereign/roar.png"), mouth = Vector2(305, 270),
		armor = &"plate", weapon = &"battle_axe", tone = Color("aa2e20"), arm_tint = Color(0.86, 0.66, 0.76),
		cloth_tint = Color(0.76, 0.68, 0.72),
		paint = {
			&"torso": preload("res://actors/demon/art/sovereign/torso.png"),
			&"belt": preload("res://actors/demon/art/sovereign/waist.png"),
			&"near_bracer": preload("res://actors/demon/art/sovereign/near-bracer.png"),
			&"far_bracer": preload("res://actors/demon/art/sovereign/far-bracer.png"),
			&"near_lower_leg": preload("res://actors/demon/art/sovereign/near-lower-leg.png"),
			&"far_lower_leg": preload("res://actors/demon/art/sovereign/far-lower-leg.png"),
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

# Head registration is at the nape in each portrait, not the centre of a hat,
# veil or beard. The last outfit belongs to the king in the final mausoleum.
const UNDEAD := [
	{nape = Vector2(197, 309), armor = &"leather", skin = Color("b19869"), dye = Color("d49f82"), size = 0.97},
	{nape = Vector2(153, 304), armor = &"ember_guard", skin = Color("b69797"), dye = Color("f9dfbb"), size = 0.94},
	{nape = Vector2(163, 310), armor = &"hauberk", skin = Color("b39963"), dye = Color("fcb870"), size = 1.01},
	{nape = Vector2(185, 297), armor = &"leather", skin = Color("91ada1"), dye = Color("ff838e"), size = 0.92},
	{nape = Vector2(153, 301), armor = &"butcher", skin = Color("b7ab71"), dye = Color("d9b28e"), size = 1.09},
	{nape = Vector2(151, 295), armor = &"smith", skin = Color("b1a28b"), dye = Color("cfaf92"), size = 1.04},
	{nape = Vector2(168, 304), armor = &"imp", skin = Color("b5a26b"), dye = Color("90b9b6"), size = 0.93},
	{nape = Vector2(125, 293), armor = &"leather", skin = Color("b9a095"), dye = Color("918598"), size = 0.97},
	{nape = Vector2(157, 295), armor = &"butcher", skin = Color("bc9b88"), dye = Color("c49178"), size = 1.04},
	{nape = Vector2(147, 322), armor = &"chainmail", skin = Color("8e9db0"), dye = Color("9eacd8"), size = 1.03},
	{nape = Vector2(181, 338), armor = &"blacksteel", skin = Color("a2a2ad"), dye = Color("b4a6bc"), size = 1.00},
	{nape = Vector2(166, 317), armor = &"smith", skin = Color("c5af68"), dye = Color("adc59b"), size = 0.95},
	{nape = Vector2(153, 318), armor = &"imp", skin = Color("bc8e73"), dye = Color("e3bf9d"), size = 0.96},
	{nape = Vector2(175, 310), armor = &"leather", skin = Color("aca76b"), dye = Color("b2cd77"), size = 0.98},
	{nape = Vector2(175, 321), armor = &"ember_guard", skin = Color("d0a4ab"), dye = Color("ffd5e2"), size = 0.92},
	{nape = Vector2(146, 302), armor = &"butcher", skin = Color("baa363"), dye = Color("e89971"), size = 1.10},
	{nape = Vector2(174, 314), armor = &"leather", skin = Color("b07998"), dye = Color("ff638c"), size = 0.98},
	{nape = Vector2(146, 300), armor = &"fiend", skin = Color("729299"), dye = Color("95b5ae"), size = 1.03},
	{nape = Vector2(169, 305), armor = &"scale", skin = Color("aeaa7c"), dye = Color("ffd08d"), size = 1.04},
	{nape = Vector2(185, 325), armor = &"plate", skin = Color("d2ae97"), dye = Color("e092ed"), size = 1.21},
]
const KING := &"zombie_20"
static var _zombies: Dictionary[StringName, Dictionary] = {}


static func zombie_name(number: int) -> StringName:
	return StringName("zombie_%02d" % number)


static func _zombie_skin(kind: StringName) -> Dictionary:
	if _zombies.has(kind):
		return _zombies[kind]
	var number := kind.trim_prefix("zombie_").to_int()
	if number < 1 or number > UNDEAD.size() or zombie_name(number) != kind:
		return {}
	var outfit: Dictionary = UNDEAD[number - 1]
	# Keep the registered canvas and swap only its visible area, without
	# resampling, copying pixels or loading the cemetery art in the village.
	var face := AtlasTexture.new()
	face.atlas = load("res://content/contracts/head%d.png" % number)
	if face.atlas == null:
		return {}
	var spec: Dictionary = EmberGuard.ART.PARTS.head
	face.region = Rect2(Vector2.ZERO, face.atlas.get_size())
	face.margin = Rect2(Vector2.ZERO, spec.texture.get_size() - face.region.size)
	var skin: Dictionary = SKINS.get(outfit.armor, {armor = outfit.armor}).duplicate()
	skin.head = face
	skin.offsets = {&"head": spec.pivot_px - outfit.nape}
	skin.scales = {&"head": Vector2.ONE * (355.0 / face.region.size.y)}
	skin.tone = outfit.skin
	skin.size = outfit.size
	skin.cloth_tint = outfit.dye
	skin.arm_tint = Color.WHITE
	if kind == KING:
		skin.cape = SKINS.velzar.cape
	_zombies[kind] = skin
	return skin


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
	if not is_instance_valid(rig) or not rig.is_node_ready():
		return false
	var zombie := kind.begins_with("zombie_")
	var skin: Dictionary = _zombie_skin(kind) if zombie else SKINS.get(kind, {})
	if skin.is_empty():
		return false
	var summoner := kind == &"summoner"
	var lord := skin.has(&"sword")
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
		if kind == &"boss" or lord:
			paint.merge(BOSS_HANDS, true)
		profile = skin.profile
	var scales: Dictionary = skin.get(&"scales", {})
	var layers := {}
	var offsets: Dictionary = skin.get(&"offsets", {} if summoner else WARRIOR_OFFSETS)
	if lord:
		offsets = LORD_OFFSETS.merged(offsets)
		# The cuffs are painted from the front and cover the bases of the palms.
		layers[&"near_bracer"] = EmberGuard.DRAW_DEPTHS.near_hand + 1
		layers[&"far_bracer"] = EmberGuard.DRAW_DEPTHS.far_hand + 1
		# The neck is part of the head painting. Its lower edge tucks into the collar.
		layers[&"neck"] = EmberGuard.DRAW_DEPTHS.head + 1
		if kind == &"gornox":
			# Let the round furnace hang over the chain without covering its vents.
			layers[&"belt"] = EmberGuard.DRAW_DEPTHS.torso - 1
		scales = LORD_BUILD.merged(skin.scales)
	rig.set_costume(paint, profile, offsets, scales, layers)
	# Detach the cape when Velzar's rig returns to the pool.
	rig.mount_equipment(&"back_gear", skin.get(&"cape"), Vector2(280, 68), 0.135)
	if lord:
		# Boss blades use one offhand grip even when longer than a player's greatsword.
		if rig.held_item_info(kind).is_empty() and not rig.register_held_item(
				kind, skin.sword, skin.grip, skin.tip, LORD_REACH / skin.grip.distance_to(skin.tip)):
			return false
		if not rig.equip_hand(&"far", kind):
			return false
	elif summoner:
		# Register once on this actor. Grip in the leather wrap, tip at the gem's core.
		if rig.held_item_info(EmberGuard.RITUAL_STAFF).is_empty() and not rig.register_held_item(
				EmberGuard.RITUAL_STAFF, STAFF, Vector2(88, 521), Vector2(88, 86), 0.14, &"none"):
			return false
		if not rig.equip_hand(&"far", EmberGuard.RITUAL_STAFF):
			return false
	rig.set_equipment_visible(&"scarf_tail", false)
	var head := rig.get_part(&"head")
	head.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var cloth: Color = skin.get(&"cloth_tint", Color.WHITE)
	rig.get_part(&"neck").self_modulate = Color.WHITE if lord else cloth
	for part: StringName in [&"pelvis", &"near_thigh", &"far_thigh"]:
		rig.get_part(part).self_modulate = cloth
	for part: StringName in [&"torso", &"belt", &"near_pauldron", &"far_pauldron"]:
		rig.get_part(part).self_modulate = cloth if zombie else Color.WHITE
	if not _materials.has(kind):
		var material := ShaderMaterial.new()
		material.shader = FLESH
		material.set_shader_parameter(&"tone", skin.tone)
		material.set_shader_parameter(&"undead", zombie)
		_materials[kind] = material
	if zombie and paint.has(&"torso"):
		var torso := rig.get_part(&"torso")
		torso.use_parent_material = false
		torso.material = _materials[kind]
		torso.self_modulate = Color.WHITE
	for part: StringName in EXPOSED:
		var painted := paint.has(part) and (not zombie or part == &"neck")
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

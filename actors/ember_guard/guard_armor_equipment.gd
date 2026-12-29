extends RefCounted
## Artwork is registered in the existing body and arm pixel spaces.

const ART := preload("res://actors/ember_guard/guard_art.gd")
const WAIST := preload("res://actors/ember_guard/guard_waist_armor.gd")
const NEAR_BARE_FOREARM := preload("res://actors/ember_guard/art/arms/near-bare-forearm.png")
const FAR_BARE_FOREARM := preload("res://actors/ember_guard/art/arms/far-bare-forearm.png")
const DEFAULT_ID := &"ember_guard"
const IDS: Array[StringName] = [
	DEFAULT_ID, &"leather", &"chainmail", &"plate",
	&"forge", &"grove", &"frostfang", &"bone",
	&"hauberk", &"scale", &"blacksteel",
]
const LABELS := {DEFAULT_ID: "Ember Guard", &"leather": "Leather Armor",
	&"chainmail": "Chainmail Armor", &"plate": "Plate Armor",
	&"forge": "Forge Armor", &"grove": "Grove Armor",
	&"frostfang": "Frostfang Armor", &"bone": "Bone Armor",
	&"hauberk": "Hauberk Armor", &"scale": "Scale Armor", &"blacksteel": "Blacksteel Armor"}
const BODY: Array[StringName] = [&"torso", &"near_upper_arm", &"far_upper_arm", &"near_forearm", &"far_forearm"]
const OVERLAYS: Array[StringName] = [&"near_pauldron", &"far_pauldron", &"near_bracer", &"far_bracer"]
const PARTS: Array[StringName] = [
	&"torso", &"near_upper_arm", &"far_upper_arm", &"near_forearm", &"far_forearm",
	&"near_pauldron", &"far_pauldron", &"near_bracer", &"far_bracer",
]
const ORIGINAL := {
	&"torso": ART.PARTS[&"torso"].texture,
	&"profile_torso": ART.PROFILE_PARTS[&"torso"].texture,
	&"near_upper_arm": ART.PARTS[&"near_upper_arm"].texture,
	&"far_upper_arm": ART.PARTS[&"far_upper_arm"].texture,
	&"near_forearm": ART.PARTS[&"near_forearm"].texture,
	&"far_forearm": ART.PARTS[&"far_forearm"].texture,
	&"near_pauldron": ART.PARTS[&"near_pauldron"].texture,
	&"near_bracer": ART.PARTS[&"near_bracer"].texture,
	&"far_bracer": ART.PARTS[&"far_bracer"].texture,
}
const SETS := {
	DEFAULT_ID: ORIGINAL,
	&"leather": {
		&"torso": preload("res://actors/ember_guard/art/armor/leather/torso.png"),
		&"profile_torso": preload("res://actors/ember_guard/art/armor/leather/profile-torso.png"),
		&"near_upper_arm": preload("res://actors/ember_guard/art/armor/leather/near-upper-arm.png"),
		&"far_upper_arm": preload("res://actors/ember_guard/art/armor/leather/far-upper-arm.png"),
		&"near_forearm": preload("res://actors/ember_guard/art/armor/leather/near-forearm.png"),
		&"far_forearm": preload("res://actors/ember_guard/art/armor/leather/far-forearm.png"),
		&"near_bracer": preload("res://actors/ember_guard/art/armor/leather/near-bracer.png"),
		&"far_bracer": preload("res://actors/ember_guard/art/armor/leather/far-bracer.png"),
	},
	&"chainmail": {
		&"torso": preload("res://actors/ember_guard/art/armor/chainmail/torso.png"),
		&"profile_torso": preload("res://actors/ember_guard/art/armor/chainmail/profile-torso.png"),
		&"near_upper_arm": preload("res://actors/ember_guard/art/armor/chainmail/near-upper-arm.png"),
		&"far_upper_arm": preload("res://actors/ember_guard/art/armor/chainmail/far-upper-arm.png"),
		&"near_forearm": preload("res://actors/ember_guard/art/armor/chainmail/near-forearm.png"),
		&"far_forearm": preload("res://actors/ember_guard/art/armor/chainmail/far-forearm.png"),
		&"near_bracer": preload("res://actors/ember_guard/art/armor/chainmail/near-bracer.png"),
		&"far_bracer": preload("res://actors/ember_guard/art/armor/chainmail/far-bracer.png"),
		&"near_pauldron": preload("res://actors/ember_guard/art/armor/chainmail/near-pauldron.png"),
		&"far_pauldron": preload("res://actors/ember_guard/art/armor/chainmail/far-pauldron.png"),
	},
	&"plate": {
		&"torso": preload("res://actors/ember_guard/art/armor/plate/torso.png"),
		&"profile_torso": preload("res://actors/ember_guard/art/armor/plate/profile-torso.png"),
		&"near_upper_arm": preload("res://actors/ember_guard/art/armor/plate/near-upper-arm.png"),
		&"far_upper_arm": preload("res://actors/ember_guard/art/armor/plate/far-upper-arm.png"),
		&"near_forearm": preload("res://actors/ember_guard/art/armor/plate/near-forearm.png"),
		&"far_forearm": preload("res://actors/ember_guard/art/armor/plate/far-forearm.png"),
		&"near_bracer": preload("res://actors/ember_guard/art/armor/plate/near-bracer.png"),
		&"far_bracer": preload("res://actors/ember_guard/art/armor/plate/far-bracer.png"),
		&"near_pauldron": preload("res://actors/ember_guard/art/armor/plate/near-pauldron.png"),
		&"far_pauldron": preload("res://actors/ember_guard/art/armor/plate/far-pauldron.png"),
	},
	&"forge": {
		&"torso": preload("res://actors/ember_guard/art/armor/forge/torso.png"),
		&"profile_torso": preload("res://actors/ember_guard/art/armor/forge/profile-torso.png"),
		&"near_upper_arm": preload("res://actors/ember_guard/art/armor/forge/near-upper-arm.png"),
		&"far_upper_arm": preload("res://actors/ember_guard/art/armor/forge/far-upper-arm.png"),
		&"near_forearm": NEAR_BARE_FOREARM,
		&"far_forearm": FAR_BARE_FOREARM,
		&"near_bracer": preload("res://actors/ember_guard/art/armor/forge/near-bracer.png"),
		&"far_bracer": preload("res://actors/ember_guard/art/armor/forge/far-bracer.png"),
		&"near_pauldron": preload("res://actors/ember_guard/art/armor/forge/near-pauldron.png"),
		&"far_pauldron": preload("res://actors/ember_guard/art/armor/forge/far-pauldron.png"),
	},
	&"grove": {
		&"torso": preload("res://actors/ember_guard/art/armor/grove/torso.png"),
		&"profile_torso": preload("res://actors/ember_guard/art/armor/grove/profile-torso.png"),
		&"near_upper_arm": preload("res://actors/ember_guard/art/armor/grove/near-upper-arm.png"),
		&"far_upper_arm": preload("res://actors/ember_guard/art/armor/grove/far-upper-arm.png"),
		&"near_forearm": preload("res://actors/ember_guard/art/armor/grove/near-forearm.png"),
		&"far_forearm": preload("res://actors/ember_guard/art/armor/grove/far-forearm.png"),
		&"near_bracer": preload("res://actors/ember_guard/art/armor/grove/near-bracer.png"),
		&"far_bracer": preload("res://actors/ember_guard/art/armor/grove/far-bracer.png"),
		&"near_pauldron": preload("res://actors/ember_guard/art/armor/grove/near-pauldron.png"),
		&"far_pauldron": preload("res://actors/ember_guard/art/armor/grove/far-pauldron.png"),
	},
	&"frostfang": {
		&"torso": preload("res://actors/ember_guard/art/armor/frostfang/torso.png"),
		&"profile_torso": preload("res://actors/ember_guard/art/armor/frostfang/profile-torso.png"),
		&"near_upper_arm": preload("res://actors/ember_guard/art/armor/frostfang/near-upper-arm.png"),
		&"far_upper_arm": preload("res://actors/ember_guard/art/armor/frostfang/far-upper-arm.png"),
		&"near_forearm": preload("res://actors/ember_guard/art/armor/frostfang/near-forearm.png"),
		&"far_forearm": preload("res://actors/ember_guard/art/armor/frostfang/far-forearm.png"),
		&"near_bracer": preload("res://actors/ember_guard/art/armor/frostfang/near-bracer.png"),
		&"far_bracer": preload("res://actors/ember_guard/art/armor/frostfang/far-bracer.png"),
		&"near_pauldron": preload("res://actors/ember_guard/art/armor/frostfang/near-pauldron.png"),
		&"far_pauldron": preload("res://actors/ember_guard/art/armor/frostfang/far-pauldron.png"),
	},
	&"bone": {
		&"torso": preload("res://actors/ember_guard/art/armor/bone/torso.png"),
		&"profile_torso": preload("res://actors/ember_guard/art/armor/bone/profile-torso.png"),
		&"near_upper_arm": preload("res://actors/ember_guard/art/armor/bone/near-upper-arm.png"),
		&"far_upper_arm": preload("res://actors/ember_guard/art/armor/bone/far-upper-arm.png"),
		&"near_forearm": NEAR_BARE_FOREARM,
		&"far_forearm": FAR_BARE_FOREARM,
		&"near_bracer": preload("res://actors/ember_guard/art/armor/bone/near-bracer.png"),
		&"far_bracer": preload("res://actors/ember_guard/art/armor/bone/far-bracer.png"),
		&"near_pauldron": preload("res://actors/ember_guard/art/armor/bone/near-pauldron.png"),
		&"far_pauldron": preload("res://actors/ember_guard/art/armor/bone/far-pauldron.png"),
	},
	&"hauberk": {
		&"torso": preload("res://actors/ember_guard/art/armor/hauberk/torso.png"),
		&"profile_torso": preload("res://actors/ember_guard/art/armor/hauberk/profile-torso.png"),
		&"near_upper_arm": preload("res://actors/ember_guard/art/armor/hauberk/near-upper-arm.png"),
		&"far_upper_arm": preload("res://actors/ember_guard/art/armor/hauberk/far-upper-arm.png"),
		&"near_forearm": preload("res://actors/ember_guard/art/armor/hauberk/near-forearm.png"),
		&"far_forearm": preload("res://actors/ember_guard/art/armor/hauberk/far-forearm.png"),
		&"near_bracer": preload("res://actors/ember_guard/art/armor/hauberk/near-bracer.png"),
		&"far_bracer": preload("res://actors/ember_guard/art/armor/hauberk/far-bracer.png"),
		&"near_pauldron": preload("res://actors/ember_guard/art/armor/hauberk/near-pauldron.png"),
		&"far_pauldron": preload("res://actors/ember_guard/art/armor/hauberk/far-pauldron.png"),
	},
	&"scale": {
		&"torso": preload("res://actors/ember_guard/art/armor/scale/torso.png"),
		&"profile_torso": preload("res://actors/ember_guard/art/armor/scale/profile-torso.png"),
		&"near_upper_arm": preload("res://actors/ember_guard/art/armor/scale/near-upper-arm.png"),
		&"far_upper_arm": preload("res://actors/ember_guard/art/armor/scale/far-upper-arm.png"),
		&"near_forearm": preload("res://actors/ember_guard/art/armor/scale/near-forearm.png"),
		&"far_forearm": preload("res://actors/ember_guard/art/armor/scale/far-forearm.png"),
		&"near_bracer": preload("res://actors/ember_guard/art/armor/scale/near-bracer.png"),
		&"far_bracer": preload("res://actors/ember_guard/art/armor/scale/far-bracer.png"),
		&"near_pauldron": preload("res://actors/ember_guard/art/armor/scale/near-pauldron.png"),
		&"far_pauldron": preload("res://actors/ember_guard/art/armor/scale/far-pauldron.png"),
	},
	&"blacksteel": {
		&"torso": preload("res://actors/ember_guard/art/armor/blacksteel/torso.png"),
		&"profile_torso": preload("res://actors/ember_guard/art/armor/blacksteel/profile-torso.png"),
		&"near_upper_arm": preload("res://actors/ember_guard/art/armor/blacksteel/near-upper-arm.png"),
		&"far_upper_arm": preload("res://actors/ember_guard/art/armor/blacksteel/far-upper-arm.png"),
		&"near_forearm": preload("res://actors/ember_guard/art/armor/blacksteel/near-forearm.png"),
		&"far_forearm": preload("res://actors/ember_guard/art/armor/blacksteel/far-forearm.png"),
		&"near_bracer": preload("res://actors/ember_guard/art/armor/blacksteel/near-bracer.png"),
		&"far_bracer": preload("res://actors/ember_guard/art/armor/blacksteel/far-bracer.png"),
		&"near_pauldron": preload("res://actors/ember_guard/art/armor/blacksteel/near-pauldron.png"),
		&"far_pauldron": preload("res://actors/ember_guard/art/armor/blacksteel/far-pauldron.png"),
	},
}


static func info(id: StringName) -> Dictionary:
	id = DEFAULT_ID if id.is_empty() else id
	if not SETS.has(id):
		return {}
	return {&"label": LABELS[id], &"icon": SETS[id][&"torso"]}


static func resolve(id: StringName) -> Dictionary:
	var textures: Dictionary = SETS.get(id, {})
	if textures.is_empty():
		return {}
	var issues := registration_issues(textures)
	if not issues.is_empty():
		push_warning("Cannot equip armor %s: %s." % [id, ", ".join(issues)])
		return {}
	return textures


static func registration_issues(textures: Dictionary) -> PackedStringArray:
	var issues := PackedStringArray()
	for id: StringName in PARTS:
		var registered: Texture2D = ORIGINAL.get(id, ORIGINAL[&"far_upper_arm"])
		_check_paint(id, textures.get(id), registered, id in BODY, issues)
	_check_paint(&"profile_torso", textures.get(&"profile_torso"), ORIGINAL[&"profile_torso"], true, issues)
	return issues


static func _check_paint(id: StringName, paint: Variant, registered: Texture2D,
		required: bool, issues: PackedStringArray) -> void:
	if paint == null:
		if required:
			issues.append("missing %s" % id)
	elif not paint is Texture2D:
		issues.append("invalid texture for %s" % id)
	elif paint.get_size() != registered.get_size():
		issues.append("wrong dimensions for %s" % id)


static func texture_for(textures: Dictionary, part: StringName, registration: Texture2D) -> Texture2D:
	if part not in PARTS:
		return registration
	if part == &"torso" and registration == ORIGINAL[&"profile_torso"]:
		return textures[&"profile_torso"]
	return textures.get(part)

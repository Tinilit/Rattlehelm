extends RefCounted

const ART := preload("res://actors/ember_guard/guard_art.gd")
const DEFAULT_ID := &"ember_guard"
const ARMOR_MATCHES := {DEFAULT_ID: DEFAULT_ID, &"leather": &"leather",
	&"chainmail": &"chainmail", &"plate": &"plate"}
const IDS: Array[StringName] = [DEFAULT_ID, &"forest_scout", &"crimson_mercenary",
	&"iron_wanderer", &"desert_raider", &"leather", &"chainmail", &"plate", &"diagnostic"]
const PARTS: Array[StringName] = [&"pelvis", &"near_thigh", &"far_thigh", &"near_lower_leg", &"far_lower_leg"]
const LABELS := {
	DEFAULT_ID: "Ember Guard", &"forest_scout": "Forest Scout", &"crimson_mercenary": "Crimson Mercenary",
	&"iron_wanderer": "Iron Wanderer", &"desert_raider": "Desert Raider",
	&"leather": "Leather Legwear", &"chainmail": "Chainmail Legwear", &"plate": "Plate Legwear",
	&"diagnostic": "Near/Far Diagnostic",
}
const HEM_FLEX := {DEFAULT_ID: 0.68, &"leather": 0.68, &"chainmail": 0.52,
	&"plate": 0.46, &"iron_wanderer": 0.46}
# These paintings share the original per-view pixel registration and contact landmarks.
const PROFILE_PARTS := {&"pelvis": &"profile_pelvis", &"near_lower_leg": &"near_profile_lower_leg"}
const ORIGINAL := {
	&"pelvis": ART.PARTS[&"pelvis"].texture,
	&"hem_rear": preload("res://actors/ember_guard/art/center/hem-rear.png"),
	&"near_thigh": ART.PARTS[&"near_thigh"].texture,
	&"far_thigh": ART.PARTS[&"far_thigh"].texture,
	&"near_lower_leg": ART.PARTS[&"near_lower_leg"].texture,
	&"far_lower_leg": ART.PARTS[&"far_lower_leg"].texture,
	&"profile_pelvis": ART.PROFILE_PARTS[&"pelvis"].texture,
	&"near_profile_lower_leg": ART.PROFILE_PARTS[&"near_lower_leg"].texture,
}
const TEXTURES := {
	DEFAULT_ID: ORIGINAL,
	&"forest_scout": {
		&"pelvis": preload("res://actors/ember_guard/art/legs/sets/forest_scout/pelvis.png"),
		&"hem_rear": preload("res://actors/ember_guard/art/legs/sets/forest_scout/hem-rear.png"),
		&"profile_pelvis": preload("res://actors/ember_guard/art/legs/sets/forest_scout/pelvis-profile.png"),
		&"near_thigh": preload("res://actors/ember_guard/art/legs/sets/forest_scout/near-thigh.png"),
		&"far_thigh": preload("res://actors/ember_guard/art/legs/sets/forest_scout/far-thigh.png"),
		&"near_lower_leg": preload("res://actors/ember_guard/art/legs/sets/forest_scout/near-lower-leg.png"),
		&"far_lower_leg": preload("res://actors/ember_guard/art/legs/sets/forest_scout/far-lower-leg.png"),
		&"near_profile_lower_leg": preload("res://actors/ember_guard/art/legs/sets/forest_scout/near-lower-leg-profile.png"),
	},
	&"crimson_mercenary": {
		&"pelvis": preload("res://actors/ember_guard/art/legs/sets/crimson_mercenary/pelvis.png"),
		&"hem_rear": preload("res://actors/ember_guard/art/legs/sets/crimson_mercenary/hem-rear.png"),
		&"profile_pelvis": preload("res://actors/ember_guard/art/legs/sets/crimson_mercenary/pelvis-profile.png"),
		&"near_thigh": preload("res://actors/ember_guard/art/legs/sets/crimson_mercenary/near-thigh.png"),
		&"far_thigh": preload("res://actors/ember_guard/art/legs/sets/crimson_mercenary/far-thigh.png"),
		&"near_lower_leg": preload("res://actors/ember_guard/art/legs/sets/crimson_mercenary/near-lower-leg.png"),
		&"far_lower_leg": preload("res://actors/ember_guard/art/legs/sets/crimson_mercenary/far-lower-leg.png"),
		&"near_profile_lower_leg": preload("res://actors/ember_guard/art/legs/sets/crimson_mercenary/near-lower-leg-profile.png"),
	},
	&"iron_wanderer": {
		&"pelvis": preload("res://actors/ember_guard/art/legs/sets/iron_wanderer/pelvis.png"),
		&"hem_rear": preload("res://actors/ember_guard/art/legs/sets/iron_wanderer/hem-rear.png"),
		&"profile_pelvis": preload("res://actors/ember_guard/art/legs/sets/iron_wanderer/pelvis-profile.png"),
		&"near_thigh": preload("res://actors/ember_guard/art/legs/sets/iron_wanderer/near-thigh.png"),
		&"far_thigh": preload("res://actors/ember_guard/art/legs/sets/iron_wanderer/far-thigh.png"),
		&"near_lower_leg": preload("res://actors/ember_guard/art/legs/sets/iron_wanderer/near-lower-leg.png"),
		&"far_lower_leg": preload("res://actors/ember_guard/art/legs/sets/iron_wanderer/far-lower-leg.png"),
		&"near_profile_lower_leg": preload("res://actors/ember_guard/art/legs/sets/iron_wanderer/near-lower-leg-profile.png"),
	},
	&"desert_raider": {
		&"pelvis": preload("res://actors/ember_guard/art/legs/sets/desert_raider/pelvis.png"),
		&"hem_rear": preload("res://actors/ember_guard/art/legs/sets/desert_raider/hem-rear.png"),
		&"profile_pelvis": preload("res://actors/ember_guard/art/legs/sets/desert_raider/pelvis-profile.png"),
		&"near_thigh": preload("res://actors/ember_guard/art/legs/sets/desert_raider/near-thigh.png"),
		&"far_thigh": preload("res://actors/ember_guard/art/legs/sets/desert_raider/far-thigh.png"),
		&"near_lower_leg": preload("res://actors/ember_guard/art/legs/sets/desert_raider/near-lower-leg.png"),
		&"far_lower_leg": preload("res://actors/ember_guard/art/legs/sets/desert_raider/far-lower-leg.png"),
		&"near_profile_lower_leg": preload("res://actors/ember_guard/art/legs/sets/desert_raider/near-lower-leg-profile.png"),
	},
	&"leather": {
		&"pelvis": preload("res://actors/ember_guard/art/legs/sets/leather/pelvis.png"),
		&"hem_rear": preload("res://actors/ember_guard/art/legs/sets/leather/hem-rear.png"),
		&"profile_pelvis": preload("res://actors/ember_guard/art/legs/sets/leather/pelvis-profile.png"),
		&"near_thigh": preload("res://actors/ember_guard/art/legs/sets/leather/near-thigh.png"),
		&"far_thigh": preload("res://actors/ember_guard/art/legs/sets/leather/far-thigh.png"),
		&"near_lower_leg": preload("res://actors/ember_guard/art/legs/sets/leather/near-lower-leg.png"),
		&"far_lower_leg": preload("res://actors/ember_guard/art/legs/sets/leather/far-lower-leg.png"),
		&"near_profile_lower_leg": preload("res://actors/ember_guard/art/legs/sets/leather/near-lower-leg-profile.png"),
	},
	&"chainmail": {
		&"pelvis": preload("res://actors/ember_guard/art/legs/sets/chainmail/pelvis.png"),
		&"hem_rear": preload("res://actors/ember_guard/art/legs/sets/chainmail/hem-rear.png"),
		&"profile_pelvis": preload("res://actors/ember_guard/art/legs/sets/chainmail/pelvis-profile.png"),
		&"near_thigh": preload("res://actors/ember_guard/art/legs/sets/chainmail/near-thigh.png"),
		&"far_thigh": preload("res://actors/ember_guard/art/legs/sets/chainmail/far-thigh.png"),
		&"near_lower_leg": preload("res://actors/ember_guard/art/legs/sets/chainmail/near-lower-leg.png"),
		&"far_lower_leg": preload("res://actors/ember_guard/art/legs/sets/chainmail/far-lower-leg.png"),
		&"near_profile_lower_leg": preload("res://actors/ember_guard/art/legs/sets/chainmail/near-lower-leg-profile.png"),
	},
	&"plate": {
		&"pelvis": preload("res://actors/ember_guard/art/legs/sets/plate/pelvis.png"),
		&"hem_rear": preload("res://actors/ember_guard/art/legs/sets/plate/hem-rear.png"),
		&"profile_pelvis": preload("res://actors/ember_guard/art/legs/sets/plate/pelvis-profile.png"),
		&"near_thigh": preload("res://actors/ember_guard/art/legs/sets/plate/near-thigh.png"),
		&"far_thigh": preload("res://actors/ember_guard/art/legs/sets/plate/far-thigh.png"),
		&"near_lower_leg": preload("res://actors/ember_guard/art/legs/sets/plate/near-lower-leg.png"),
		&"far_lower_leg": preload("res://actors/ember_guard/art/legs/sets/plate/far-lower-leg.png"),
		&"near_profile_lower_leg": preload("res://actors/ember_guard/art/legs/sets/plate/near-lower-leg-profile.png"),
	},
	&"diagnostic": {
		&"pelvis": preload("res://actors/ember_guard/art/legs/sets/diagnostic/pelvis.png"),
		&"hem_rear": preload("res://actors/ember_guard/art/legs/sets/diagnostic/hem-rear.png"),
		&"profile_pelvis": preload("res://actors/ember_guard/art/legs/sets/diagnostic/pelvis-profile.png"),
		&"near_thigh": preload("res://actors/ember_guard/art/legs/sets/diagnostic/near-thigh.png"),
		&"far_thigh": preload("res://actors/ember_guard/art/legs/sets/diagnostic/far-thigh.png"),
		&"near_lower_leg": preload("res://actors/ember_guard/art/legs/sets/diagnostic/near-lower-leg.png"),
		&"far_lower_leg": preload("res://actors/ember_guard/art/legs/sets/diagnostic/far-lower-leg.png"),
		&"near_profile_lower_leg": preload("res://actors/ember_guard/art/legs/sets/diagnostic/near-lower-leg-profile.png"),
	},
}


static func for_armor(armor_id: StringName) -> StringName:
	return ARMOR_MATCHES.get(DEFAULT_ID if armor_id.is_empty() else armor_id, &"")


static func hem_flex(id: StringName) -> float:
	return HEM_FLEX.get(id, 1.0)


static func info(id: StringName) -> Dictionary:
	id = DEFAULT_ID if id.is_empty() else id
	if id not in IDS:
		return {}
	var textures: Dictionary = TEXTURES.get(id, {})
	return {&"label": LABELS[id], &"icon": textures.get(&"near_lower_leg"),
		&"diagnostic": id == &"diagnostic"}


static func resolve(id: StringName) -> Dictionary:
	if id not in IDS:
		return {}
	var textures: Dictionary = TEXTURES.get(id, {})
	var issues := registration_issues(textures)
	if not issues.is_empty():
		push_warning("Cannot equip lower-body set %s: %s." % [id, ", ".join(issues)])
		return {}
	return textures


static func registration_issues(textures: Dictionary) -> PackedStringArray:
	var issues := PackedStringArray()
	for part: StringName in ORIGINAL:
		var paint: Variant = textures.get(part)
		if paint == null:
			issues.append("missing %s" % part)
		elif not paint is Texture2D:
			issues.append("invalid texture for %s" % part)
		elif paint.get_size() != ORIGINAL[part].get_size():
			issues.append("wrong dimensions for %s" % part)
	return issues


static func texture_for(textures: Dictionary, part: StringName, registration: Texture2D) -> Texture2D:
	if part not in PARTS:
		return registration
	if PROFILE_PARTS.has(part) and registration == ART.PROFILE_PARTS[part].texture:
		part = PROFILE_PARTS[part]
	return textures[part]

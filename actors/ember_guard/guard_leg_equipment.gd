extends RefCounted

const ART := preload("res://actors/ember_guard/guard_art.gd")
const DEFAULT_ID := &"ember_guard"
const IDS: Array[StringName] = [DEFAULT_ID, &"forest_scout", &"crimson_mercenary",
	&"iron_wanderer", &"desert_raider", &"diagnostic"]
const PARTS: Array[StringName] = [&"near_thigh", &"far_thigh", &"near_lower_leg", &"far_lower_leg"]
const LABELS := {
	DEFAULT_ID: "Ember Guard", &"forest_scout": "Forest Scout", &"crimson_mercenary": "Crimson Mercenary",
	&"iron_wanderer": "Iron Wanderer", &"desert_raider": "Desert Raider", &"diagnostic": "Near/Far Diagnostic",
}
# These paintings share the original per-view pixel registration and contact landmarks.
const TEXTURES := {
	&"forest_scout": {
		&"near_thigh": preload("res://actors/ember_guard/art/legs/sets/forest_scout/near-thigh.png"),
		&"far_thigh": preload("res://actors/ember_guard/art/legs/sets/forest_scout/far-thigh.png"),
		&"near_lower_leg": preload("res://actors/ember_guard/art/legs/sets/forest_scout/near-lower-leg.png"),
		&"far_lower_leg": preload("res://actors/ember_guard/art/legs/sets/forest_scout/far-lower-leg.png"),
		&"near_profile_lower_leg": preload("res://actors/ember_guard/art/legs/sets/forest_scout/near-lower-leg-profile.png"),
	},
	&"crimson_mercenary": {
		&"near_thigh": preload("res://actors/ember_guard/art/legs/sets/crimson_mercenary/near-thigh.png"),
		&"far_thigh": preload("res://actors/ember_guard/art/legs/sets/crimson_mercenary/far-thigh.png"),
		&"near_lower_leg": preload("res://actors/ember_guard/art/legs/sets/crimson_mercenary/near-lower-leg.png"),
		&"far_lower_leg": preload("res://actors/ember_guard/art/legs/sets/crimson_mercenary/far-lower-leg.png"),
		&"near_profile_lower_leg": preload("res://actors/ember_guard/art/legs/sets/crimson_mercenary/near-lower-leg-profile.png"),
	},
	&"iron_wanderer": {
		&"near_thigh": preload("res://actors/ember_guard/art/legs/sets/iron_wanderer/near-thigh.png"),
		&"far_thigh": preload("res://actors/ember_guard/art/legs/sets/iron_wanderer/far-thigh.png"),
		&"near_lower_leg": preload("res://actors/ember_guard/art/legs/sets/iron_wanderer/near-lower-leg.png"),
		&"far_lower_leg": preload("res://actors/ember_guard/art/legs/sets/iron_wanderer/far-lower-leg.png"),
		&"near_profile_lower_leg": preload("res://actors/ember_guard/art/legs/sets/iron_wanderer/near-lower-leg-profile.png"),
	},
	&"desert_raider": {
		&"near_thigh": preload("res://actors/ember_guard/art/legs/sets/desert_raider/near-thigh.png"),
		&"far_thigh": preload("res://actors/ember_guard/art/legs/sets/desert_raider/far-thigh.png"),
		&"near_lower_leg": preload("res://actors/ember_guard/art/legs/sets/desert_raider/near-lower-leg.png"),
		&"far_lower_leg": preload("res://actors/ember_guard/art/legs/sets/desert_raider/far-lower-leg.png"),
		&"near_profile_lower_leg": preload("res://actors/ember_guard/art/legs/sets/desert_raider/near-lower-leg-profile.png"),
	},
	&"diagnostic": {
		&"near_thigh": preload("res://actors/ember_guard/art/legs/sets/diagnostic/near-thigh.png"),
		&"far_thigh": preload("res://actors/ember_guard/art/legs/sets/diagnostic/far-thigh.png"),
		&"near_lower_leg": preload("res://actors/ember_guard/art/legs/sets/diagnostic/near-lower-leg.png"),
		&"far_lower_leg": preload("res://actors/ember_guard/art/legs/sets/diagnostic/far-lower-leg.png"),
		&"near_profile_lower_leg": preload("res://actors/ember_guard/art/legs/sets/diagnostic/near-lower-leg-profile.png"),
	},
}


static func info(id: StringName) -> Dictionary:
	id = DEFAULT_ID if id.is_empty() else id
	if id not in IDS:
		return {}
	var original: Texture2D = ART.PARTS[&"near_lower_leg"].texture
	return {&"label": LABELS[id], &"icon": texture_for(id, &"near_lower_leg", original),
		&"diagnostic": id == &"diagnostic"}


static func texture_for(set_id: StringName, part: StringName, registration: Texture2D) -> Texture2D:
	if set_id == DEFAULT_ID or part not in PARTS:
		return registration
	if part == &"near_lower_leg" and registration == ART.PROFILE_PARTS[&"near_lower_leg"].texture:
		part = &"near_profile_lower_leg"
	return TEXTURES.get(set_id, {}).get(part, registration)

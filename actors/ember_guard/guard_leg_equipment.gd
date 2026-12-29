extends RefCounted

const ART := preload("res://actors/ember_guard/guard_art.gd")
const DEFAULT_ID := &"ember_guard"
const IDS: Array[StringName] = [
	DEFAULT_ID, &"leather", &"chainmail", &"plate",
	&"forge", &"grove", &"frostfang", &"bone",
	&"hauberk", &"scale", &"blacksteel",
]
const PARTS: Array[StringName] = [&"pelvis", &"near_thigh", &"far_thigh", &"near_lower_leg", &"far_lower_leg"]
const LABELS := {
	DEFAULT_ID: "Ember Guard",
	&"leather": "Leather Legwear", &"chainmail": "Chainmail Legwear", &"plate": "Plate Legwear",
	&"forge": "Forge Legwear", &"grove": "Grove Legwear",
	&"frostfang": "Frostfang Legwear", &"bone": "Bone Legwear",
	&"hauberk": "Hauberk Legwear", &"scale": "Scale Legwear", &"blacksteel": "Blacksteel Legwear",
}
# These paintings share the original per-view pixel registration and contact landmarks.
const PROFILE_PARTS := {&"pelvis": &"profile_pelvis", &"near_lower_leg": &"near_profile_lower_leg"}
const ORIGINAL := {
	&"pelvis": ART.PARTS[&"pelvis"].texture,
	&"near_thigh": ART.PARTS[&"near_thigh"].texture,
	&"far_thigh": ART.PARTS[&"far_thigh"].texture,
	&"near_lower_leg": ART.PARTS[&"near_lower_leg"].texture,
	&"far_lower_leg": ART.PARTS[&"far_lower_leg"].texture,
	&"profile_pelvis": ART.PROFILE_PARTS[&"pelvis"].texture,
	&"near_profile_lower_leg": ART.PROFILE_PARTS[&"near_lower_leg"].texture,
}
const TEXTURES := {
	DEFAULT_ID: ORIGINAL,
	&"leather": {
		&"pelvis": preload("res://actors/ember_guard/art/legs/sets/leather/pelvis.png"),
		&"profile_pelvis": preload("res://actors/ember_guard/art/legs/sets/leather/pelvis-profile.png"),
		&"near_thigh": preload("res://actors/ember_guard/art/legs/sets/leather/near-thigh.png"),
		&"far_thigh": preload("res://actors/ember_guard/art/legs/sets/leather/far-thigh.png"),
		&"near_lower_leg": preload("res://actors/ember_guard/art/legs/sets/leather/near-lower-leg.png"),
		&"far_lower_leg": preload("res://actors/ember_guard/art/legs/sets/leather/far-lower-leg.png"),
		&"near_profile_lower_leg": preload("res://actors/ember_guard/art/legs/sets/leather/near-lower-leg-profile.png"),
	},
	&"chainmail": {
		&"pelvis": preload("res://actors/ember_guard/art/legs/sets/chainmail/pelvis.png"),
		&"profile_pelvis": preload("res://actors/ember_guard/art/legs/sets/chainmail/pelvis-profile.png"),
		&"near_thigh": preload("res://actors/ember_guard/art/legs/sets/chainmail/near-thigh.png"),
		&"far_thigh": preload("res://actors/ember_guard/art/legs/sets/chainmail/far-thigh.png"),
		&"near_lower_leg": preload("res://actors/ember_guard/art/legs/sets/chainmail/near-lower-leg.png"),
		&"far_lower_leg": preload("res://actors/ember_guard/art/legs/sets/chainmail/far-lower-leg.png"),
		&"near_profile_lower_leg": preload("res://actors/ember_guard/art/legs/sets/chainmail/near-lower-leg-profile.png"),
	},
	&"plate": {
		&"pelvis": preload("res://actors/ember_guard/art/legs/sets/plate/pelvis.png"),
		&"profile_pelvis": preload("res://actors/ember_guard/art/legs/sets/plate/pelvis-profile.png"),
		&"near_thigh": preload("res://actors/ember_guard/art/legs/sets/plate/near-thigh.png"),
		&"far_thigh": preload("res://actors/ember_guard/art/legs/sets/plate/far-thigh.png"),
		&"near_lower_leg": preload("res://actors/ember_guard/art/legs/sets/plate/near-lower-leg.png"),
		&"far_lower_leg": preload("res://actors/ember_guard/art/legs/sets/plate/far-lower-leg.png"),
		&"near_profile_lower_leg": preload("res://actors/ember_guard/art/legs/sets/plate/near-lower-leg-profile.png"),
	},
	&"forge": {
		&"pelvis": preload("res://actors/ember_guard/art/legs/sets/forge/pelvis.png"),
		&"profile_pelvis": preload("res://actors/ember_guard/art/legs/sets/forge/pelvis-profile.png"),
		&"near_thigh": preload("res://actors/ember_guard/art/legs/sets/forge/near-thigh.png"),
		&"far_thigh": preload("res://actors/ember_guard/art/legs/sets/forge/far-thigh.png"),
		&"near_lower_leg": preload("res://actors/ember_guard/art/legs/sets/forge/near-lower-leg.png"),
		&"far_lower_leg": preload("res://actors/ember_guard/art/legs/sets/forge/far-lower-leg.png"),
		&"near_profile_lower_leg": preload("res://actors/ember_guard/art/legs/sets/forge/near-lower-leg-profile.png"),
	},
	&"grove": {
		&"pelvis": preload("res://actors/ember_guard/art/legs/sets/grove/pelvis.png"),
		&"profile_pelvis": preload("res://actors/ember_guard/art/legs/sets/grove/pelvis-profile.png"),
		&"near_thigh": preload("res://actors/ember_guard/art/legs/sets/grove/near-thigh.png"),
		&"far_thigh": preload("res://actors/ember_guard/art/legs/sets/grove/far-thigh.png"),
		&"near_lower_leg": preload("res://actors/ember_guard/art/legs/sets/grove/near-lower-leg.png"),
		&"far_lower_leg": preload("res://actors/ember_guard/art/legs/sets/grove/far-lower-leg.png"),
		&"near_profile_lower_leg": preload("res://actors/ember_guard/art/legs/sets/grove/near-lower-leg-profile.png"),
	},
	&"frostfang": {
		&"pelvis": preload("res://actors/ember_guard/art/legs/sets/frostfang/pelvis.png"),
		&"profile_pelvis": preload("res://actors/ember_guard/art/legs/sets/frostfang/pelvis-profile.png"),
		&"near_thigh": preload("res://actors/ember_guard/art/legs/sets/frostfang/near-thigh.png"),
		&"far_thigh": preload("res://actors/ember_guard/art/legs/sets/frostfang/far-thigh.png"),
		&"near_lower_leg": preload("res://actors/ember_guard/art/legs/sets/frostfang/near-lower-leg.png"),
		&"far_lower_leg": preload("res://actors/ember_guard/art/legs/sets/frostfang/far-lower-leg.png"),
		&"near_profile_lower_leg": preload("res://actors/ember_guard/art/legs/sets/frostfang/near-lower-leg-profile.png"),
	},
	&"bone": {
		&"pelvis": preload("res://actors/ember_guard/art/legs/sets/bone/pelvis.png"),
		&"profile_pelvis": preload("res://actors/ember_guard/art/legs/sets/bone/pelvis-profile.png"),
		&"near_thigh": preload("res://actors/ember_guard/art/legs/sets/bone/near-thigh.png"),
		&"far_thigh": preload("res://actors/ember_guard/art/legs/sets/bone/far-thigh.png"),
		&"near_lower_leg": preload("res://actors/ember_guard/art/legs/sets/bone/near-lower-leg.png"),
		&"far_lower_leg": preload("res://actors/ember_guard/art/legs/sets/bone/far-lower-leg.png"),
		&"near_profile_lower_leg": preload("res://actors/ember_guard/art/legs/sets/bone/near-lower-leg-profile.png"),
	},
	&"hauberk": {
		&"pelvis": preload("res://actors/ember_guard/art/legs/sets/hauberk/pelvis.png"),
		&"profile_pelvis": preload("res://actors/ember_guard/art/legs/sets/hauberk/pelvis-profile.png"),
		&"near_thigh": preload("res://actors/ember_guard/art/legs/sets/hauberk/near-thigh.png"),
		&"far_thigh": preload("res://actors/ember_guard/art/legs/sets/hauberk/far-thigh.png"),
		&"near_lower_leg": preload("res://actors/ember_guard/art/legs/sets/hauberk/near-lower-leg.png"),
		&"far_lower_leg": preload("res://actors/ember_guard/art/legs/sets/hauberk/far-lower-leg.png"),
		&"near_profile_lower_leg": preload("res://actors/ember_guard/art/legs/sets/hauberk/near-lower-leg-profile.png"),
	},
	&"scale": {
		&"pelvis": preload("res://actors/ember_guard/art/legs/sets/scale/pelvis.png"),
		&"profile_pelvis": preload("res://actors/ember_guard/art/legs/sets/scale/pelvis-profile.png"),
		&"near_thigh": preload("res://actors/ember_guard/art/legs/sets/scale/near-thigh.png"),
		&"far_thigh": preload("res://actors/ember_guard/art/legs/sets/scale/far-thigh.png"),
		&"near_lower_leg": preload("res://actors/ember_guard/art/legs/sets/scale/near-lower-leg.png"),
		&"far_lower_leg": preload("res://actors/ember_guard/art/legs/sets/scale/far-lower-leg.png"),
		&"near_profile_lower_leg": preload("res://actors/ember_guard/art/legs/sets/scale/near-lower-leg-profile.png"),
	},
	&"blacksteel": {
		&"pelvis": preload("res://actors/ember_guard/art/legs/sets/blacksteel/pelvis.png"),
		&"profile_pelvis": preload("res://actors/ember_guard/art/legs/sets/blacksteel/pelvis-profile.png"),
		&"near_thigh": preload("res://actors/ember_guard/art/legs/sets/blacksteel/near-thigh.png"),
		&"far_thigh": preload("res://actors/ember_guard/art/legs/sets/blacksteel/far-thigh.png"),
		&"near_lower_leg": preload("res://actors/ember_guard/art/legs/sets/blacksteel/near-lower-leg.png"),
		&"far_lower_leg": preload("res://actors/ember_guard/art/legs/sets/blacksteel/far-lower-leg.png"),
		&"near_profile_lower_leg": preload("res://actors/ember_guard/art/legs/sets/blacksteel/near-lower-leg-profile.png"),
	},
}


static func info(id: StringName) -> Dictionary:
	id = DEFAULT_ID if id.is_empty() else id
	if not TEXTURES.has(id):
		return {}
	var textures: Dictionary = TEXTURES[id]
	return {&"label": LABELS[id], &"icon": textures[&"near_lower_leg"]}


static func resolve(id: StringName) -> Dictionary:
	if not TEXTURES.has(id):
		return {}
	var textures: Dictionary = TEXTURES[id]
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

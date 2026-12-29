extends RefCounted
## The complete belt and lower armor for each upper armor kit and view.

const ART := {
	&"ember_guard": [
		preload("res://actors/ember_guard/art/armor/ember_guard/belt-module.png"),
		preload("res://actors/ember_guard/art/armor/ember_guard/belt-module-profile.png"),
	],
	&"leather": [
		preload("res://actors/ember_guard/art/armor/leather/belt-module.png"),
		preload("res://actors/ember_guard/art/armor/leather/belt-module-profile.png"),
	],
	&"chainmail": [
		preload("res://actors/ember_guard/art/armor/chainmail/belt-module.png"),
		preload("res://actors/ember_guard/art/armor/chainmail/belt-module-profile.png"),
	],
	&"plate": [
		preload("res://actors/ember_guard/art/armor/plate/belt-module.png"),
		preload("res://actors/ember_guard/art/armor/plate/belt-module-profile.png"),
	],
	&"forge": [
		preload("res://actors/ember_guard/art/armor/forge/belt-module.png"),
		preload("res://actors/ember_guard/art/armor/forge/belt-module-profile.png"),
	],
	&"grove": [
		preload("res://actors/ember_guard/art/armor/grove/belt-module.png"),
		preload("res://actors/ember_guard/art/armor/grove/belt-module-profile.png"),
	],
	&"frostfang": [
		preload("res://actors/ember_guard/art/armor/frostfang/belt-module.png"),
		preload("res://actors/ember_guard/art/armor/frostfang/belt-module-profile.png"),
	],
	&"bone": [
		preload("res://actors/ember_guard/art/armor/bone/belt-module.png"),
		preload("res://actors/ember_guard/art/armor/bone/belt-module-profile.png"),
	],
}


static func texture_for(kit: StringName, profile: bool) -> Texture2D:
	return ART[kit][int(profile)]

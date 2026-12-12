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
	&"gambeson": [
		preload("res://actors/ember_guard/art/armor/gambeson/belt-module.png"),
		preload("res://actors/ember_guard/art/armor/gambeson/belt-module-profile.png"),
	],
	&"iron_wanderer": [
		preload("res://actors/ember_guard/art/armor/iron_wanderer/belt-module.png"),
		preload("res://actors/ember_guard/art/armor/iron_wanderer/belt-module-profile.png"),
	],
}


static func texture_for(kit: StringName, profile: bool) -> Texture2D:
	return ART[kit][int(profile)]

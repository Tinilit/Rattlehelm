extends RefCounted

const BOOT := [preload("res://actors/ironpass/goblin/boot.png"),
	Rect2i(0, 0, 230, 326), Rect2(-18.24, -9.12, 43.7, 61.94)]
const PARTS: Dictionary[StringName, Array] = {
	&"head": [preload("res://actors/ironpass/goblin/head.png"),
		Rect2i(0, 0, 512, 395), Rect2(-58.0, -77.0, 101.0, 78.0)],
	&"torso": [preload("res://actors/ironpass/goblin/torso.png"),
		Rect2i(0, 0, 364, 385), Rect2(-44.64, -61.2, 87.36, 92.4)],
	&"leg_screen_left": BOOT,
	&"leg_screen_right": BOOT,
}

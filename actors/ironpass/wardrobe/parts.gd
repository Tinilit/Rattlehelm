extends RefCounted

enum Slot { ARMOR, BOOTS, HEAD, HAIR, BEARD, MUSTACHE, HELMET }

const DEFAULT := [0, 0, 0, 0, 0, 0, 0]
const CLOSED_HELMET := 2
const BODY_ATLAS := preload("res://actors/ironpass/ironpass_atlas.png")
const HEAD_ATLAS := preload("res://actors/ironpass/wardrobe/faces.png")
const GROOMING_ATLAS := preload("res://actors/ironpass/wardrobe/grooming.png")
const HEAD_DRAW := Rect2(-51.5625, -84.375, 100.0, 100.0)
const TORSO_REGION := Rect2i(0, 0, 364, 385)
const TORSO_DRAW := Rect2(-44.64, -61.2, 87.36, 92.4)
const LEFT_PAULDRON_DRAW := Rect2(-21.0, -13.0, 39.0, 35.0)
const RIGHT_PAULDRON_DRAW := Rect2(-20.0, -14.0, 41.0, 37.0)
const ALTERNATE_BOOT := [BODY_ATLAS, Rect2i(511, 436, 230, 326), Rect2(-18.24, -9.12, 43.7, 61.94)]

# Each entry supplies a texture, its source region and the draw rectangle relative to the bone.
const ARMOR: Array[Dictionary] = [
	{},
	{&"torso": [preload("res://actors/ironpass/wardrobe/steel_torso.png"), TORSO_REGION, TORSO_DRAW]},
	{&"torso": [preload("res://actors/ironpass/wardrobe/scale_torso.png"), TORSO_REGION, TORSO_DRAW]},
]
const PAULDRONS: Array[Dictionary] = [
	{},
	{
		&"arm_screen_left": [preload("res://actors/ironpass/wardrobe/steel_left_pauldron.png"),
			Rect2i(0, 0, 300, 321), LEFT_PAULDRON_DRAW],
		&"arm_screen_right": [preload("res://actors/ironpass/wardrobe/steel_right_pauldron.png"),
			Rect2i(0, 0, 250, 289), RIGHT_PAULDRON_DRAW],
	},
	{
		&"arm_screen_left": [preload("res://actors/ironpass/wardrobe/scale_left_pauldron.png"),
			Rect2i(0, 0, 316, 333), LEFT_PAULDRON_DRAW],
		&"arm_screen_right": [preload("res://actors/ironpass/wardrobe/scale_right_pauldron.png"),
			Rect2i(0, 0, 262, 309), RIGHT_PAULDRON_DRAW],
	},
]
const BOOTS: Array[Dictionary] = [
	{},
	{
		&"leg_screen_left": [preload("res://actors/ironpass/wardrobe/iron_rear_boot.png"),
			Rect2i(0, 0, 230, 326), Rect2(-18.24, -9.12, 43.7, 61.94)],
		&"leg_screen_right": [preload("res://actors/ironpass/wardrobe/iron_front_boot.png"),
			Rect2i(0, 0, 289, 315), Rect2(-20.71, -6.84, 54.91, 59.85)],
	},
	{&"leg_screen_left": ALTERNATE_BOOT, &"leg_screen_right": ALTERNATE_BOOT},
]
const HEADS: Array[Array] = [
	[HEAD_ATLAS, Rect2i(0, 0, 256, 256), HEAD_DRAW],
	[HEAD_ATLAS, Rect2i(256, 0, 256, 256), HEAD_DRAW],
	[HEAD_ATLAS, Rect2i(512, 0, 256, 256), HEAD_DRAW],
]
const HAIR: Array[Array] = [
	[],
	[GROOMING_ATLAS, Rect2i(0, 0, 256, 256), HEAD_DRAW],
	[GROOMING_ATLAS, Rect2i(256, 0, 256, 256), HEAD_DRAW],
	[GROOMING_ATLAS, Rect2i(512, 0, 256, 256), HEAD_DRAW],
]
const BEARDS: Array[Array] = [
	[],
	[GROOMING_ATLAS, Rect2i(0, 256, 256, 256), HEAD_DRAW],
	[GROOMING_ATLAS, Rect2i(256, 256, 256, 256), HEAD_DRAW],
	[GROOMING_ATLAS, Rect2i(512, 256, 256, 256), HEAD_DRAW],
]
const MUSTACHES: Array[Array] = [
	[],
	[GROOMING_ATLAS, Rect2i(0, 512, 256, 256), HEAD_DRAW],
	[GROOMING_ATLAS, Rect2i(256, 512, 256, 256), HEAD_DRAW],
	[GROOMING_ATLAS, Rect2i(512, 512, 256, 256), HEAD_DRAW],
]
const HELMETS: Array[Array] = [
	[],
	[preload("res://actors/ironpass/wardrobe/open_helmet.png"), Rect2i(0, 0, 448, 373), Rect2(-35.5, -77.5, 69, 57.5)],
	[preload("res://actors/ironpass/wardrobe/closed_helmet.png"), Rect2i(0, 0, 394, 448), Rect2(-34, -76, 68, 77)],
]
const CHOICES := [ARMOR, BOOTS, HEADS, HAIR, BEARDS, MUSTACHES, HELMETS]


static func normalize(selection: PackedInt32Array) -> PackedInt32Array:
	var result := PackedInt32Array(DEFAULT)
	for slot in mini(selection.size(), CHOICES.size()):
		result[slot] = clampi(selection[slot], 0, CHOICES[slot].size() - 1)
	return result

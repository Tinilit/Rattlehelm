extends RefCounted
## One skull socket and one paint scale for every face, expression, and hairstyle.

const ART := preload("res://actors/ember_guard/guard_art.gd")
const TEXTURES := preload("res://actors/ember_guard/guard_head_textures.gd")
const HAIR_SHADER := preload("res://actors/ember_guard/art/center/hair_palette.gdshader")
const DEFAULT_HEAD := &"adventurer"
const DEFAULT_HAIR := &"ember_guard"
const DEFAULT_COLOR := &"original"
const HEAD_PIVOT := Vector2(215.115, 384.643)
const HAIR_CANVAS_OFFSET := Vector2(64.0, 48.0)
const HAIR_PIVOT := HEAD_PIVOT + HAIR_CANVAS_OFFSET
const SCALP_SCALE := 0.96
const SCALP_ANCHOR := Vector2(200.0, 145.0)
const SCALP_PIVOT := HAIR_CANVAS_OFFSET + SCALP_ANCHOR + (HEAD_PIVOT - SCALP_ANCHOR) / SCALP_SCALE
const EXPRESSIONS: Array[StringName] = [&"neutral", &"effort", &"pain", &"closed"]
const HEAD_IDS: Array[StringName] = [&"adventurer", &"veteran", &"rogue"]
const HAIR_IDS: Array[StringName] = [
	&"ember_guard", &"short_crop", &"swept_back", &"messy_adventurer", &"mohawk", &"long_hair", &"bald",
]
const COLOR_IDS: Array[StringName] = [
	&"original", &"black", &"dark_brown", &"light_brown", &"auburn", &"blond", &"silver",
]
const HEAD_NAMES := {&"adventurer": "Adventurer", &"veteran": "Veteran", &"rogue": "Rogue"}
const HAIR_NAMES := {
	&"ember_guard": "Original Ember Guard", &"short_crop": "Short Crop", &"swept_back": "Swept Back",
	&"messy_adventurer": "Messy Adventurer", &"mohawk": "Mohawk", &"long_hair": "Long Hair", &"bald": "Bald",
}
# Each ramp keeps a dark line and contact shadow, a midtone, and a distinct highlight.
const COLORS := {
	&"original": ["Original", Color("#4e392f")],
	&"black": ["Black", Color("#30313a"), Color("#101016"), Color("#84878d")],
	&"dark_brown": ["Dark Brown", Color("#4c2d21"), Color("#171016"), Color("#aa8061")],
	&"light_brown": ["Light Brown", Color("#8c5736"), Color("#342029"), Color("#dbb17d")],
	&"auburn": ["Auburn", Color("#86412b"), Color("#321821"), Color("#dc8c5c")],
	&"blond": ["Blond", Color("#b68a49"), Color("#4d3025"), Color("#f9ddb1")],
	&"silver": ["Silver", Color("#828693"), Color("#2d2936"), Color("#e7e1d9")],
}


static func head_info(id: StringName) -> Dictionary:
	if not HEAD_NAMES.has(id):
		return {}
	return {&"label": HEAD_NAMES[id], &"icon": face(id, &"neutral")}


static func hairstyle_info(id: StringName) -> Dictionary:
	if not HAIR_NAMES.has(id):
		return {}
	var hair := hair_layers(id)
	return {&"label": HAIR_NAMES[id], &"icon": hair.get(&"front", hair.get(&"rear"))}


static func hair_color_info(id: StringName) -> Dictionary:
	if not COLORS.has(id):
		return {}
	return {&"label": COLORS[id][0], &"swatch": COLORS[id][1]}


static func registration(id: StringName) -> Dictionary:
	var eyes := {
		&"adventurer": [Vector2(274, 214), Vector2(375, 217), Vector2(89, 272)],
		&"veteran": [Vector2(268, 206), Vector2(373, 205), Vector2(78, 265)],
		&"rogue": [Vector2(270, 216), Vector2(384, 211), Vector2(82, 268)],
	}
	var landmarks: Array = eyes[id]
	return {
		&"pivot_px": HEAD_PIVOT,
		&"neck_px": HEAD_PIVOT,
		&"reference_scale": ART.PARTS[&"head"].units_per_px,
		&"near_eye_px": landmarks[0],
		&"far_eye_px": landmarks[1],
		&"near_ear_px": landmarks[2],
		&"hair_attachment_px": Rect2(32.0, 42.0, 357.0, 129.0),
	}


static func face(id: StringName, expression: StringName) -> Texture2D:
	return TEXTURES.FACES[id][expression]


static func face_outline(id: StringName) -> Array:
	return TEXTURES.FACE_OUTLINES[id]


static func hair_layers(id: StringName) -> Dictionary:
	return TEXTURES.HAIR.get(id, {})


static func hair_outline(id: StringName, layer: String) -> Array:
	return TEXTURES.HAIR_OUTLINES.get(StringName(str(id) + "-" + layer), [])


static func assembly_outline(head: StringName, hairstyle: StringName) -> Array:
	# Use the same crown-centered fit as the two layered hairstyle paints.
	var outline := face_outline(head).duplicate()
	for layer: String in ["front", "rear"]:
		for pixel: Vector2 in hair_outline(hairstyle, layer):
			outline.append(SCALP_ANCHOR.lerp(pixel - HAIR_CANVAS_OFFSET, SCALP_SCALE))
	return outline


static func hair_material(id: StringName) -> ShaderMaterial:
	if id == DEFAULT_COLOR:
		return null
	var colors: Array = COLORS[id]
	var material := ShaderMaterial.new()
	material.shader = HAIR_SHADER
	material.set_shader_parameter(&"middle", colors[1])
	material.set_shader_parameter(&"shade", colors[2])
	material.set_shader_parameter(&"light", colors[3])
	return material

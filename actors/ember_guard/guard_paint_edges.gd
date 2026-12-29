extends RefCounted
## Edges where the stock head and waist paintings overlap the jacket.
## Cache the guides once per canvas, independent of animation and facing.

const SHADER := preload("res://actors/ember_guard/art/fitted-edge.gdshader")
# Row, left edge below the ear. Leave the face, hair and jaw untouched.
const SMITH_NAPE := [308, 0, 315, 56, 322, 70, 332, 86, 342, 99, 355, 106, 369, 108, 390, 104]
const GUARD_NAPE := [308, 0, 315, 56, 322, 74, 337, 88, 355, 93, 385, 92]
# Column, top edge of the front strap, following the keepers and fasteners.
# The back of each belt belongs behind the cuirass. The front and tassets
# remain one rigid piece attached to the pelvis.
const FRONT := {
	&"grove": [78,31, 100,35, 140,41, 208,42, 218,29, 226,26, 262,26, 272,38,
		354,35, 360,17, 376,9, 466,8, 477,17, 484,33, 506,30, 528,26],
	&"frostfang": [88,27, 116,32, 142,38, 180,41, 190,29, 198,25, 239,27, 246,38,
		329,45, 336,36, 353,25, 368,24, 382,16, 404,17, 410,22, 419,15, 432,17,
		446,24, 456,41, 477,37, 518,23],
	&"bone": [84,21, 108,21, 141,32, 171,38, 182,31, 225,34, 238,46, 287,48,
		301,30, 316,23, 331,25, 348,34, 366,48, 378,28, 393,20, 415,19, 437,32,
		446,43, 485,35, 530,18],
}
const PROFILE := {
	&"grove": [125,36, 156,40, 205,43, 321,42, 330,32, 340,29, 383,29, 396,39,
		455,37, 463,18, 475,11, 529,7, 543,12, 549,27],
	&"frostfang": [130,26, 166,32, 228,36, 303,37, 310,25, 319,21, 371,22,
		380,34, 433,36, 449,23, 474,9, 500,7, 526,17, 542,34],
	&"bone": [134,27, 160,33, 206,39, 279,43, 288,34, 344,34, 359,44,
		421,46, 434,26, 451,20, 467,21, 485,34, 495,18, 513,12, 534,19, 548,35],
}
# Each guide stores one byte of inset per row or column. Both canvases
# fit in 640 samples. This avoids per-pixel curve evaluation in the Web build.
const SAMPLES := 640
static var _materials := {}


static func head(smith: bool) -> ShaderMaterial:
	return _material([&"head", smith], SMITH_NAPE if smith else GUARD_NAPE, true, smith)


static func belt(kit: StringName, smith: bool, profile: bool) -> ShaderMaterial:
	var edges := PROFILE if profile else FRONT
	if not edges.has(kit):
		return null
	return _material([kit, smith, profile], edges[kit], false, smith)


static func _material(key: Array, guide: Array, nape: bool, smith: bool) -> ShaderMaterial:
	if _materials.has(key):
		return _materials[key]
	var positions := PackedFloat32Array()
	var colors := PackedColorArray()
	for i in range(0, guide.size(), 2):
		positions.append(guide[i] / float(SAMPLES - 1))
		colors.append(Color(guide[i + 1] / 255.0, 0, 0))
	var ramp := Gradient.new()
	ramp.offsets = positions
	ramp.colors = colors
	var edge := GradientTexture1D.new()
	edge.width = SAMPLES
	edge.gradient = ramp
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter(&"edge", edge)
	material.set_shader_parameter(&"nape", nape)
	material.set_shader_parameter(&"ink", not smith)
	material.set_shader_parameter(&"fit_waist", smith and not nape)
	_materials[key] = material
	return material

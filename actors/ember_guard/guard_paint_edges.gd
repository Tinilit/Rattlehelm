extends RefCounted
## Fit the stock head to the collar of each body.
## Cache the guides once per canvas, independent of animation and facing.

const SHADER := preload("res://actors/ember_guard/art/fitted-edge.gdshader")
# Row, left edge below the ear. Leave the face, hair and jaw untouched.
const SMITH_NAPE := [308, 0, 315, 56, 322, 70, 332, 86, 342, 99, 355, 106, 369, 108, 390, 104]
const GUARD_NAPE := [308, 0, 315, 56, 322, 74, 337, 88, 355, 93, 385, 92]
# Round off the high back corner of the mail collar under Smith's ear.
const MAIL_COLLAR := [0, 119, 14, 106, 26, 93, 38, 76, 50, 54, 64, 23, 73, 0]
# Tuck the wide back corner of the helmet's mail into Smith's shoulder.
const MAIL_COIF := [380, 0, 400, 84, 428, 93, 458, 96, 478, 102, 495, 118, 520, 158]
# One byte of inset per row for the nape.
const SAMPLES := 640
static var _materials := {}


static func head(smith: bool) -> ShaderMaterial:
	return _edge(&"smith" if smith else &"guard", SMITH_NAPE if smith else GUARD_NAPE, not smith)


static func mail_collar() -> ShaderMaterial:
	return _edge(&"mail", MAIL_COLLAR, false)


static func mail_coif() -> ShaderMaterial:
	return _edge(&"coif", MAIL_COIF, false)


static func _edge(id: StringName, guide: Array, ink: bool) -> ShaderMaterial:
	if _materials.has(id):
		return _materials[id]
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
	material.set_shader_parameter(&"ink", ink)
	_materials[id] = material
	return material

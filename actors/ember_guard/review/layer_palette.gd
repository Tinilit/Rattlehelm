extends RefCounted

const COLORS := {
	&"head": Color("ab81bd"), &"body": Color("dbab54"),
	&"near_arm": Color("dd724f"), &"far_arm": Color("6a93c5"),
	&"near_leg": Color("77a868"), &"far_leg": Color("60ad9e"),
	&"weapon": Color("8796aa"),
}
const LABELS := {
	&"head": "Head and scarf", &"body": "Torso and belt",
	&"near_arm": "Near arm and grip", &"far_arm": "Far arm",
	&"near_leg": "Near leg", &"far_leg": "Far leg", &"weapon": "Weapon",
}
const GRIP_COLORS := {
	&"back_layer": Color("e49352"), &"thumb_layer": Color("c876a3"),
	&"item_layer": Color("739ad0"), &"front_layer": Color("72b799"),
	&"surroundings": Color("898079"),
}
const GRIP_LABELS := {
	&"back_layer": "Back palm", &"thumb_layer": "Thumb",
	&"item_layer": "Held item", &"front_layer": "Front fingers",
}
const SHADER_SOURCE := """
shader_type canvas_item;

uniform vec4 group_color : source_color;
varying vec4 vertex_tint;

void vertex() {
	vertex_tint = COLOR;
}

void fragment() {
	vec4 source = texture(TEXTURE, UV);
	float value = dot(source.rgb, vec3(0.2126, 0.7152, 0.0722));
	COLOR = vec4(group_color.rgb * mix(0.48, 1.18, value), source.a * vertex_tint.a);
}
"""

var _materials: Dictionary[StringName, ShaderMaterial] = {}


func _init() -> void:
	var shader := Shader.new()
	shader.code = SHADER_SOURCE
	var colors := COLORS.merged(GRIP_COLORS)
	for group: StringName in colors:
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter(&"group_color", colors[group])
		_materials[group] = material


func material_for(id: StringName) -> ShaderMaterial:
	return _materials[_group(id)]


func grip_material_for(id: StringName, hands: Dictionary) -> ShaderMaterial:
	for hand: Dictionary in hands.values():
		for role: StringName in GRIP_LABELS:
			if hand.get(role, &"") == id:
				return _materials[role]
	return _materials[&"surroundings"]


func _group(id: StringName) -> StringName:
	var key := String(id)
	if id in [&"weapon", &"blade"] or key.ends_with("_item") or key.ends_with("_weapon"):
		return &"weapon"
	if key.contains("scarf") or id in [&"head", &"neck", &"hair", &"helmet"]:
		return &"head"
	if key.begins_with("near_") or key.begins_with("far_"):
		var leg := key.contains("lower_leg") or key.ends_with("thigh") or key.ends_with("shin") or key.ends_with("foot") or key.ends_with("boot")
		var side := "near" if key.begins_with("near_") else "far"
		return StringName(side + ("_leg" if leg else "_arm"))
	return &"body"

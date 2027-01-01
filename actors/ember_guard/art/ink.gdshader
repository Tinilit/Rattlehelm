shader_type canvas_item;

uniform bool weapon = false;
uniform float paint_mip_bias = -0.28;
varying vec4 actor_color;

void vertex() {
	actor_color = COLOR;
}

void fragment() {
	vec4 paint = texture(TEXTURE, UV, weapon ? -0.35 : paint_mip_bias);
#include "res://actors/ember_guard/art/ink.gdshaderinc"
}

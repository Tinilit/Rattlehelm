shader_type canvas_item;

uniform bool weapon = false;
varying vec4 actor_color;

void vertex() {
	actor_color = COLOR;
}

void fragment() {
	vec4 paint = texture(TEXTURE, UV, weapon ? -0.35 : -0.28);
#include "res://actors/ember_guard/art/ink.gdshaderinc"
}

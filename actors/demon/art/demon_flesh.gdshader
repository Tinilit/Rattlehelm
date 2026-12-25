shader_type canvas_item;

// Recolour warm, illuminated skin while preserving the equipment and per-rig hit flash.
uniform vec4 tone : source_color;
varying vec4 actor_color;

void vertex() {
	actor_color = COLOR;
}

void fragment() {
	vec4 paint = texture(TEXTURE, UV);
	float skin = smoothstep(0.09, 0.28, paint.r - paint.b) * smoothstep(0.29, 0.64, paint.r);
	float light = dot(paint.rgb, vec3(0.32, 0.56, 0.12));
	vec3 flesh = tone.rgb * light * 1.4 + smoothstep(0.68, 1.0, light) * 0.2;
	paint = vec4(mix(paint.rgb, flesh, skin), paint.a);
	bool weapon = false;
#include "res://actors/ember_guard/art/ink.gdshaderinc"
}

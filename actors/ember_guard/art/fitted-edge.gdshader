shader_type canvas_item;

// The edge follows the sprite in its own pixel space through every pose.
uniform sampler2D edge : filter_linear, repeat_disable;
uniform bool nape;
uniform bool fit_waist;
uniform bool ink;
varying vec4 actor_color;

void vertex() {
	actor_color = COLOR;
}

void fragment() {
	vec2 point = UV / TEXTURE_PIXEL_SIZE;
	if (fit_waist) {
		// Take in the sides of Smith's strap at the waist. Level the curved
		// ends with its front and leave the skirt below the strap at full width.
		float strap = 1.0 - smoothstep(86.0, 170.0, point.y);
		float side = clamp((point.x - 310.0) / 220.0, -1.0, 1.0);
		point += vec2(16.0 * side - 6.0, -19.0 * side * side) * strap;
	}
	vec2 along = nape ? point.yx : point;
	float u = (along.x + 0.5) / float(textureSize(edge, 0).x);
	float limit = texture(edge, vec2(u, 0.5)).r * 255.0;
	float dist = along.y - limit;
	float aa = max(0.7, 0.5 * fwidth(dist));
	vec4 paint = texture(TEXTURE, point * TEXTURE_PIXEL_SIZE, ink ? -0.28 : 0.0);
	if (ink) {
		bool weapon = false;
#include "res://actors/ember_guard/art/ink.gdshaderinc"
	} else {
		COLOR = paint * actor_color;
	}
	if (limit > 0.0) {
		float line = nape ? 2.8 : 4.5;
		COLOR.rgb *= mix(0.32, 1.0, smoothstep(line - aa, line + aa, dist));
		COLOR.a *= smoothstep(-aa, aa, dist);
	}
}

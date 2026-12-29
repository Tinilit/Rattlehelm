shader_type canvas_item;

// The edge follows the sprite in its own pixel space through every pose.
uniform sampler2D edge : filter_linear, repeat_disable;
uniform bool ink;
varying vec4 actor_color;

void vertex() {
	actor_color = COLOR;
}

void fragment() {
	vec2 point = UV / TEXTURE_PIXEL_SIZE;
	float u = (point.y + 0.5) / float(textureSize(edge, 0).x);
	float limit = texture(edge, vec2(u, 0.5)).r * 255.0;
	float dist = point.x - limit;
	float aa = max(0.7, 0.5 * fwidth(dist));
	vec4 paint = texture(TEXTURE, UV, ink ? -0.28 : 0.0);
	if (ink) {
		bool weapon = false;
#include "res://actors/ember_guard/art/ink.gdshaderinc"
	} else {
		COLOR = paint * actor_color;
	}
	if (limit > 0.0) {
		COLOR.rgb *= mix(0.32, 1.0, smoothstep(2.8 - aa, 2.8 + aa, dist));
		COLOR.a *= smoothstep(-aa, aa, dist);
	}
}

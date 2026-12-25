shader_type canvas_item;

uniform vec4 shade : source_color;
uniform vec4 middle : source_color;
uniform vec4 light : source_color;
varying vec4 actor_color;

void vertex() {
	actor_color = COLOR;
}

void fragment() {
	vec4 paint = texture(TEXTURE, UV);
	float value = dot(paint.rgb, vec3(0.2126, 0.7152, 0.0722));
	vec3 dyed = mix(shade.rgb, middle.rgb, smoothstep(0.08, 0.35, value));
	dyed = mix(dyed, light.rgb, smoothstep(0.33, 0.75, value));
	// Preserve the original silver forelock separately from darker hair fibers.
	dyed = mix(dyed, paint.rgb, smoothstep(0.67, 0.82, value));
	paint = vec4(dyed, paint.a);
	bool weapon = false;
#include "res://actors/ember_guard/art/ink.gdshaderinc"
}

shader_type canvas_item;

// Keep Smith's fingers wrapped around the hilt through every grip pose.
varying vec4 tint;
void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 hand = texture(TEXTURE, UV);
	float light = dot(hand.rgb, vec3(0.42, 0.48, 0.10));
	vec3 steel = vec3(0.36, 0.34, 0.38) * light + vec3(0.37, 0.33, 0.29) * smoothstep(0.68, 0.94, light);
	COLOR = vec4(steel, hand.a) * tint;
}

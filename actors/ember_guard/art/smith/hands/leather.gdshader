shader_type canvas_item;

// The cut edge runs across the knuckles in the local hand painting.
uniform vec3 seam;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 palm = texture(TEXTURE, UV);
	float d = dot(UV / TEXTURE_PIXEL_SIZE, seam.xy) - seam.z;
	float aa = max(1.0, fwidth(d) * 0.5);
	float light = dot(palm.rgb, vec3(0.45, 0.4, 0.15));
	vec3 hide = mix(vec3(0.07, 0.039, 0.034), vec3(0.65, 0.46, 0.30), light * light);
	hide *= mix(0.32, 1.0, smoothstep(0.0, 5.0 + aa, abs(d)));
	COLOR = vec4(mix(hide, palm.rgb, smoothstep(-aa, aa, d)), palm.a) * tint;
}

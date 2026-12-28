shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform vec2 smear;
varying float fade;

void vertex() {
	fade = COLOR.a;
}

void fragment() {
	// Each exposure extends backward along the velocity it was taken at.
	vec4 ink = vec4(0.0);
	for (int i = 0; i < 5; i++) {
		ink += texture(TEXTURE, UV + smear * (float(i) / 4.0));
	}
	ink *= 0.2;
	ink.rgb = ink.rgb * vec3(0.69, 1.0, 1.15) + vec3(0.12, 0.37, 0.52) * ink.a;
	COLOR = ink * fade;
}

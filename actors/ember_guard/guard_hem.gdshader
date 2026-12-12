shader_type canvas_item;

uniform vec2 pivot_px;
uniform float units_per_pixel;
uniform vec2 near_bend;
uniform vec2 far_bend;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 local = (UV / TEXTURE_PIXEL_SIZE - pivot_px) * units_per_pixel;
	// The waist and hip cover are pinned. Only the hanging fabric bends.
	float hang = smoothstep(4.6, 12.7, local.y);
	vec2 bend = mix(near_bend, far_bend, smoothstep(-6.0, 8.0, local.x)) * hang;
	vec2 sample_uv = UV - bend * TEXTURE_PIXEL_SIZE / units_per_pixel;
	COLOR = texture(TEXTURE, sample_uv) * tint;
}

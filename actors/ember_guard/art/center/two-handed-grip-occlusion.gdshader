shader_type canvas_item;

uniform sampler2D torso_texture : filter_linear, repeat_disable;
uniform vec4 torso_uv_basis;
uniform vec2 torso_uv_origin;

varying vec2 torso_uv;

void vertex() {
	torso_uv = torso_uv_origin + torso_uv_basis.xy * VERTEX.x + torso_uv_basis.zw * VERTEX.y;
}

void fragment() {
	vec2 inside = step(vec2(0.0), torso_uv) * step(torso_uv, vec2(1.0));
	float torso_alpha = texture(torso_texture, clamp(torso_uv, vec2(0.0), vec2(1.0))).a;
	COLOR.a *= 1.0 - torso_alpha * inside.x * inside.y;
}

// Smooth downsampled paint first. All modules share the same ink profile,
// including the torso mask, recoloured hair and the skinned boots.
{
	vec3 key = vec3(0.30, 0.56, 0.14);
	float luminance = dot(key, paint.rgb);
	vec3 black = vec3(0.045, 0.029, 0.037);
	vec3 color = paint.rgb;
	if (!weapon) {
		// A continuous curve keeps midtone transitions smooth. The ink line
		// follows the silhouette, leaving small facial details in the paint.
		vec2 delta = max(0.73 * max(abs(dFdx(UV)), abs(dFdy(UV))), 1.75 * TEXTURE_PIXEL_SIZE);
		float rim = min(min(texture(TEXTURE, UV - vec2(delta.x, 0.0)).a,
							texture(TEXTURE, UV + vec2(delta.x, 0.0)).a),
						min(texture(TEXTURE, UV - vec2(0.0, delta.y)).a,
							texture(TEXTURE, UV + vec2(0.0, delta.y)).a));
		color = color * 1.12 - 0.032;
		color += vec3(0.039, 0.010, -0.028) * smoothstep(0.18, 0.63, luminance);
		color *= mix(vec3(0.60, 0.55, 0.67), vec3(1.0), smoothstep(0.045, 0.25, luminance));
		color = mix(black, color, smoothstep(0.0, 0.93, rim));
	}
	COLOR = vec4(max(black, color), paint.a) * actor_color;
}

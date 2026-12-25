// Grimy Comic. Work in the painted part's own coordinates so the marks
// rotate with the leather, cloth and steel, even on the skinned boots.
{
	vec2 uv = UV;
	vec2 texel = TEXTURE_PIXEL_SIZE;
	vec2 footprint = max(abs(dFdx(uv)), abs(dFdy(uv)));
	vec2 delta = min(max(0.94 * footprint, 2.7 * texel), 8.5 * texel);
	vec4 l = texture(TEXTURE, uv - vec2(delta.x, 0.0));
	vec4 r = texture(TEXTURE, uv + vec2(delta.x, 0.0));
	vec4 t = texture(TEXTURE, uv - vec2(0.0, delta.y));
	vec4 b = texture(TEXTURE, uv + vec2(0.0, delta.y));
	float rim = min(min(l.a,r.a),min(t.a,b.a));
	vec3 key = vec3(0.30, 0.56, 0.14);
	float ink_value = dot(key,paint.rgb);
	float neighbour_luma = dot(key,(l.rgb + r.rgb + t.rgb + b.rgb)*0.25);
	// Smooth the paper grain at play scale. Sample only the undyed
	// luminance here, so dyed hair and demon skin retain their hue.
	float local_contrast = neighbour_luma - dot(key, texture(TEXTURE, uv).rgb);
	float crease = smoothstep(0.095,0.245,local_contrast);
	vec3 black = vec3(0.039,0.026,0.033);
	vec3 color = paint.rgb;
	float soften = smoothstep(2.5,6.0,max(footprint.x/texel.x,footprint.y/texel.y));
	if (!weapon) {
		ink_value += clamp(local_contrast, -0.12, 0.12) * 0.52 * soften * rim;
	}
	// Break broad gradients into printed shadow, local colour and warm light.
	float steps = floor(ink_value * 6.0 + 0.5) / 6.0;
	float ink_tone = mix(ink_value,steps,0.28);
	if (!weapon) {
		color = (color - dot(key,paint.rgb)) * 1.12 + ink_tone * 1.12 - 0.032;
		color += vec3(0.039,0.010,-0.028)*smoothstep(0.18,0.63,ink_value);
		color *= mix(vec3(0.60,0.55,0.67),vec3(1.0),smoothstep(0.045,0.25,ink_value));
	} else {
		color = color + (ink_tone-ink_value) + 0.042 * (ink_value-0.3);
	}
	vec2 p = uv / texel;
	float group = dot(floor(p / 35.0),vec2(0.067,0.347));
	float slash = p.x + 0.69*p.y + 9.0*fract(group);
	float stroke = 1.0-smoothstep(0.04,0.15,abs(fract(slash/21.0)-0.5));
	float visible = 1.0 - smoothstep(9.0,17.0,max(footprint.x/texel.x,footprint.y/texel.y));
	float shadow = smoothstep(0.075,0.19,ink_value)*(1.0-smoothstep(0.30,0.49,ink_value));
	float marks = visible * stroke * shadow * (0.15 + 0.45*fract(7.0*group));
	float line = max(1.0-smoothstep(0.08,0.96,rim),crease);
	vec3 print_color = mix(max(black, color), black, max(line,marks));
	COLOR = vec4(print_color,paint.a) * actor_color;
}

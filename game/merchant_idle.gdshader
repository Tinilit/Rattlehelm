shader_type canvas_item;

// Joint pivots and painted features in the source artwork's pixel coordinates.
uniform vec4 stance; // breath, weight shift, elbow lift, balance angle
uniform vec4 expression; // looking down, nod, smile, eyelid closure
const vec2 CANVAS = vec2(1086.0, 1448.0);

vec2 pivot(vec2 p, vec2 origin, float angle) {
	float c = cos(angle), s = sin(angle);
	return origin + mat2(vec2(c, s), vec2(-s, c)) * (p - origin);
}

void vertex() {
	vec2 src = UV * CANVAS;
	vec2 p = src;
	float breath = stance.x;
	float lift = stance.z;
	float look = expression.x;
	float nod = expression.y;
	float smile = expression.z;

	// Root at the belt. The knees take the weight shift, both boots stay planted.
	float chest = 1.0 - smoothstep(450.0, 860.0, src.y);
	vec2 body = vec2(9.0 * stance.y - 6.0 * lift, -4.0 * breath);
	body *= 1.0 - smoothstep(730.0, 1160.0, src.y);
	body.y -= 8.0 * breath * chest;

	// Shoulder to elbow to fist. The beam hangs from the ring in the fingers.
	float arm = (1.0 - smoothstep(305.0, 441.0, src.x)) * smoothstep(337.0, 400.0, src.y);
	float forearm = 1.0 - smoothstep(238.0, 343.0, src.x);
	float angle = 0.225 * lift + 0.021 * breath;
	vec2 elbow = vec2(309.0, 560.0);
	vec2 ring = vec2(164.0, 524.0);
	vec2 hand = pivot(src, elbow, angle * forearm);
	vec2 beam = src;
	// Keep each pan upright while the two ends of the beam rise and fall.
	float chains = smoothstep(642.0, 682.0, src.y);
	beam = pivot(beam, vec2(src.x < 165.0 ? 89.0 : 242.0, 657.0), -stance.w * chains);
	beam = pivot(beam, ring, stance.w) + pivot(ring, elbow, angle) - ring;
	float scales = smoothstep(514.0, 583.0, src.y) * (1.0 - smoothstep(185.0, 233.0, src.x));
	scales = max(scales, smoothstep(595.0, 674.0, src.y));
	arm *= 1.0 - smoothstep(307.0, 340.0, src.x) * smoothstep(652.0, 720.0, src.y);
	arm *= 1.0 - smoothstep(823.0, 867.0, src.y);
	p = mix(src, mix(hand, beam, scales), arm);
	body.y -= arm * (11.0 * lift + 8.0 * breath * (1.0 - chest));

	// Eyebrows lift on greeting. The cheek draws the moustache and mouth upward.
	float brow = 1.0 - smoothstep(10.0, 33.0, abs(src.y - 200.0));
	brow *= smoothstep(432.0, 476.0, src.x) * (1.0 - smoothstep(595.0, 640.0, src.x));
	p.y += brow * (5.0 * look - 10.0 * smile + 4.0 * nod);
	float cheek = 1.0 - smoothstep(0.12, 1.0, length((src - vec2(574.0, 317.0)) / vec2(95.0, 62.0)));
	p += vec2(5.0, -12.0) * smile * cheek;
	float head = (1.0 - smoothstep(384.0, 462.0, src.y)) * smoothstep(312.0, 383.0, src.x);
	p = mix(p, pivot(p, vec2(606.0, 425.0), -0.14 * look - 0.097 * nod + 0.034 * smile + 0.018 * breath), head);
	VERTEX = p + body - CANVAS * 0.5;
}

void fragment() {
	// Paint the eyelids in head space, so the dark lash follows the nod.
	vec2 p = UV * CANVAS;
	if (expression.w > 0.0 && p.x > 474.0 && p.x < 600.0 && p.y > 220.0 && p.y < 271.0) {
		bool near_eye = p.x > 520.0;
		vec2 eye = near_eye ? vec2(563.0, 247.0) : vec2(495.0, 241.0);
		vec2 radius = near_eye ? vec2(31.0, 18.0) : vec2(15.0, 12.0);
		vec2 q = (p - eye) / radius;
		float mask = 1.0 - smoothstep(0.86, 1.12, length(q));
		float edge = mix(-1.2, 0.36, expression.w) - 0.26 * q.x * q.x;
		vec3 lid = mix(vec3(0.95, 0.52, 0.28), vec3(0.61, 0.22, 0.11), smoothstep(-0.65, 0.55, q.y));
		float lash = 1.0 - smoothstep(0.09, 0.33, abs(q.y - edge));
		float cover = 1.0 - smoothstep(edge, edge + 0.22, q.y);
		COLOR.rgb = mix(COLOR.rgb, mix(lid, vec3(0.19, 0.07, 0.05), lash), mask * max(cover, expression.w));
	}
}

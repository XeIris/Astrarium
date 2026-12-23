shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_front, depth_draw_never, depth_test_disabled;

// The thrown-off star once it is thin enough to see into: a ball of clumped gas expanding at
// constant speeds, marched through and added up. The clumps are illustrative. Linear HDR.

#include "res://shaders/common/temp_pass.gdshaderinc"

uniform vec3 colour = vec3(1.0, 0.5, 0.3);
uniform vec3 inner = vec3(1.0, 0.8, 0.5);
uniform float level = 1.0;
uniform vec3 eye;                   // the camera in units of the ball's radius
uniform float hollow = 0.0;         // the photosphere's radius: nothing is seen behind it

varying vec3 at;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	at = VERTEX;
}

void fragment() {
	if (is_temp_pass(CAMERA_VISIBLE_LAYERS)) discard;
	vec3 d = normalize(at - eye);
	float b = dot(eye, d);
	float disc = b * b - dot(eye, eye) + 1.0;
	if (disc <= 0.0) discard;
	float s0 = max(-b - sqrt(disc), 0.0);
	float s1 = -b + sqrt(disc);
	if (hollow > 0.0) {
		float h = b * b - dot(eye, eye) + hollow * hollow;
		if (h > 0.0 && -b - sqrt(h) > 0.0) s1 = min(s1, -b - sqrt(h));
	}
	const int N = 26;
	float ds = (s1 - s0) / float(N);
	float jitter = hash(vec3(FRAGCOORD.xy, fract(TIME) * 61.0));
	vec3 sum = vec3(0.0);
	for (int i = 0; i < N; i++) {
		vec3 p = eye + d * (s0 + (float(i) + jitter) * ds);
		float r = length(p);
		float n = noise(p * 5.0) * 0.55 + noise(p * 11.0 + 3.1) * 0.3 + noise(p * 24.0) * 0.15;
		float clump = smoothstep(0.42, 0.72, n);
		float rho = exp(-r * r * 5.5) * (0.25 + 1.9 * clump) + 0.05 * smoothstep(1.0, 0.7, r) * n;
		sum += mix(colour, inner, exp(-r * 4.0)) * rho * ds;
	}
	ALBEDO = sum * level;
	ALPHA = 0.0;
}

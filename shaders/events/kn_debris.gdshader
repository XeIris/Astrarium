shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

// The merger's debris, marched in velocity: every grain keeps its speed, so the cloud at time t
// is the speeds times t, and only its colours and its opacity change. Speeds in units of c; the
// orbit's axis is y. Three parts after Villar et al. (2017): fast blue lobes over the poles, a slower belt of
// two redder kinds round the middle. Which way each went and the knots are illustrative. docs/physics/kilonova.md#the-source.

#include "res://shaders/common/temp_pass.gdshaderinc"

uniform sampler2D gas : filter_linear, repeat_disable;
uniform float side = 128.0;
uniform vec2 tiles = vec2(16.0, 8.0);
uniform vec3 eye;             // the camera, in speeds
uniform vec3 hot[3];          // light of each part inside its glowing surface and outside
uniform vec3 cool[3];
uniform vec3 tau = vec3(50.0);  // optical depth out from the middle
uniform float bound = 0.55;   // the mesh's radius in speeds
uniform float cocoon = 0.0;   // gas the jet pushed aside (illustrative)
uniform vec3 cocoon_col = vec3(0.6, 0.75, 1.0);
uniform float level = 1.0;
uniform float thick = 1.0;    // 1 while only its surface shows

varying vec3 at;

void vertex() { at = VERTEX; }

float white(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

// kn_bake.gdshader's slices, blended between the two next to `p`.
vec4 parts(vec3 p) {
	vec3 q = clamp(p / bound * 0.5 + 0.5, 0.0, 1.0);
	float z = clamp(q.y * side - 0.5, 0.0, side - 1.001);
	float k = floor(z);
	vec2 in_ = clamp(q.xz * side, 0.5, side - 0.5);
	vec2 one = vec2(mod(k, tiles.x), floor(k / tiles.x));
	vec2 two = vec2(mod(k + 1.0, tiles.x), floor((k + 1.0) / tiles.x));
	vec2 size = tiles * side;
	return mix(textureLod(gas, (one * side + in_) / size, 0.0), textureLod(gas, (two * side + in_) / size, 0.0), z - k);
}

void fragment() {
	if (is_temp_pass(CAMERA_VISIBLE_LAYERS)) discard;
	vec3 d = normalize(at - eye);
	float b = dot(eye, d);
	float q = b * b - dot(eye, eye) + bound * bound;
	if (q <= 0.0) discard;
	float a0 = max(-b - sqrt(q), 0.0);
	float a1 = -b + sqrt(q);
	if (a1 <= a0) discard;
	const int N = 72;
	float ds = (a1 - a0) / float(N);
	float s = a0 + ds * white(FRAGCOORD.xy);
	vec3 col = vec3(0.0);
	float thru = 1.0;
	for (int i = 0; i < N; i++) {
		vec3 p = eye + d * s;
		s += ds;
		float r = length(p);
		if (r > 0.54) continue;
		vec4 n = parts(p);
		float thin = n.a;
		vec3 k = n.xyz * tau * vec3(4.0, 6.5, 6.0) * ds;
		float all = k.x + k.y + k.z;
		if (all > 1e-5) {
			// Hotter deeper in: each part's light runs from its surface's colour to the inside's.
			vec3 in3 = clamp(1.25 - r / vec3(0.30, 0.20, 0.23), 0.0, 1.0);
			vec3 e = (mix(cool[0], hot[0], in3.x) * k.x + mix(cool[1], hot[1], in3.y) * k.y + mix(cool[2], hot[2], in3.z) * k.z) / all;
			float a = 1.0 - exp(-all);
			// A thick cloud is darker towards its edge, and hotter light comes out where the gas is open.
			float mu = max(dot(p / max(r, 1e-4), -d), 0.0);
			e *= mix(1.0, 0.30 + 0.95 * pow(mu, 0.8), thick) * (0.30 + 2.6 * thin * thin);
			col += thru * a * e;
			thru *= 1.0 - a;
		}
		if (cocoon > 0.0) {
			float c = smoothstep(0.80, 0.97, abs(p.y) / max(r, 1e-4)) * (1.0 - smoothstep(0.30, 0.54, r)) * smoothstep(0.10, 0.26, r);
			col += thru * cocoon_col * cocoon * c * (1.6 - 1.4 * thin) * ds * 5.0;
		}
		if (thru < 0.01) break;
	}
	ALBEDO = col * level;
	ALPHA = 1.0 - thru;
}

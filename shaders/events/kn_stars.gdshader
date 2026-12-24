shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

// Two neutron stars, 12 km in radius, drawn out by each other's tides, their collision, and what is left
// turning in the middle. Lengths in stars' radii. The orbit and the sizes are the published ones; the tide is the
// static one; the arms thrown off at the end are illustrative. docs/physics/kilonova.md#the-source.

#include "res://shaders/common/temp_pass.gdshaderinc"
#include "res://shaders/bodies/terrain_noise.gdshaderinc"

uniform vec3 eye;
uniform vec3 one;             // the two centres
uniform vec3 two;
uniform vec2 stretch = vec2(0.0);  // lengthening along the line between them, as a share
uniform vec2 size = vec2(1.0);
uniform float blend = 0.0;    // how far they have run together
uniform vec3 surface = vec3(0.65, 0.8, 1.0);
uniform float heat = 0.0;     // of the seam and the arms
uniform float arms = 0.0;     // their reach
uniform float turn = 0.0;
uniform float bound = 8.0;
uniform float level = 1.0;

varying vec3 at;

void vertex() { at = VERTEX; }

float white(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

float star(vec3 p, vec3 c, vec3 line, float k, float r) {
	vec3 q = p - c;
	float x = dot(q, line);
	// Lengthened one way, its volume kept.
	float l = r * (1.0 + k);
	float w = r / sqrt(1.0 + k);
	vec3 y = q - line * x;
	float g = length(vec2(x / l, length(y) / w));
	return (g - 1.0) * min(l, w);
}

float body(vec3 p) {
	vec3 line = normalize(two - one + vec3(1e-5, 0.0, 0.0));
	float a = star(p, one, line, stretch.x, size.x);
	float b = star(p, two, line, stretch.y, size.y);
	float k = 0.02 + blend;
	float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
	return mix(b, a, h) - k * h * (1.0 - h);
}

void fragment() {
	if (is_temp_pass(CAMERA_VISIBLE_LAYERS)) discard;
	vec3 d = normalize(at - eye);
	float b = dot(eye, d);
	float q = b * b - dot(eye, eye) + bound * bound;
	if (q <= 0.0) discard;
	float a0 = max(-b - sqrt(q), 0.0);
	float a1 = -b + sqrt(q);
	float s = a0;
	float hit = -1.0;
	float close = 1e9;
	for (int i = 0; i < 48; i++) {
		float g = body(eye + d * s);
		close = min(close, g);
		if (g < 0.0008 * s) { hit = s; break; }
		s += max(g * 0.9, 0.004 * s);
		if (s > a1) break;
	}
	vec3 col = vec3(0.0);
	float alpha = 0.0;
	if (hit > 0.0) {
		vec3 p = eye + d * hit;
		vec2 e = vec2(0.004, 0.0);
		vec3 n = normalize(vec3(body(p + e.xyy) - body(p - e.xyy), body(p + e.yxy) - body(p - e.yxy), body(p + e.yyx) - body(p - e.yyx)));
		float mu = max(dot(n, -d), 0.0);
		// Gravity turns light so far round that the limb hardly darkens.
		float limb = 0.22 + 0.95 * pow(mu, 0.75);
		vec3 mid = distance(p, one) < distance(p, two) ? p - one : p - two;
		float grain = fbm(mid * 5.0, 5);
		float seam = exp(-6.0 * abs(distance(p, one) - distance(p, two))) * heat;
		col = surface * 0.95 * limb * (0.30 + 1.35 * grain * grain * 1.6) * (1.0 + 1.6 * seam) + vec3(1.0, 0.85, 0.7) * seam * 0.7;
		alpha = 1.0;
		a1 = hit;
	} else {
		col = surface * (0.22 * exp(-close * 9.0) + 0.035 * exp(-close * 1.8));
	}
	if (arms > 0.0) {
		// Tidal arms: two trailing spirals in the orbit's plane, thin above and below.
		const int N = 26;
		// Only the slab they lie in.
		float tall = 2.6 * (0.16 + 0.13 * arms * 1.3);
		float iy = 1.0 / (abs(d.y) > 1e-4 ? d.y : 1e-4);
		vec2 cut = vec2(-tall - eye.y, tall - eye.y) * iy;
		a0 = max(a0, min(cut.x, cut.y));
		a1 = max(min(a1, max(cut.x, cut.y)), a0);
		float ds = (a1 - a0) / float(N);
		float x = a0 + ds * white(FRAGCOORD.xy);
		vec3 glow = vec3(0.0);
		float thru = 1.0;
		for (int i = 0; i < N; i++) {
			vec3 p = eye + d * x;
			x += ds;
			float r = length(p.xz);
			float thick = 0.16 + 0.13 * r;
			if (abs(p.y) > 3.0 * thick || r < 0.6 || r > arms * 1.3) continue;
			float az = atan(p.z, p.x);
			float wind = az - turn + 2.6 * log(max(r, 0.6));
			float w = fbm(vec3(p.xz * 1.3, r), 2);
			float arm = pow(0.5 + 0.5 * cos(2.0 * wind + 2.2 * (w - 0.5)), 3.0);
			float dens = (0.10 + arm) * (0.4 + 1.2 * w) * exp(-p.y * p.y / (thick * thick)) * smoothstep(0.7, 1.3, r) * (1.0 - smoothstep(arms * 0.55, arms * 1.25, r)) / (0.35 + 0.35 * r);
			float a = 1.0 - exp(-dens * ds * 1.7);
			vec3 c = mix(vec3(0.75, 0.86, 1.0), vec3(1.0, 0.72, 0.46), smoothstep(1.0, arms, r));
			glow += thru * a * c * 1.25;
			thru *= 1.0 - a;
		}
		col = glow * heat + col * mix(1.0, thru, heat);
		alpha = 1.0 - (1.0 - alpha) * mix(1.0, thru, heat);
	}
	ALBEDO = col * level;
	ALPHA = alpha;
}

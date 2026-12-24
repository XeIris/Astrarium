shader_type spatial;
render_mode unshaded, cull_disabled;

// Everything in and round a neutrino detector (sim/events/sn1987a/sn_tank_view.gd): lit by a
// lamp at the camera through metres of clear water, which takes the red out first, and by the
// cavern's lamps outside it. A phototube glows with the charge it caught (INSTANCE_CUSTOM:
// charge in photoelectrons, arrival in ns, 1 when put away). Linear HDR.

#include "res://shaders/common/temp_pass.gdshaderinc"

uniform vec3 albedo : source_color = vec3(0.5);
uniform float metal = 0.0;          // 1: a mirror in the albedo's colour
uniform float rough = 0.6;
uniform float grain = 0.0;          // relief of bare rock
uniform bool tube = false;
uniform bool glass = false;         // the face that sees the light
uniform vec3 half_size = vec3(7.2, 6.55, 7.2);
uniform bool round_tank = true;
uniform vec3 eye;                   // the camera, in the tank's own frame
uniform float ns_now = 1e6;         // the flash's clock
uniform float fade = 1.0;
uniform float lamp = 1.0;

varying vec3 at;
varying vec3 nrm;
varying flat vec3 hit;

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
	hit = tube ? INSTANCE_CUSTOM.xyz : vec3(0.0);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + eye;
	nrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	if (hit.z > 0.5) VERTEX = vec3(0.0);
}

// Metres of water between two points.
float wet(vec3 a, vec3 b) {
	vec3 d = b - a;
	vec3 inv = 1.0 / (d + vec3(1e-6));
	vec3 t0 = (-half_size - a) * inv;
	vec3 t1 = (half_size - a) * inv;
	vec3 lo = min(t0, t1);
	vec3 hi = max(t0, t1);
	float s0 = max(max(lo.x, max(lo.y, lo.z)), 0.0);
	float s1 = min(min(hi.x, min(hi.y, hi.z)), 1.0);
	return max(s1 - s0, 0.0) * length(d);
}

// One photoelectron is blue, tens are green, hundreds amber: a muon's cone keeps its shape.
vec3 charge_colour(float q) {
	float u = clamp(log(max(q, 0.6) / 0.6) / log(400.0), 0.0, 1.0);
	vec3 c = mix(vec3(0.08, 0.30, 1.0), vec3(0.06, 0.85, 0.62), min(u * 2.2, 1.0));
	return mix(c, vec3(1.0, 0.46, 0.08), smoothstep(0.42, 0.95, u));
}

void fragment() {
	if (is_temp_pass(CAMERA_VISIBLE_LAYERS)) discard;
	vec3 v = normalize(eye - at);
	vec3 n = normalize(FRONT_FACING ? nrm : -nrm);
	vec3 base = albedo;
	if (grain > 0.0) {
		vec3 q = at * 1.7;
		float a = noise(q) * 0.55 + noise(q * 2.7) * 0.3 + noise(q * 7.1) * 0.15;
		float e = 0.05;
		vec3 g = vec3(noise(q + vec3(e, 0, 0)), noise(q + vec3(0, e, 0)), noise(q + vec3(0, 0, e))) - noise(q);
		n = normalize(n - grain * g / e * 0.35);
		base *= 0.55 + 0.9 * a;
	}
	float dist = length(eye - at);
	float path = wet(eye, at);
	// Clear water: e-foldings per metre in red, green and blue. The blue is what is left.
	vec3 water = exp(-vec3(0.115, 0.042, 0.024) * path);
	bool inside = all(lessThan(abs(at), half_size + vec3(1.3, 1.6, 1.3)));
	// The lamp beside the lens, and a dim blue from the water all round.
	float nv = max(dot(n, v), 0.0);
	vec3 torch = vec3(1.0, 0.93, 0.82) * lamp * 230.0 / (60.0 + dist * dist);
	vec3 h = normalize(v + normalize(vec3(0.25, 0.9, 0.2)));
	float gloss = mix(160.0, 6.0, rough);
	vec3 lit = base * (1.0 - metal * 0.75) * nv * torch;
	lit += mix(vec3(0.04), base, metal) * pow(nv, gloss) * torch * mix(2.6, 0.25, rough);
	// A polished bulb shows the dark tank round it: brighter towards the top, black below.
	vec3 r = reflect(-v, n);
	vec3 round_about = mix(vec3(0.02, 0.05, 0.08), vec3(0.22, 0.42, 0.55), smoothstep(-0.3, 1.0, r.y)) * lamp;
	lit += mix(vec3(0.05), base * 1.6, metal) * round_about * (0.4 + 0.6 * pow(1.0 - nv, 2.0)) * (inside ? 1.0 : 0.3);
	lit += base * vec3(0.05, 0.10, 0.14) * lamp * (inside ? 1.0 : 0.4);
	if (!inside) {
		// The cavern's own lamps, up on the roof: warm, and never seen in the tank.
		vec3 l = vec3(0.0, half_size.y + 6.5, 0.0) - at;
		float d2 = dot(l, l);
		lit += base * vec3(1.0, 0.82, 0.58) * (0.25 + 0.75 * max(dot(n, normalize(l)), 0.0)) * 22.0 / (24.0 + d2);
	}
	vec3 c = lit * water;
	// Light scattered in by the water itself.
	c += vec3(0.006, 0.040, 0.085) * lamp * (1.0 - exp(-path * 0.07));
	if (glass && hit.x > 0.0) {
		float s = ns_now - hit.y;
		float on = smoothstep(-0.6, 0.4, s) * exp(-max(s, 0.0) / 70.0) * fade;
		c += charge_colour(hit.x) * on * min(1.3 + 0.7 * log(1.0 + hit.x), 2.6) * (0.45 + 0.55 * nv) * mix(vec3(1.0), water, 0.35);
	}
	ALBEDO = c;
}

shader_type spatial;
render_mode unshaded, cull_disabled;

// The inside of Sk −69 202 on the face of a cut through its middle (sim/events/sn1987a/sn_source_view.gd).
// The scene's scale runs over ten powers of ten, so everything here is worked in log10 of
// the radius in cm. Layers and shock are the run's; the churning is illustrative. Linear HDR.

#include "res://shaders/common/temp_pass.gdshaderinc"

uniform float lg_unit = 7.0;        // log10 cm in one scene unit
uniform float lg_shock = 7.0;
uniform float lg_core = 6.5;        // the neutrinosphere, or the iron core before it falls in
uniform float lg_star = 12.5276;
uniform float collapsed = 0.0;
uniform float neutrinos = 0.0;      // their luminosity, 1 at its height
uniform float beat = 0.0;
uniform float heat = 1.0;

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

float fbm(vec3 p) {
	return noise(p) * 0.5 + noise(p * 2.1 + 7.3) * 0.28 + noise(p * 4.3 + 1.7) * 0.15 + noise(p * 8.9) * 0.07;
}

void vertex() {
	at = VERTEX;
}

float line(float lr, float where, float w) {
	float d = (lr - where) / w;
	return exp(-d * d);
}

void fragment() {
	if (is_temp_pass(CAMERA_VISIBLE_LAYERS)) discard;
	float r = length(at);
	float lr = log(max(r, 1e-6)) / log(10.0) + lg_unit;
	if (lr > lg_star) discard;
	float px = max(fwidth(lr), 1e-5);
	// Noise round a cylinder whose height is log radius: alike at every scale, and no seam.
	vec3 q = vec3(at.xy / max(r, 1e-6) * 2.4, lr * 2.3026 * 2.4);
	// Outer layers cool and blue-grey, inner ones hotter: hydrogen, helium, carbon and oxygen, silicon, iron.
	vec3 c = mix(vec3(0.030, 0.060, 0.15), vec3(0.055, 0.11, 0.24), smoothstep(12.5, 11.0, lr));
	c = mix(c, vec3(0.16, 0.20, 0.17), smoothstep(10.72, 10.68, lr));
	c = mix(c, vec3(0.24, 0.17, 0.10), smoothstep(10.02, 9.98, lr));
	c = mix(c, vec3(0.26, 0.12, 0.055), smoothstep(8.72, 8.68, lr));
	c = mix(c, vec3(0.15, 0.12, 0.12), smoothstep(8.20, 8.16, lr));
	c *= mix(0.42, 0.95, smoothstep(10.6, 11.2, lr)) * (0.72 + 0.55 * fbm(q));
	float w = max(0.006, px * 0.8);
	c += vec3(0.30, 0.36, 0.44) * 0.13 * (line(lr, 10.7, w) + line(lr, 10.0, w) + line(lr, 8.7, w) + line(lr, 8.18, w));
	if (collapsed > 0.0) {
		// Behind the shock: gas heated and stirred by the neutrinos, cooling as it spreads.
		float behind = smoothstep(lg_shock + px, lg_shock - px, lr);
		float swirl = fbm(q * 1.5 + vec3(0.0, 0.0, -beat * 0.5) + 2.2 * fbm(q * 0.9 + beat * 0.12));
		vec3 hot = mix(vec3(0.16, 0.022, 0.006), vec3(0.78, 0.34, 0.10), smoothstep(0.34, 0.66, swirl));
		hot *= mix(0.35, 1.3, exp(-(lg_shock - lr) * 1.1)) * heat;
		c = mix(c, hot, behind);
		c += vec3(1.0, 0.80, 0.58) * 1.5 * exp(-pow((lr - lg_shock) / max(0.012, px), 2.0)) * heat;
		// Neutrinos stream through everything: ripples outward, their strength the burst's.
		float ring = pow(0.5 + 0.5 * sin((lr * 5.5 - beat * 3.0) * TAU), 10.0);
		c += vec3(0.42, 0.34, 1.0) * ring * neutrinos * 0.20 * smoothstep(lg_core, lg_core + 0.2, lr) * exp(-(lr - lg_core) * 0.35);
	}
	// The newborn neutron star, or the iron core before the fall.
	float in_core = smoothstep(lg_core + px, lg_core - px, lr);
	float limb = clamp((lg_core - lr) * 3.0, 0.0, 1.0);
	c = mix(c, collapsed > 0.0 ? mix(vec3(0.75, 0.70, 1.7), vec3(1.15, 1.15, 1.7), limb) * (0.45 + 0.55 * neutrinos) : c * 1.25, in_core);
	ALBEDO = c;
}

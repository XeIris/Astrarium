shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never;

// The gas rings round SN 1987A. Every place flashes up when the supernova's light has gone
// there and on to Earth, |p| − p·earth further than the direct way, then fades as its gas
// recombines. Positions are in ring radii. Linear HDR, added to what is behind.

#include "res://shaders/common/temp_pass.gdshaderinc"

uniform float days = 0.0;
uniform float radius_days = 240.5;
uniform float fade_days = 330.0;
uniform vec3 earth = vec3(0.0, 0.0, 1.0);
uniform vec3 colour = vec3(1.0, 0.45, 0.25);
uniform float level = 1.0;
uniform float seen = 0.012;         // how much of an unlit ring is sketched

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
	float late = (length(at) - dot(at, earth)) * radius_days;
	float s = days - late;
	float lit = s > 0.0 ? exp(-s / fade_days) * (1.0 - exp(-s / 12.0)) : 0.0;
	float n = 0.35 + 1.5 * smoothstep(0.25, 0.8, noise(at * 7.0) * 0.6 + noise(at * 19.0) * 0.4);
	// A soft tube: brightest along its middle.
	float mu = abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = colour * (lit * level * n + seen) * pow(mu, 1.6);
	ALPHA = 0.0;
}

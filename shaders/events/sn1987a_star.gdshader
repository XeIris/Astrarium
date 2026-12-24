shader_type spatial;
render_mode unshaded, cull_back;

// The surface of the star, and after the shock comes out the supernova's photosphere: one
// colour of light, darker to the limb, with a slow mottling. `cut` leaves out the half on
// the near side of the cut. Linear HDR.

#include "res://shaders/common/temp_pass.gdshaderinc"

uniform vec3 colour = vec3(0.6, 0.75, 1.0);
uniform float level = 1.0;
uniform bool cut = false;
uniform vec3 cut_normal = vec3(0.0, 0.0, 1.0);
uniform float beat = 0.0;
uniform float mottle = 0.15;
uniform float glow_through = 0.0;   // the shock about to break out
uniform float solid = 1.0;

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
	vec3 d = normalize(at);
	if (cut && dot(d, cut_normal) > 0.0) discard;
	if (hash(vec3(FRAGCOORD.xy, 3.0)) > solid) discard;
	float mu = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float n = noise(d * 5.0 + beat * 0.06) * 0.6 + noise(d * 13.0 - beat * 0.05) * 0.4;
	vec3 c = colour * level * (0.12 + 0.88 * mu) * (1.0 - mottle + 2.0 * mottle * n);
	c += vec3(0.7, 0.5, 1.2) * glow_through * (0.4 + n);
	ALBEDO = c;
}

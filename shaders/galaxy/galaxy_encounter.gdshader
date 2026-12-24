// An encounter's stars (sim/galaxy/gal_encounter_visual.gd): one camera-facing quad per star,
// four vertices each, the star's index VERTEX_ID / 4. Its position (encounter frame, kpc) and
// tag (its galaxy, + 4 for a bulge star) are a texel of uPos; each tag's light per star
// (Sun-luminances, per channel) and blob σ (kpc) are uniforms. A Gaussian of radiance L/(4π)/(2πσ²), widened to no less than
// MIN_PX pixels with its light kept, over a quad of ±2σ that holds erf(√2)² of it.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, skip_vertex_transform;

#include "res://shaders/common/temp_pass.gdshaderinc"

const float MIN_PX = 0.7;
const float EXTENT = 2.0;
const float HELD = 0.9110697;

uniform sampler2D uPos : filter_nearest, repeat_disable;
uniform int uTexW = 1024;
// The camera in the encounter's frame, kpc.
uniform vec3 uCam = vec3(0.0);
uniform vec4 uLight[8];
uniform float uSigma[8];
// The glow's: pixel value per L☉ kpc⁻² sr⁻¹ over 4π.
uniform float uGain = 1.0;
uniform float uPix = 1e-3;
uniform bool uPhoto = false;

varying vec3 vCol;
varying vec2 vUV;
varying float vCore;
varying vec3 vRadius;
varying flat vec3 vCentre;
varying flat vec3 vYoung;

void vertex() {
	int i = VERTEX_ID / 4;
	int c = VERTEX_ID - 4 * i;
	vec2 corner = vec2(c == 1 || c == 2 ? 1.0 : -1.0, c >= 2 ? 1.0 : -1.0);
	vec4 t = texelFetch(uPos, ivec2(i % uTexW, i / uTexW), 0);
	int g = clamp(int(t.w + 0.5), 0, 7);
	vec3 rel = t.xyz - uCam;
	float dist = max(length(rel), 1e-6);
	float s = max(uSigma[g], MIN_PX * uPix * dist);
	vCol = uLight[g].rgb * uGain / (6.2831853 * s * s * HELD);
	// A diffuse population carries the faint tidal tails between sparsely
	// sampled stars. Concentrate the remaining light in a narrower kernel.
	vCore = 1.0;
	vYoung = vec3(1.0);
	if (uPhoto) {
		bool young = g < 4;
		float blur = young ? 4.15 : 1.66;
		// A stable subset of the luminous disc particles represents compact
		// associations. Keep their colours attached to the same trajectories.
		uint h = uint(i) * 747796405u + 2891336453u;
		h = ((h >> ((h >> 28u) + 4u)) ^ h) * 277803737u;
		float age = float(h >> 8u) * (1.0 / 16777216.0);
		vYoung = young ? mix(vec3(0.70, 1.13, 1.86), vec3(4.7, 0.45, 0.69), smoothstep(0.93, 1.0, age)) : vec3(1.0);
		vCol *= (young ? vec3(1.23, 1.63, 2.08) : vec3(1.99, 1.68, 1.29)) / (blur * blur);
		vCore = min(blur * 1.45, blur * s / (MIN_PX * uPix * dist));
		s *= blur;
	}
	vUV = corner * EXTENT;
	vec4 view = VIEW_MATRIX * vec4(rel, 1.0);
	vCentre = view.xyz / s;
	view.xy += corner * EXTENT * s;
	vRadius = view.xyz;
	VERTEX = view.xyz;
}

void fragment() {
	if (is_temp_pass(CAMERA_VISIBLE_LAYERS)) discard;
	float r = -0.5 * dot(vUV, vUV);
	if (uPhoto) {
		vec3 impact = cross(normalize(vRadius), vCentre);
		r = -0.5 * dot(impact, impact);
		float k = vCore * vCore;
		ALBEDO = vCol * mix(vec3(exp(r)), vYoung * HELD * k * exp(r * k), 0.20);
	} else {
		ALBEDO = vCol * exp(r);
	}
}

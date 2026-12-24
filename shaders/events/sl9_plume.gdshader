shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_front, depth_draw_never, depth_test_disabled;

// A plume over Jupiter: every grain on its own parabola since one instant, so the cloud at time
// t is the launch velocities spread out, v = (x + ½ g t²) / t (Sl9Plume.column is the same model
// for the telescope). Marched in km on the site's own axes, x east, y north, z up. Only what has
// risen out of the planet's shadow is lit by the Sun; the young plume glows by its own heat. The
// knots and rays are drawn in launch velocity, so they stretch as the cloud does; their pattern is
// illustrative.

#include "res://shaders/common/temp_pass.gdshaderinc"
#include "res://shaders/bodies/terrain_noise.gdshaderinc"

uniform sampler2D uDepth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 uEye;            // km, site axes
uniform float uBig;           // vm t, km: the shell's radius
uniform float uDrop;          // ½ g t², km
uniform float uTau;           // optical depth per km through the middle, already thinned
uniform vec3 uAxis;
uniform float uCone;
uniform vec3 uSun;            // toward the Sun, site axes
uniform vec3 uCentre;         // the planet's centre, km, site axes
uniform vec3 uGlow = vec3(0.0);
uniform float uTemp = 300.0;
uniform float uSunLevel = 1.0;
uniform float uSeed = 0.0;
uniform float uFlashUp = 0.0;   // height of the hot light, km
const float R_CLOUD = 69300.0;
const float RE = 71492.0;     // km in a unit of the scene

varying vec3 at;

void vertex() { at = VERTEX; }

float white(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	// `at` is on a unit sphere round the shell's centre.
	vec3 c = vec3(0.0, 0.0, -uDrop);
	vec3 far = c + at * uBig * 1.02;
	vec3 d = normalize(far - uEye);
	vec3 o = uEye - c;
	float b = dot(o, d);
	float disc = b * b - dot(o, o) + uBig * uBig;
	if (disc <= 0.0) discard;
	float s0 = max(-b - sqrt(disc), 0.0);
	float s1 = -b + sqrt(disc);
	// Stop at whatever is drawn already: the clouds.
	float z = texture(uDepth, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	if (z > 0.0) s1 = min(s1, length(v.xyz / v.w) * RE);
	if (s1 <= s0) discard;
	const int N = 44;
	float ds = (s1 - s0) / float(N);
	float jit = white(FRAGCOORD.xy + fract(TIME) * 61.0);
	vec3 sum = vec3(0.0);
	float through = 1.0;
	float fw = length(fwidth(at));
	int oct = fw < 0.01 ? 5 : 3;
	float mu = dot(d, uSun);
	// Smoke of fine dark grains: mostly forward scattering, with some back.
	float phase = 0.55 + 0.9 * pow(max(mu, 0.0), 4.0) + 0.25 * max(-mu, 0.0);
	for (int i = 0; i < N; i++) {
		vec3 p = uEye + d * (s0 + (float(i) + jit) * ds);
		vec3 q = p - c;
		float r = length(q);
		vec3 u = q / max(r, 1e-4);
		float cosa = dot(u, uAxis);
		if (cosa < uCone) continue;
		float w = r / uBig;
		vec3 from = p - uCentre;
		if (length(from) < length(uCentre) * 0.999) continue;
		float n = fbm(u * 6.0 + vec3(uSeed, 0.0, w * 2.6), oct) * 0.6 + fbm(u * 15.0 + vec3(0.0, uSeed, w * 7.0), 4) * 0.4;
		float knots = sstep(0.36, 0.60, n);
		float rho = pow(max(w, 0.12), -0.45) * sstep(uCone, uCone + 0.30, cosa) * (0.22 + 2.6 * knots * knots) * (1.0 - sstep(0.62 + 0.36 * knots, 1.0, w));
		if (rho <= 0.0) continue;
		// How far the sunbeam to here cleared the planet's edge, km.
		float bs = dot(from, uSun);
		float miss = bs > 0.0 ? 1e6 : length(from - bs * uSun) - R_CLOUD;
		float lit = sstep(0.0, 160.0, miss);
		vec3 day = mix(vec3(1.0, 0.42, 0.16), vec3(1.0, 0.93, 0.84), sstep(40.0, 420.0, miss)) * lit;
		float step_tau = rho * uTau * ds;
		float a = 1.0 - exp(-step_tau);
		// The Sun's light inside the cloud, thinned toward its shaded side.
		float shade = exp(-uTau * uBig * 0.45 * (1.0 - 0.5 * (1.0 + dot(u, uSun)) * w));
		vec3 hot = uGlow * exp(-pow(length(p - vec3(0.0, 0.0, uFlashUp)) / (uBig * 0.35 + 30.0), 2.0) * 2.0);
		// In the shadow, only what the lit cloud and the bright horizon scatter down (a guess).
		sum += through * a * (vec3(0.52, 0.46, 0.40) * (day * phase * uSunLevel * mix(shade, 1.0, 0.45) + vec3(0.050, 0.040, 0.036)) + hot);
		through *= 1.0 - a;
		if (through < 0.01) break;
	}
	float alpha = 1.0 - through;
	if (alpha < 0.002) discard;
	if (is_temp_pass(CAMERA_VISIBLE_LAYERS)) {
		if (alpha < 0.05) discard;
		ALBEDO = vec3(temp_code(uTemp), 0.0, 0.0);
		ALPHA = 1.0;
	} else {
		ALBEDO = sum;
		ALPHA = alpha;
	}
}

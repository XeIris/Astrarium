// The Sun and its corona on a card facing the camera, for the bent-light view: limb darkening, coarse
// granulation, and Baumbach's fall of brightness held in range by eye.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled;

#include "res://shaders/common/temp_pass.gdshaderinc"

uniform float uSize = 9.0;
uniform float uMoon = 0.0;   // the Moon's radius over the Sun's; 0 leaves the Sun bare
uniform float uGain = 1.0;   // the corona's exposure
varying vec2 vP;

void vertex() {
	vP = VERTEX.xy * 2.0 * uSize;
	vec4 c = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	POSITION = PROJECTION_MATRIX * (c + vec4(vP, 0.0, 0.0));
}

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float r = length(vP);
	float px = fwidth(r);
	float disc = 1.0 - smoothstep(1.0 - px, 1.0 + px, r);
	float mu = sqrt(max(1.0 - r * r, 0.0));
	vec2 q = vP / (0.35 + 0.65 * mu) * 14.0;
	float g = 0.92 + 0.16 * (0.6 * n2(q) + 0.4 * n2(q * 2.7));
	vec3 sun = vec3(1.0, 0.86, 0.62) * 2.6 * (1.0 - 0.6 * (1.0 - mu)) * g;
	float o = max(r, 1.0);
	float a = atan(vP.x, vP.y);
	float k = (0.0532 * pow(o, -2.5) + 1.425 * pow(o, -7.0) + 2.565 * pow(o, -17.0)) * (0.8 + 0.4 * n2(vec2(a * 9.0, o * 0.4)));
	vec3 cor = vec3(1.0, 0.95, 0.88) * 0.55 * k * pow(1.0 + k / 0.03, -0.65) * 3.0 * smoothstep(uSize, uSize * 0.5, r);
	float moon = uMoon > 0.0 ? 1.0 - smoothstep(uMoon - px, uMoon + px, r) : 0.0;
	if (is_temp_pass(CAMERA_VISIBLE_LAYERS)) {
		// The bare photosphere. What is seen of the corona is its light scattered, so it is left out, as star_corona's is.
		if (disc * (1.0 - moon) < 0.5) discard;
		ALBEDO = vec3(temp_code(5772.0), 0.0, 0.0);
		ALPHA = 1.0;
	} else {
		ALBEDO = mix(mix(cor * uGain, sun, disc), vec3(0.0), moon);
		ALPHA = max(disc, moon);
	}
}

shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_front, depth_draw_never;

// The haze over Jupiter's edge, by how high each line of sight passes above the clouds: thin and
// bright where the Sun is up, red where it is just below the horizon, gone in the night. It is
// drawn a few times deeper than the real one, whose scale height is under 30 km.

#include "res://shaders/common/temp_pass.gdshaderinc"

uniform vec3 uEye;          // planet's radii, the flattening taken out
uniform vec3 uSunward;      // the same axes
uniform vec3 uTint = vec3(0.70, 0.60, 0.46);
uniform float uLevel = 1.0;
const float RE = 71492.0;

varying vec3 at;

void vertex() { at = VERTEX; }

void fragment() {
	if (is_temp_pass(CAMERA_VISIBLE_LAYERS)) discard;
	vec3 d = normalize(at - uEye);
	float b = -dot(uEye, d);
	if (b <= 0.0) discard;
	vec3 p = uEye + d * b;
	// The mesh is the clouds' sphere drawn 1.02 times as large.
	float r = length(p);
	float h = (r * 1.02 - 1.0) * RE;
	// Never thinner than the screen can show from far away.
	float deep = max(75.0, fwidth(h) * 0.9);
	float a = exp(-max(h, 0.0) / deep) * smoothstep(-2.0 * deep, 0.0, h);
	float up = dot(p / r, uSunward);
	float day = smoothstep(-0.10, 0.10, up);
	float dusk = smoothstep(-0.19, -0.04, up) * (1.0 - smoothstep(-0.02, 0.16, up));
	float ahead = pow(max(dot(d, uSunward), 0.0), 6.0);
	vec3 c = uTint * day * 0.85 + vec3(1.0, 0.36, 0.10) * dusk * (0.35 + 1.5 * ahead);
	ALBEDO = c * a * uLevel * (1.0 + 1.2 * ahead);
	ALPHA = 0.0;
}

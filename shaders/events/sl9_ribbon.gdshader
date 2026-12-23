shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never;

// A strip along a curve, always facing the camera (Sl9View builds it): the train's sheet of dust,
// or a line of sight. UV.x runs along it, UV.y across; COLOR.a is the strength at that point.

#include "res://shaders/common/temp_pass.gdshaderinc"
#include "res://shaders/bodies/terrain_noise.gdshaderinc"

uniform vec3 uCol = vec3(1.0);
uniform float uDust = 0.0;
uniform float uDash = 0.0;         // dashes along the whole strip, 0 for a plain line

void fragment() {
	if (is_temp_pass(CAMERA_VISIBLE_LAYERS)) discard;
	float y = UV.y * 2.0 - 1.0;
	float s;
	if (uDust > 0.0) {
		float n = fbm(vec3(UV.x * 90.0, y * 2.5, 4.0), 4);
		s = exp(-y * y * 5.0) * (0.35 + 1.1 * n) + 0.6 * exp(-y * y * 60.0);
	} else {
		s = 1.0 - smoothstep(0.5, 1.0, abs(y));
		if (uDash > 0.0) s *= smoothstep(0.45, 0.55, abs(fract(UV.x * uDash) - 0.5) * 2.0);
	}
	ALBEDO = uCol * s * COLOR.a;
	ALPHA = 0.0;
}

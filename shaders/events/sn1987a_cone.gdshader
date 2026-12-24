shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never;

// Cherenkov light crossing the water (sn_tank_view.gd): the thin front that a charged
// particle's flash makes, and a faint trace of where it has been. UV.x is metres from
// where the light began, UV2.x the ns at which the particle passed there.

#include "res://shaders/common/temp_pass.gdshaderinc"

uniform float ns_now = 0.0;
uniform float fade = 1.0;
uniform float gain = 1.0;

void fragment() {
	if (is_temp_pass(CAMERA_VISIBLE_LAYERS)) discard;
	float s = (ns_now - UV2.x) * 0.2254 - UV.x;   // metres behind the front
	float front = exp(-s * s / 0.05);
	float trail = step(0.0, s) * 0.05 * exp(-max(s, 0.0) / 14.0);
	ALBEDO = vec3(0.16, 0.42, 1.0) * (front * 0.55 + trail) * fade * gain;
	ALPHA = 0.0;
}

shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

// One jet as a strip along its axis that faces the camera: UV.x from the middle to c·t, UV.y across. How it looks
// is illustrative; that it is narrow, points up to 30° away from us and moves at nearly c is measured.

#include "res://shaders/common/temp_pass.gdshaderinc"
#include "res://shaders/bodies/terrain_noise.gdshaderinc"

uniform float from = 0.0;     // the stretch that holds matter, as shares of c·t
uniform float to = 1.0;
uniform float power = 0.0;
uniform float near = 1.0;     // beaming: the side that comes towards the camera is brighter
uniform float flow = 0.0;
uniform vec3 col = vec3(0.62, 0.74, 1.0);

void fragment() {
	if (is_temp_pass(CAMERA_VISIBLE_LAYERS)) discard;
	float x = UV.x;
	float y = abs(UV.y * 2.0 - 1.0);
	float in_ = smoothstep(from - 0.05, from + 0.03, x) * (1.0 - smoothstep(to - 0.015, to + 0.004, x));
	float n = fbm(vec3(x * 22.0 - flow, UV.y * 4.0, flow * 0.15), 4);
	float core = exp(-y * y * 60.0);
	float sheath = exp(-y * y * 5.0);
	// A bow of swept-up gas at the head.
	float head = exp(-pow((x - to + 0.02 + 0.10 * y * y) / 0.02, 2.0)) * exp(-y * y * 4.0);
	float s = (core * (0.9 + 2.2 * n) + 0.13 * sheath * n * n * 3.0) * in_ + 0.9 * head * (0.4 + n);
	s *= smoothstep(0.0, 0.02, x) * (1.0 - smoothstep(0.85, 1.0, y));
	ALBEDO = (mix(col, vec3(0.92, 0.96, 1.0), 0.8 * core) * s) * power * near;
	ALPHA = 1.0;
}

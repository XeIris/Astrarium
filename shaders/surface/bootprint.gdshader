// A BOOTPRINT, multiplied into the ground under it (Footprints), so it keeps the ground's own colour. Like a
// wheel's track (track.gdshader) it is a height field relit as relief: the sole pressed in, its tread bars, and
// the rim of soil it pushed up. UV: x across the quad, y from the toe to the heel.
shader_type spatial;
render_mode blend_mul, unshaded, cull_disabled, depth_draw_never, fog_disabled;

// Toward the Sun, in the site's frame.
uniform vec3 uSun = vec3(0.3, 0.8, 0.2);

const vec2 SIZE = vec2(0.150, 0.335);
const float PRESSED = 0.014;

varying flat float vSide;
varying flat float vRough;
varying flat vec3 vAcross;
varying flat vec3 vAlong;
varying flat vec3 vUp;

void vertex() {
	vSide = INSTANCE_CUSTOM.x;
	vRough = INSTANCE_CUSTOM.y;
	vAcross = normalize(MODEL_MATRIX[0].xyz);
	vUp = normalize(MODEL_MATRIX[1].xyz);
	vAlong = normalize(MODEL_MATRIX[2].xyz);
}

// Signed distance outside the sole, m. p: metres from the middle, y toward the toe.
float sole(vec2 p) {
	p.x -= vSide * 0.006 * smoothstep(-0.02, 0.10, p.y);
	float ball = length((p - vec2(0.0, 0.062)) / vec2(0.050, 0.078)) - 1.0;
	float heel = length((p - vec2(0.0, -0.090)) / vec2(0.037, 0.048)) - 1.0;
	float waist = max(abs(p.x) - 0.031, abs(p.y + 0.02) - 0.075);
	return min(min(ball * 0.050, heel * 0.037), waist);
}

float height(vec2 p, float detail) {
	float d = sole(p);
	float in_ = 1.0 - smoothstep(-0.005, 0.003, d);
	float bars = smoothstep(0.30, 0.62, 0.5 + 0.5 * cos(6.2831853 * p.y / 0.0185));
	float rim = exp(-pow((d - 0.008) / 0.006, 2.0));
	return -PRESSED * in_ + 0.0065 * bars * in_ * detail + PRESSED * 0.32 * rim * (0.75 + 0.5 * vRough);
}

void fragment() {
	vec2 p = (UV - 0.5) * SIZE * vec2(1.0, -1.0);
	float detail = 1.0 - smoothstep(0.30, 0.9, fwidth(p.y) / 0.0185);
	float e = 0.0016;
	vec3 n = normalize(vec3(height(p - vec2(e, 0.0), detail) - height(p + vec2(e, 0.0), detail),
		height(p - vec2(0.0, e), detail) - height(p + vec2(0.0, e), detail), 2.0 * e));
	vec3 st = vec3(dot(uSun, -vAcross), dot(uSun, vAlong), dot(uSun, vUp));
	float flat_l = max(st.z, 0.08);
	float lit = max(dot(n, st), 0.0);
	// The near wall shadows the floor when the Sun is low.
	vec2 toward = st.xy / max(st.z, 0.05);
	float h = height(p, detail);
	float shade = 1.0;
	for (int i = 1; i <= 5; i++) {
		float s = float(i) * 0.0045;
		float over = height(p + normalize(st.xy + vec2(1e-5)) * s, detail) - h - s / max(length(toward), 1e-3);
		shade = min(shade, 1.0 - smoothstep(0.0, 0.003, over));
	}
	float k = mix(0.24, 1.0, shade) * clamp(lit / flat_l, 0.22, 1.7);
	// Soil that is pressed is a little darker.
	k *= mix(1.0, 0.86, 1.0 - smoothstep(-0.004, 0.002, sole(p)));
	float edge = 1.0 - smoothstep(0.016, 0.024, sole(p));
	float night = smoothstep(-0.01, 0.03, uSun.y);
	ALBEDO = vec3(mix(1.0, k, edge * night));
}

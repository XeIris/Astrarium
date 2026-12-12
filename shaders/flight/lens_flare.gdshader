// LENS GHOSTS, the rest of what a camera does with the sun in frame (sun_disc.gdshader
// does the core, glare and starburst). Pairs of reflections off lens surfaces put
// defocused iris images (a 7-blade heptagon here) on the line from the sun through
// the frame centre, at fixed fractions of its offset, tinted by the coatings (green
// and magenta modern, amber old). Brightness follows the light entering the lens (the
// sun's radiance after air and cloud, one colour from the script) times the uncovered
// fraction of the disc (depth at the sun's screen position), fading as the sun leaves
// the frame. Full-screen, additive (premultiplied, ALPHA = 0), drawn last.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, skip_vertex_transform;

uniform sampler2D uDepth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 uSunLocal = vec3(0.0, 1.0, 0.0);   // direction to the sun, local frame
uniform vec3 uSunRGB = vec3(0.0);               // radiance entering the lens, HDR (0 = off)
uniform float uDist = 3.0e6;                    // the sun sprite's distance, m
uniform float uStrength = 1.0;

varying vec2 vSuv;
varying float vOnFrame;
varying float vDThresh;

void vertex() {
	vec3 sv = mat3(VIEW_MATRIX) * uSunLocal;
	bool active = max(uSunRGB.r, max(uSunRGB.g, uSunRGB.b)) > 0.0 && sv.z <= -0.05;
	vec4 cp = PROJECTION_MATRIX * vec4(sv * 1000.0, 1.0);
	vSuv = cp.xy / cp.w * 0.5 + 0.5;
	vec2 off = abs(vSuv - 0.5);
	vOnFrame = active ? (1.0 - smoothstep(0.48, 0.62, max(off.x, off.y))) : 0.0;
	vec3 sd = normalize(sv);
	vDThresh = PROJECTION_MATRIX[3][2] / (uDist * 0.9 * max(-sd.z, 1e-4)) - PROJECTION_MATRIX[2][2];
	// Collapse the full-screen quad when the sun is behind/off-frame so zero fragments launch.
	POSITION = vOnFrame > 0.0 ? vec4(VERTEX.xy * 2.0, 0.0, 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
}

// a regular n-gon of circumradius 1: < 1 inside
float ngon(vec2 p, float n, float rot) {
	float a = atan(p.y, p.x) + rot;
	float seg = 6.2831853 / n;
	return length(p) * cos(mod(a, seg) - 0.5 * seg) / cos(0.5 * seg);
}

void fragment() {
	if (vOnFrame <= 0.0) discard;
	float aspect = VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
	vec2 q = (SCREEN_UV - 0.5) * vec2(aspect, 1.0);
	vec2 s = (vSuv - 0.5) * vec2(aspect, 1.0);
	float ls = length(s);
	float grow = 1.0 + 0.35 * ls;
	// (position along the axis as a multiple of the sun's offset, radius as a
	// fraction of the frame height, tint, strength)
	const int N = 7;
	const float K[7] = float[7](-0.28, -0.52, -0.78, -1.12, -1.55, 0.36, 0.62);
	const float Rr[7] = float[7](0.018, 0.045, 0.030, 0.10, 0.055, 0.012, 0.024);
	const vec3 C[7] = vec3[7](vec3(0.45, 1.0, 0.55), vec3(0.95, 0.45, 1.0), vec3(1.0, 0.75, 0.35),
		vec3(0.35, 0.55, 1.0), vec3(0.55, 1.0, 0.8), vec3(1.0, 0.6, 0.3), vec3(0.6, 0.7, 1.0));
	const float S[7] = float[7](1.0, 0.55, 0.8, 0.22, 0.35, 1.3, 0.6);
	vec3 col = vec3(0.0);
	for (int i = 0; i < N; i++) {
		float r = Rr[i] * grow;   // ghosts grow off-axis
		vec2 dp = q - s * K[i];
		// Exact circumcircle reject: ngon(dp / r) >= |dp| / r >= 1 outside the circle.
		if (dot(dp, dp) >= r * r) continue;
		float d = ngon(dp / r, 7.0, 0.31);
		// a soft-edged disc with a slightly brighter rim, as a defocused
		// aperture image is
		float body = 1.0 - smoothstep(0.82, 1.0, d);
		float rim = smoothstep(0.7, 0.95, d) * body;
		col += C[i] * S[i] * (0.55 * body + 0.6 * rim) / (1.0 + 60.0 * r * r);
	}
	// a faint halo round the frame centre, the size of the sun's offset: the
	// reflection off the sensor cover glass
	float halo_mask = smoothstep(0.05, 0.25, ls);
	if (halo_mask > 0.0) {
		float dh = abs(length(q) - ls * 0.9);
		if (dh < 0.05) {
			float u = dh * (1.0 / 0.012);
			col += vec3(0.6, 0.8, 1.0) * (exp(-u * u) * 0.12 * halo_mask);
		}
	}
	vec3 rgb = col * uSunRGB * (4.0e-5 * uStrength * vOnFrame);
	if (!(max(rgb.r, max(rgb.g, rgb.b)) >= 1e-4)) discard;

	// Sample sun occlusion only for fragments inside a ghost or the halo (~5% of pixels).
	const vec2 OFF5[5] = vec2[5](
		vec2(0.0, 0.0), vec2(0.0, 0.002), vec2(-0.002, 0.0), vec2(0.0, -0.002), vec2(0.002, 0.0)
	);
	float open = 0.0;
	for (int i = 0; i < 5; i++) {
		vec2 uv = vSuv + OFF5[i];
		bool in_view = all(greaterThanEqual(uv, vec2(0.0))) && all(lessThanEqual(uv, vec2(1.0)));
		open += (!in_view || textureLod(uDepth, uv, 0.0).r < vDThresh) ? 1.0 : 0.0;
	}
	open *= 0.2;
	if (open <= 0.0) discard;
	rgb *= open;
	if (!(max(rgb.r, max(rgb.g, rgb.b)) >= 1e-4)) discard;
	ALBEDO = rgb;
	ALPHA = 0.0;
}

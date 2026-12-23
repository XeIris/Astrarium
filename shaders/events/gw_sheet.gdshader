shader_type spatial;
// The strain in the orbit's plane as a sheet's height: illustrative (docs/physics/gravitational-waves.md).
// Every point shows the wave that left the middle r/c earlier.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://shaders/common/temp_pass.gdshaderinc"

uniform sampler2D wave : filter_linear, repeat_disable;  // cos and sin parts of h·r, in sheet units
uniform float t = 0.0;          // s as received, from the peak
uniform float t0 = -3.0;        // the texture's first time and length
uniform float len = 3.2;
uniform float slow = 3.3e-4;    // s a unit of length takes light, as received
uniform float inner = 6.0;
uniform float outer = 90.0;
uniform float gain = 1.0;
varying float h;
varying vec2 at;

vec2 parts(float x) {
	// One long row folded into the texture's lines.
	ivec2 s = textureSize(wave, 0);
	float n = float(s.x * s.y);
	float q = clamp((x - t0) / len, 0.0, 1.0) * (n - 1.0);
	int i = int(q);
	vec2 a = texelFetch(wave, ivec2(i % s.x, i / s.x), 0).rg;
	int j = min(i + 1, int(n) - 1);
	return mix(a, texelFetch(wave, ivec2(j % s.x, j / s.x), 0).rg, fract(q)) * step(t0, x) * step(x, t0 + len);
}

void vertex() {
	float r = length(VERTEX.xz);
	float az = atan(VERTEX.z, VERTEX.x);
	vec2 p = parts(t - r * slow);
	h = (p.x * cos(2.0 * az) + p.y * sin(2.0 * az)) * smoothstep(inner, inner * 2.2, r);
	at = VERTEX.xz;
	VERTEX.y += h * gain;
}

void fragment() {
	// A drawing of the strain, with no temperature.
	if (is_temp_pass(CAMERA_VISIBLE_LAYERS)) discard;
	float r = length(at);
	vec2 g = at / 4.0;
	vec2 w = fwidth(g);
	vec2 d = abs(fract(g - 0.5) - 0.5) / max(w, vec2(1e-5));
	float line = (1.0 - min(min(d.x, d.y), 1.0)) * clamp(0.35 / max(max(w.x, w.y), 1e-5), 0.0, 1.0);
	float fade = smoothstep(inner, inner * 1.6, r) * (1.0 - smoothstep(outer * 0.55, outer, r));
	float k = clamp(h * gain / 2.5, -1.0, 1.0);
	vec3 col = mix(vec3(0.16, 0.20, 0.28), k > 0.0 ? vec3(1.0, 0.55, 0.16) : vec3(0.16, 0.5, 1.0), abs(k));
	ALBEDO = col * (0.10 * abs(k) + line * (0.25 + 0.75 * abs(k))) * fade;
}

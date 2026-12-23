// A star's light passing the Sun, as a ribbon that faces the camera: UV.x runs along the ray, UV.y across it.
// The path is the weak field's own, y = b − A/2 (√(z²+b²) − z) with A = 4M(1+γ)/2 / b, times uTimes; it leaves
// for the Earth level with the axis. docs/physics/eclipse1919.md#the-bent-light.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

#include "res://shaders/common/temp_pass.gdshaderinc"

uniform vec2 uDir = vec2(1.0, 0.0);   // from the Sun, across the line of sight
uniform float uB = 2.0;               // Sun radii
uniform float uBend = 0.0;            // A·b: 4GM/c² in Sun radii, the law's share, times the exaggeration
uniform float uReach = 60.0;
uniform float uWide = 0.05;
uniform float uTime = 0.0;            // Sun radii that light has gone
uniform vec3 uCol = vec3(1.0, 0.7, 0.35);
uniform float uStraight = 0.0;        // 1 draws where the star seems to be

varying float vZ;

vec3 path(float z) {
	float y = uB - 0.5 * uBend / uB * (sqrt(z * z + uB * uB) - z);
	return vec3(uDir * mix(y, uB, uStraight), z);
}

void vertex() {
	float z = mix(-uReach, uReach * (uStraight > 0.5 ? 0.0 : 1.0), UV.x);
	vZ = z;
	vec4 p = MODELVIEW_MATRIX * vec4(path(z), 1.0);
	vec4 q = MODELVIEW_MATRIX * vec4(path(z + 0.05), 1.0);
	vec2 s = q.xy / -q.z - p.xy / -p.z;
	vec2 n = length(s) > 1e-9 ? normalize(vec2(-s.y, s.x)) : vec2(1.0, 0.0);
	// Never thinner than about a pixel and a half.
	float w = max(uWide, -p.z * 1.5 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y));
	p.xy += n * (UV.y - 0.5) * 2.0 * w;
	POSITION = PROJECTION_MATRIX * p;
}

void fragment() {
	// A drawing of a path, with no temperature.
	if (is_temp_pass(CAMERA_VISIBLE_LAYERS)) discard;
	float across = 1.0 - pow(abs(UV.y - 0.5) * 2.0, 2.0);
	float ends = smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.92, mix(UV.x, 0.5, uStraight));
	float on = uStraight > 0.5 ? step(0.5, fract(vZ * 0.5)) * 0.35 : 0.30;
	// A crest of light every fifteen Sun radii, going at one speed on every ray.
	float crest = fract((vZ - uTime) / 15.0);
	if (uStraight < 0.5) on += 2.6 * exp(-pow((crest - 0.5) * 15.0 / 0.7, 2.0));
	ALBEDO = uCol * on * across * ends;
}

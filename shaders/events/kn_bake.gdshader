shader_type canvas_item;
render_mode unshaded, blend_disabled;

// The debris' density, drawn once: since every grain keeps its speed, the pattern in velocity never
// changes. SIDE slices across y, side by side; each holds x and z. Red, green, blue: the blue, purple and red
// parts, about 1 inside each; alpha: how open the gas is there (kn_debris.gdshader reads it).

#include "res://shaders/bodies/terrain_noise.gdshaderinc"

uniform float side = 128.0;
uniform vec2 tiles = vec2(16.0, 8.0);
uniform float bound = 0.55;

void fragment() {
	vec2 at = UV * tiles * side;
	vec2 tile = floor(at / side);
	vec2 q = (at - tile * side) / side;
	float slice = tile.y * tiles.x + tile.x;
	vec3 p = (vec3(q.x, (slice + 0.5) / side, q.y) * 2.0 - 1.0) * bound;
	float r = length(p);
	vec3 u = p / max(r, 1e-4);
	float up = abs(u.y);
	// Rayleigh–Taylor fingers: noise drawn out along the radius.
	float n = fbm(u * 5.0 + vec3(0.0, sign(u.y) * 7.0, r * 5.0), 5);
	float fine = fbm(u * 15.0 + vec3(3.0, 0.0, r * 14.0), 3);
	float reach = 0.70 + 0.50 * n + 0.34 * (fine - 0.5);
	float thin = clamp(1.35 - 1.1 * n - 0.75 * fine, 0.0, 1.0);
	float b = smoothstep(0.38, 0.78, up + 0.35 * (n - 0.5));
	float blue = b * (1.0 - smoothstep(0.55, 1.10, r / (0.325 * reach))) * smoothstep(0.02, 0.12, r);
	float belt = 1.0 - smoothstep(0.30, 0.72, up + 0.3 * (n - 0.5));
	float purple = mix(0.55, 1.0, belt) * (1.0 - smoothstep(0.55, 1.10, r / (0.215 * reach)));
	float lumps = smoothstep(0.42, 0.62, fbm(p * 26.0 + 11.0, 4));
	float red = belt * (0.35 + 1.1 * lumps) * (1.0 - smoothstep(0.55, 1.12, r / (0.26 * reach * mix(0.7, 1.0, belt))));
	COLOR = vec4(blue, purple, red, thin);
}

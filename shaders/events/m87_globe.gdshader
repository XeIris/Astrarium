shader_type canvas_item;

// The Earth as M87 sees it, from outside: north up and east on the right as on any globe, where a
// map of the sky has it on the left. The rows of `to_earth` carry the view's axes (east, north,
// towards M87) into Earth-fixed ones.

uniform sampler2D day_map : source_color, filter_linear_mipmap, repeat_enable;
uniform mat3 to_earth;
uniform vec3 sun;         // Earth-fixed
uniform float fill = 0.96;

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) / fill;
	float r2 = dot(p, p);
	float edge = fwidth(length(p));
	vec3 v = vec3(p.x, -p.y, sqrt(max(1.0 - r2, 0.0)));
	vec3 q = to_earth * v;
	vec2 uv = vec2(atan(q.y, q.x) / TAU + 0.5, 0.5 - asin(clamp(q.z, -1.0, 1.0)) / PI);
	// The seam behind the date line would pick the smallest mip.
	vec3 c = textureLod(day_map, uv, 0.0).rgb;
	float lit = smoothstep(-0.12, 0.2, dot(q, sun));
	vec3 col = c * mix(vec3(0.16, 0.19, 0.27), vec3(1.05), lit);
	float rim = pow(1.0 - v.z, 3.0);
	col = mix(col, vec3(0.35, 0.55, 0.85) * (0.25 + 0.75 * lit), rim * 0.55);
	float a = 1.0 - smoothstep(1.0 - edge, 1.0 + edge, sqrt(r2));
	float halo = exp(-max(sqrt(r2) - 1.0, 0.0) * 45.0) * 0.35;
	COLOR = vec4(mix(vec3(0.35, 0.55, 0.85), col, a), max(a, halo));
}

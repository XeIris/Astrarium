shader_type spatial;
// A pane that shows what it mirrors: the reflection is laid over the view whole, not faded with the glass.
render_mode blend_premul_alpha, cull_disabled, depth_draw_never;
uniform vec3 tint : source_color = vec3(.1);
// How much of the view it takes, and how much of that comes back as haze.
uniform float veil = .10;
uniform float haze = .06;
uniform float gloss = .03;

void fragment(){
	ALBEDO = tint*haze;
	ALPHA = veil;
	ROUGHNESS = gloss;
	SPECULAR = .62;
}

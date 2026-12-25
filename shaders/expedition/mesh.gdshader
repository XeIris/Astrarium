shader_type spatial;
render_mode cull_disabled;
// Netting: knotted cord in diamonds four centimetres across, open between them.
uniform sampler2D skin : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weave : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 1.;
uniform vec3 tint : source_color = vec3(.2,.3,.27);

void fragment(){
	vec2 q = vec2(UV.x+UV.y,UV.x-UV.y)/.056, w = fwidth(q);
	vec2 d = abs(fract(q)-.5);
	float cord = max(smoothstep(.40-w.x,.42,d.x),smoothstep(.40-w.y,.42,d.y));
	// Far off the cords are finer than a pixel, and the net is a veil.
	ALPHA = mix(cord,.34,smoothstep(.4,1.2,max(w.x,w.y)));
	ALBEDO = tint*texture(skin,UV*9.).rgb*2.;
	ROUGHNESS = .95;
}

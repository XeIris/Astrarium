shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled, shadows_disabled;
// Stars and the figures between them on the planetarium's dome. COLOR is a point's light; a card's UV runs from
// -1 to 1 about its middle, and a line has none. `rim` is the height of the dome's foot, under which nothing is thrown.
uniform float rim = 0.;
uniform float gain = 1.;
varying vec3 at;

void vertex(){
	at = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment(){
	float r = length(UV);
	float disc = r>0. ? exp(-6.*r*r)*(1.-smoothstep(.8,1.,r)) : 1.;
	ALBEDO = COLOR.rgb*disc*gain*smoothstep(rim+.05,rim+.9,at.y);
}

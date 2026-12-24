shader_type spatial;
// One sign of the station's sheet of lettering (model_sources/campus/station_signs.py), read the right
// way round from either side of its model.
uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic;
// Where on the model, left, bottom, width and height in metres; and where on the sheet, in its pixels.
uniform vec4 on = vec4(0.,0.,1.,1.);
uniform vec4 cut = vec4(0.,0.,1.,1.);
uniform float gloss = .34;
// A screen gives its own light.
uniform float glow = 0.;
varying vec2 q;

void vertex(){
	q = (VERTEX.xy-on.xy)/on.zw;
	q = vec2(NORMAL.z<0. ? 1.-q.x : q.x,1.-q.y);
}

void fragment(){
	vec3 c = texture(sheet,(cut.xy+clamp(q,vec2(0.),vec2(1.))*cut.zw)/vec2(textureSize(sheet,0))).rgb;
	ALBEDO = c*(1.-min(glow,1.)*.8);
	EMISSION = c*glow;
	ROUGHNESS = gloss;
}

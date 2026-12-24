shader_type spatial;
// What is printed, or shown on a screen: a picture drawn by model_sources/campus/room.py, in its own colours.
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// Metres the picture is across. A mesh whose UVs only run from 0 to 1 names its part of the picture in `cell`.
uniform float across = 2.;
uniform vec4 cell = vec4(0.);
// How brightly a screen shows it. 0 is paper.
uniform float lit = 0.;
uniform float gloss = .8;
uniform float spec = .5;

void fragment(){
	vec3 c = texture(skin,cell.z>0. ? cell.xy+UV*cell.zw : UV/across).rgb;
	ALBEDO = lit>0. ? vec3(.012) : c;
	EMISSION = (c+.004)*lit;
	ROUGHNESS = gloss;
	SPECULAR = spec;
	AO = COLOR.r;
	AO_LIGHT_AFFECT = .35;
}

shader_type spatial;
#include "rain.gdshaderinc"
// Paint on paving, worn through where feet and tyres go, in the place's metres.
uniform vec3 tint : source_color = vec3(.8);
uniform float wear = .3;
uniform float gloss = .62;
// Under 1 it is a stain and not a coat.
uniform float cover = 1.;
varying vec2 q;

float cell(vec2 p){
	vec3 a = fract(p.xyx*vec3(.1031,.103,.0973));
	a += dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}

float mist(vec2 p){
	vec2 i = floor(p), f = fract(p);
	f = f*f*(3.-2.*f);
	return mix(mix(cell(i),cell(i+vec2(1.,0.)),f.x),mix(cell(i+vec2(0.,1.)),cell(i+1.),f.x),f.y);
}

void vertex(){
	q = VERTEX.xz;
}

void fragment(){
	float px = length(fwidth(q));
	float broad = mist(q*.8)*.6+mist(q*2.9)*.4;
	float fine = mix(mist(q*55.)*.6+mist(q*140.)*.4,.5,smoothstep(.006,.025,px));
	// What is left of it, down to the stones that stand proud.
	float left = smoothstep(-.10,.10,broad*.55+fine*.45+.22-wear);
	ALPHA = mix(.25*cover,.94,left)*cover;
	ALBEDO = tint*(.86+.20*broad);
	ROUGHNESS = gloss+.2*(1.-left);
	SPECULAR = .4;
	if(crescent_rain.x+crescent_rain.w>.001){
		float open = under_sky((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz);
		ALBEDO *= 1.-.25*crescent_rain.x*open;
		ROUGHNESS = mix(ROUGHNESS,.34,crescent_rain.x*open*.85);
		ALPHA *= 1.-crescent_rain.w*open;
	}
}

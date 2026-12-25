shader_type spatial;
// The clipped face of a hedge (green_hedge), in the place's metres. Its sprigs are cards (Garden.fringes).
uniform sampler2D skin : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weave : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(.36,.45,.24);
uniform vec3 wood : source_color = vec3(.25,.19,.14);
// Height of the ground at its foot, m.
uniform float level = .396;
#include "rain.gdshaderinc"
varying vec3 p;
varying vec3 up;

float cell(vec2 q){
	vec3 a = fract(q.xyx*vec3(.1031,.103,.0973));
	a += dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}

void vertex(){
	p = VERTEX;
	up = NORMAL;
}

void fragment(){
	vec3 ax = abs(up);
	vec3 t = ax.y>.6 || ax.z>ax.x ? vec3(1.,0.,0.) : vec3(0.,0.,1.);
	vec3 b = ax.y>.6 ? vec3(0.,0.,1.) : vec3(0.,1.,0.);
	vec2 q = vec2(dot(p,t),dot(p,b));
	float slow = texture(weave,q*.11).b*.6+texture(skin,q*.037+.4).a*.8;
	vec4 c = texture(skin,q/.7);
	vec3 n = texture(weave,q/.7).rgb;
	vec3 lit = tint*c.rgb*2.*(.72+.44*slow);
	// Shears leave the outside pale and dense, with hollows where it has thinned.
	float hollow = smoothstep(.52,.28,slow)*.5;
	lit *= 1.-hollow;
	// Bare stems near the ground, where no light gets in.
	float foot = p.y-level;
	float open = ax.y>.6 ? 1. : smoothstep(.04,.30,foot+.22*(c.a-.5)+.10*(slow-.6));
	float s = q.x*17.;
	float stem = smoothstep(.34,.18,abs(fract(s)-.5-.25*(cell(vec2(floor(s),3.))-.5)+foot*.4*(cell(vec2(floor(s),7.))-.5)))*step(.35,cell(vec2(floor(s),1.)));
	ALBEDO = mix(mix(vec3(.010,.012,.008),wood*.55,stem),lit,open);
	vec3 bump = (t*(n.r*2.-1.)+b*(n.g*2.-1.))*1.1*open;
	vec3 normal = normalize(NORMAL+(VIEW_MATRIX*MODEL_MATRIX*vec4(bump,0.)).xyz), green = ALBEDO;
	float rough = .72;
	soak((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,mat3(MODEL_MATRIX)*up,1.,.45,VIEW_MATRIX,green,rough,normal);
	ALBEDO = green;
	NORMAL = normal;
	ROUGHNESS = rough;
	SPECULAR = .25*open;
	BACKLIGHT = lit*.35*open;
	AO = mix(.35,.76+.24*c.a,open)*(1.-.5*hollow);
	AO_LIGHT_AFFECT = .45;
}

shader_type spatial;
// The platform's terrazzo in the station's own metres: panels between brass strips, a dark border, and a
// joint under every arch where the slab is free to move.
#include "finish.gdshaderinc"
uniform vec2 dock = vec2(154.,212.);
uniform float half_ = 46.;
uniform float bay = 6.13333;
// From the track to the street: the outer edges, and how wide the border inside them is.
uniform vec3 field = vec3(2.42,11.9,.32);
uniform vec3 border : source_color = vec3(.3);
uniform vec3 brass : source_color = vec3(.5);
varying vec3 p;

float cell(vec2 q){
	vec3 a = fract(q.xyx*vec3(.1031,.103,.0973));
	a += dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}

// A line `wide` across at distance d, fading once it is thinner than a pixel.
float rule(float d, float wide, float px){
	return (1.-smoothstep(wide*.5,wide*.5+px,abs(d)))*min(1.,wide/px);
}

void vertex(){
	p = VERTEX;
	turn = NORMAL;
}

void fragment(){
	float u = p.z-dock.y+half_, w = dock.x-p.x;
	vec2 px = max(fwidth(vec2(u,w))*.8,vec2(.0004));
	float step_ = bay/3.;
	vec2 size = vec2(step_,(field.y-field.x-2.*field.z)*.25);
	vec2 at = vec2(u/size.x,(w-field.x-field.z)/size.y);
	vec2 id = vec2(floor(at.x),clamp(floor(at.y),-1.,4.));
	float rim = step(id.y,-.5)+step(3.5,id.y);
	vec2 near = (at-round(at))*size;
	float rail = at.y>-.5 && at.y<4.5 ? rule(near.y,.005,px.y) : 0.;
	float strip = max(rail,rule(near.x,.005,px.x));
	float arch = (u/bay-round(u/bay))*bay;
	float seal = rule(arch,.012,px.x), angle = max(rule(arch-.009,.005,px.x),rule(arch+.009,.005,px.x));
	float mine = cell(id+3.), other = cell(id+41.);
	vec2 uv = (other>.5 ? vec2(u,w) : vec2(w,-u))+vec2(mine,other)*9.;
	mat4 view = VIEW_MATRIX*MODEL_MATRIX;
	vec3 albedo, normal;
	float rough, slow;
	lay(uv,NORMAL,normalize((view*vec4(0.,0.,1.,0.)).xyz),normalize((view*vec4(-1.,0.,0.,0.)).xyz),vec4(1.,1.,mine,1.),albedo,rough,normal,slow);
	albedo = mix(albedo,albedo*border/max(tint,vec3(.01)),rim);
	// Feet polish the way along the platform and in from the street; grit stays along its edges.
	float walked = smoothstep(2.6,.8,abs(w-5.2))+.7*smoothstep(2.4,.6,abs(u-half_))*step(4.,w);
	rough += .06-.10*min(walked,1.)*(.7+slow);
	float dust = (1.-smoothstep(0.,.45,field.y-w))*.16+(1.-smoothstep(0.,.25,w-field.x))*.08;
	albedo *= 1.-dust*(.7+1.2*slow);
	rough += dust;
	float metal_ = max(strip*(1.-seal),angle);
	albedo = mix(mix(albedo,brass,metal_),vec3(.035),seal);
	ALBEDO = albedo;
	METALLIC = metal_;
	ROUGHNESS = clamp(mix(mix(rough,.34,metal_),.8,seal),.05,1.);
	SPECULAR = spec;
	NORMAL = normal;
	AO = COLOR.r;
}

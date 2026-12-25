shader_type spatial;
// A finish laid as slabs or boards in the place's own metres, so that one block's joints meet
// the next one's. `slab` is a slab's width and length; its grain runs along the longer.
#include "finish.gdshaderinc"
#include "rain.gdshaderinc"
uniform vec2 slab = vec2(1.2,1.2);
uniform float joint = .006;
// How far each course is set over from the last, in slabs.
uniform float bond = .5;
// The lip each slab turns down at its joint, m, and how far its face is out of true.
uniform float lip = .004;
uniform float heave = .004;
uniform vec3 fill : source_color = vec3(.25);
// The painted way across the apron to the shuttle, off when its width is zero.
uniform vec4 lane = vec4(0.);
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
	turn = NORMAL;
}

void fragment(){
	vec3 ax = abs(up);
	vec3 t = ax.y>.5 ? vec3(1.,0.,0.) : (ax.x>.5 ? vec3(0.,0.,1.) : vec3(1.,0.,0.));
	vec3 b = ax.y>.5 ? vec3(0.,0.,1.) : vec3(0.,1.,0.);
	vec2 q = vec2(dot(p,t),dot(p,b));
	vec2 at = q/slab;
	at.x += bond*mod(floor(at.y),2.);
	vec2 id = floor(at);
	vec2 in_ = fract(at)-.5;
	vec2 gap = (.5-abs(in_))*slab;
	vec2 aa = max(fwidth(q)*.8,vec2(.0005));
	// A joint thinner than a pixel fades to what it covers.
	vec2 line = (1.-smoothstep(vec2(joint),vec2(joint)+aa,gap))*min(vec2(1.),2.*joint/aa);
	float cut = max(line.x,line.y);
	float mine = cell(id), other = cell(id+37.);
	// Every slab is cut from another part of the tile, half of them turned about.
	vec2 uv = (slab.y>slab.x ? q.yx : q)*(other>.5 ? -1. : 1.)+vec2(mine,other)*9.;
	mat4 view = VIEW_MATRIX*MODEL_MATRIX;
	vec3 tv = normalize((view*vec4(slab.y>slab.x ? b : t,0.)).xyz);
	vec3 bv = normalize((view*vec4(slab.y>slab.x ? t : b,0.)).xyz);
	vec3 albedo, normal;
	float rough, slow;
	lay(uv,NORMAL,tv,bv,vec4(1.,1.,mine,1.),albedo,rough,normal,slow);
	vec3 tp = normalize((view*vec4(t,0.)).xyz), bp = normalize((view*vec4(b,0.)).xyz);
	vec2 edge = sign(in_)*(1.-smoothstep(vec2(joint),vec2(joint+lip),gap))*step(aa,vec2(lip*2.))*.45;
	vec2 tip = (vec2(mine,other)-.5)*heave;
	normal = normalize(normal+tp*(edge.x+tip.x)+bp*(edge.y+tip.y));
	albedo = mix(albedo,fill*(1.+slow),cut);
	rough = mix(rough,.92,cut);
	if(lane.w>0. && ax.y>.5){
		float along = step(lane.x,p.x)*step(p.x,lane.y);
		float across = abs(p.z-lane.z);
		float line_ = smoothstep(lane.w+.07,lane.w+.06,across)*smoothstep(lane.w-.07,lane.w-.06,across);
		float left = smoothstep(-.32,-.05,slow+.5*(rough-gloss))*.94;
		albedo = mix(albedo,vec3(.72,.22,.04)*(.9+.3*slow),line_*along*left*(1.-cut));
	}
	float worn = corner_()*bare.a;
	albedo = mix(albedo,bare.rgb,worn);
	if(crescent_rain.x+crescent_rain.w>.001){
		vec3 w = (INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
		soak(w,normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz),.5+2.4*slow+.10*(mine-.5)-.14*cut,smoothstep(.25,.80,gloss)*(1.-metal),VIEW_MATRIX,albedo,rough,normal);
	}
	ALBEDO = albedo;
	ROUGHNESS = clamp(rough,.03,1.);
	METALLIC = metal;
	SPECULAR = spec;
	NORMAL = normal;
	AO = COLOR.r*(1.-.6*cut);
	AO_LIGHT_AFFECT = .35;
}

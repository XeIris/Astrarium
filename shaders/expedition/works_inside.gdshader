shader_type spatial;
// A finish inside the assembly hall (works_hall.gdshaderinc). With `slab` it is laid as sheets or bays in the place's
// metres, as deck.gdshader does.
#include "finish.gdshaderinc"
#include "works_hall.gdshaderinc"
uniform vec2 slab = vec2(0.);
uniform float joint = .006;
uniform vec3 fill : source_color = vec3(.25);

float cell(vec2 q){
	vec3 a = fract(q.xyx*vec3(.1031,.103,.0973));
	a += dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}

void vertex(){
	turn = NORMAL;
	at_ = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment(){
	vec3 albedo, normal;
	float rough, slow, cut = 0.;
	vec4 c = COLOR;
	vec3 up = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	if(slab.x>0.){
		vec3 ax = abs(up);
		vec2 q = ax.y>.5 ? at_.xz : ax.x>.5 ? at_.zy : at_.xy;
		vec2 at = q/slab, gap = (.5-abs(fract(at)-.5))*slab;
		c.b = cell(floor(at));
		vec2 aa = max(fwidth(q)*.8,vec2(.0005));
		vec2 line = (1.-smoothstep(vec2(joint),vec2(joint)+aa,gap))*min(vec2(1.),2.*joint/aa);
		cut = max(line.x,line.y);
	}
	lay(UV,NORMAL,TANGENT,BINORMAL,c,albedo,rough,normal,slow);
	float worn = corner_()*bare.a;
	albedo = mix(mix(albedo,bare.rgb,worn),fill,cut);
	ALBEDO = albedo;
	ROUGHNESS = clamp(mix(rough,.9,cut),.03,1.);
	METALLIC = metal;
	SPECULAR = spec;
	NORMAL = normal;
	AO = COLOR.r*gloom(at_);
	AO_LIGHT_AFFECT = 0.;
	EMISSION = albedo*(1.-.6*metal)*lamps(at_,up)*COLOR.r;
}

#include "works_light.gdshaderinc"

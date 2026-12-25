shader_type spatial;
#include "res://shaders/expedition/finish.gdshaderinc"
#include "res://shaders/expedition/rain.gdshaderinc"
// The island road (sim/expedition/roads.gd). UV is metres along the road and across it from the middle:
// worn wheel tracks, a broken line down the middle and a line at each edge.
varying vec3 across;
varying float far;

void vertex(){
	turn = NORMAL;
	across = NORMAL;
	far = length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz);
}

void fragment(){
	vec3 albedo, normal;
	float rough, slow;
	vec3 n = normalize(NORMAL);
	lay(UV,n,normalize(TANGENT),normalize(BINORMAL),vec4(1.,1.,.5,1.),albedo,rough,normal,slow);
	albedo = vec3(.052,.053,.056)*albedo/max(tint,vec3(.001));
	float v = UV.y, px = max(fwidth(v),.004), pu = max(fwidth(UV.x),.01);
	// Two lanes of two tyres each, polished and a little darker.
	float track = exp(-pow((abs(abs(v)-1.85)-.78)/.24,2.));
	albedo *= 1.-.20*track;
	rough = mix(.90+.2*(rough-.6),.74,track*.6);
	float worn = smoothstep(-.35,.25,slow+.25*(texture(weave,UV*1.7).b-.5));
	float edge = 1.-smoothstep(.06,.06+px,abs(abs(v)-3.42));
	float dash = (1.-smoothstep(.06,.06+px,abs(v)))*smoothstep(-pu,pu,3.-mod(UV.x,9.));
	float paint = max(edge,dash)*(.55+.45*worn);
	albedo = mix(albedo,vec3(.52,.51,.47),paint);
	rough = mix(rough,.62,paint);
	normal = mix(normal,n,smoothstep(20.,60.,far));
	if(crescent_rain.x+crescent_rain.w>.001){
		vec3 w = (INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
		soak(w,normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz),.58+2.4*slow-.22*track,1.,VIEW_MATRIX,albedo,rough,normal);
	}
	ALBEDO = albedo;
	ROUGHNESS = clamp(rough,.03,1.);
	NORMAL = normal;
	SPECULAR = .4;
}

shader_type spatial;
// A finish under clear lacquer: the train's body, painted wood.
#define COAT
#include "finish.gdshaderinc"
#include "rain.gdshaderinc"
#ifdef COAT
uniform float coat = 1.;
uniform float coat_rough = .04;
#endif

void vertex(){
	turn = NORMAL;
}

void fragment(){
	vec3 albedo, normal;
	float rough, slow;
	lay(UV,NORMAL,TANGENT,BINORMAL,COLOR,albedo,rough,normal,slow);
	float worn = max(corner_(),1.-COLOR.g)*bare.a*smoothstep(-.12,.10,slow+.25*(rough-gloss));
	albedo = mix(albedo,bare.rgb,worn);
	rough = mix(rough,rubbed,worn);
	if(crescent_rain.x+crescent_rain.w>.001){
		vec3 w = (INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
		soak(w,normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz),.5+2.4*slow,smoothstep(.25,.80,gloss)*(1.-metal),VIEW_MATRIX,albedo,rough,normal);
	}
	ALBEDO = albedo;
	ROUGHNESS = clamp(rough,.03,1.);
	METALLIC = metal;
	SPECULAR = spec;
	NORMAL = normal;
	AO = COLOR.r;
	AO_LIGHT_AFFECT = .35;
#ifdef COAT
	CLEARCOAT = coat;
	CLEARCOAT_ROUGHNESS = coat_rough;
#endif
}

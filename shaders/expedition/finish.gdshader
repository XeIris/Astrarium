shader_type spatial;
#include "finish.gdshaderinc"
#include "rain.gdshaderinc"
#include "wind.gdshaderinc"
// A trunk bends with the leaves it carries.
uniform bool bends = false;
// What is inside a car keeps dry: the map of roofs knows only what stands still.
uniform bool dry = false;
#ifdef COAT
uniform float coat = 1.;
uniform float coat_rough = .04;
#endif

void vertex(){
	turn = NORMAL;
	if(bends){
		vec3 root = MODEL_MATRIX[3].xyz;
		VERTEX += inverse(mat3(MODEL_MATRIX))*lean(root,max((MODEL_MATRIX*vec4(VERTEX,1.)).y-root.y,0.));
	}
}

void fragment(){
	vec3 albedo, normal;
	float rough, slow;
	lay(UV,NORMAL,TANGENT,BINORMAL,COLOR,albedo,rough,normal,slow);
	float worn = max(corner_(),1.-COLOR.g)*bare.a*smoothstep(-.12,.10,slow+.25*(rough-gloss));
	albedo = mix(albedo,bare.rgb,worn);
	rough = mix(rough,rubbed,worn);
	if(!dry && crescent_rain.x+crescent_rain.w>.001){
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

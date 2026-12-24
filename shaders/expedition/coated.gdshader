shader_type spatial;
// A finish under clear lacquer: the train's body, painted wood.
#define COAT
#include "finish.gdshaderinc"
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
	ALBEDO = mix(albedo,bare.rgb,worn);
	ROUGHNESS = clamp(mix(rough,rubbed,worn),.03,1.);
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

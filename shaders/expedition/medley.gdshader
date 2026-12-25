shader_type spatial;
#include "finish.gdshaderinc"
#include "rain.gdshaderinc"
#include "wind.gdshaderinc"
// A finish that comes in several colours: `tint` and up to three more. Each thing that stands somewhere has one of
// them by where it stands or, with `pieces`, each piece of it has its own. What floats also rides the water: `ride`
// metres up and down about its model's origin, which is at the waterline, its bow along z. Drawn ashore it lies still.
uniform vec3 tint_b : source_color = vec3(.7);
uniform vec3 tint_c : source_color = vec3(.7);
uniform vec3 tint_d : source_color = vec3(.7);
uniform int hues = 1;
uniform bool pieces = false;
uniform float ride = 0.;
// How much longer a boat is than a dinghy, which is how much less it tips.
uniform float heft = 1.;
uniform float water = -5.2;
varying flat vec3 mine;

vec3 hue(float die){
	int k = int(die*float(hues)*.9999);
	return k==0 ? tint : k==1 ? tint_b : k==2 ? tint_c : tint_d;
}

void vertex(){
	vec3 at = MODEL_MATRIX[3].xyz;
	turn = NORMAL;
	// Which one is told by its place in decimetres, so that neighbours differ.
	mine = pieces ? vec3(1.) : hue(fract(sin(dot(floor(at.xz*2.+.5),vec2(12.9898,78.233)))*4375.85))/max(tint,vec3(.001));
	if(ride>0. && abs(at.y-water)<.3){
		// More of a sea runs in the harbour the harder it blows.
		float sway = ride*(.6+.055*length(crescent_air.xy));
		float t = TIME, k = at.x*.7+at.z*1.3;
		float roll = sway*(.55*sin(t*1.05+k)+.25*sin(t*1.9+k*2.1))/heft, pitch = sway*(.22*sin(t*.83+k*1.7)+.10*sin(t*1.6+k))/heft;
		vec3 v = VERTEX;
		v.xy += vec2(-v.y,v.x)*roll;
		v.yz += vec2(-v.z,v.y)*pitch;
		v.y += sway*(.6*sin(t*.9+k)+.3*sin(t*1.47+k*1.9));
		VERTEX = v;
	}
}

void fragment(){
	vec3 albedo, normal;
	float rough, slow;
	lay(UV,NORMAL,TANGENT,BINORMAL,COLOR,albedo,rough,normal,slow);
	albedo *= pieces ? hue(fract(COLOR.b*7.13))/max(tint,vec3(.001)) : mine;
	float worn = max(corner_(),1.-COLOR.g)*bare.a*smoothstep(-.12,.10,slow+.25*(rough-gloss));
	albedo = mix(albedo,bare.rgb,worn);
	rough = mix(rough,rubbed,worn);
	if(crescent_rain.x+crescent_rain.w>.001) soak((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz),.5+2.4*slow,smoothstep(.25,.80,gloss)*(1.-metal),VIEW_MATRIX,albedo,rough,normal);
	ALBEDO = albedo;
	ROUGHNESS = clamp(rough,.14,1.);
	METALLIC = metal;
	SPECULAR = spec;
	NORMAL = normal;
	AO = COLOR.r;
	AO_LIGHT_AFFECT = .35;
}

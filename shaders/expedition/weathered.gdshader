shader_type spatial;
// Concrete out of doors: rain has run down it, and in the sea there is a band of weed with salt above it.
#include "finish.gdshaderinc"
#include "rain.gdshaderinc"
uniform float streak = .4;
// 1 where each instance says how high the water stands on it, in its own metres (custom.x).
uniform float tide = 0.;
varying vec3 p;
varying vec3 up;
varying float water;

void vertex(){
	p = VERTEX;
	up = NORMAL;
	turn = NORMAL;
	water = INSTANCE_CUSTOM.x;
}

void fragment(){
	vec3 albedo, normal;
	float rough, slow;
	lay(UV,NORMAL,TANGENT,BINORMAL,COLOR,albedo,rough,normal,slow);
	float side = 1.-smoothstep(.35,.8,abs(up.y));
	float run = p.x*abs(up.z)+p.z*abs(up.x)+3.*p.x*abs(up.x);
	float a = texture(weave,vec2(run*.31,p.y*.021)).b, b = texture(weave,vec2(run*1.1+.4,p.y*.05)).b;
	float wet = smoothstep(.50,.62,a*.6+b*.4)*side*streak;
	albedo *= mix(vec3(1.),vec3(.52,.50,.45),wet);
	// What lies on a level top is dust and lichen.
	albedo *= mix(vec3(1.),vec3(.86,.85,.78),smoothstep(.6,.9,up.y)*.8);
	if(tide>0.){
		float h = p.y-water+.5*(a-.5)+.22*slow;
		float weed = 1.-smoothstep(.35,1.15,h);
		albedo = mix(albedo,vec3(.60,.59,.56),.45*smoothstep(.9,1.5,h)*(1.-smoothstep(1.7,3.2,h)));
		albedo = mix(albedo,mix(vec3(.018,.024,.014),vec3(.075,.085,.035),smoothstep(-.1,.9,h)),weed*.92);
		rough = mix(rough,.35,1.-smoothstep(.1,.7,h));
	}
	if(crescent_rain.x+crescent_rain.w>.001) soak((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz),.6+.4*slow,.8,VIEW_MATRIX,albedo,rough,normal);
	ALBEDO = albedo;
	ROUGHNESS = clamp(rough-.08*wet,.05,1.);
	SPECULAR = spec;
	NORMAL = normal;
	AO = COLOR.r;
	AO_LIGHT_AFFECT = .35;
}

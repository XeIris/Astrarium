shader_type spatial;
// Mown grass, in the place's metres: painted blades (green_turf), clover through it in patches.
#include "sward.gdshaderinc"
#include "rain.gdshaderinc"
uniform sampler2D skin : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D clover : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D clover_weave : filter_linear_mipmap_anisotropic, repeat_enable;
// The walks' gravel, some of which has been kicked out over the kerb.
uniform sampler2D stones : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 middle = vec2(0.);
varying vec2 q;
varying vec3 at;

void vertex(){
	q = VERTEX.xz+middle;
	at = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment(){
	vec3 to = CAMERA_POSITION_WORLD-at;
	float slow = texture(weave,q*.0131).b, mid = texture(weave,q.yx*.071+.3).b;
	vec3 spot = patches(slow,mid);
	// The tile and the tile turned, each where the other is not, so that neither is seen to repeat.
	vec2 u = q*1.25, v = vec2(q.x*.8-q.y*.6,q.x*.6+q.y*.8)*.97+.37;
	float which = smoothstep(.44,.56,texture(weave,q*.19+.6).b);
	vec4 a = mix(texture(skin,u),texture(skin,v),which);
	vec3 n = mix(texture(weave,u),texture(weave,v),which).rgb;
	if(spot.y>.01){
		a = mix(a,textureGrad(clover,u,dFdx(u),dFdy(u)),spot.y);
		n = mix(n,textureGrad(clover_weave,u,dFdx(u),dFdy(u)).rgb,spot.y);
	}
	float edge = beside(q);
	// Thin and trodden beside a walk.
	float bare = (1.-smoothstep(.0,.55,edge+.5*(mid-.5)))*smoothstep(.75,.35,a.a)*.75;
	vec3 c = grass(spot,mown(q),to)*a.rgb*2.;
	c = mix(c,vec3(.20,.155,.11)*(.6+.8*a.a),bare);
	if(edge<.7){
		vec4 g = textureGrad(stones,q,dFdx(q),dFdy(q));
		float lies = smoothstep(.50,.62,g.a-.8*max(edge-.10,0.)+.45*(mid-.5)-.16*a.a);
		c = mix(c,vec3(.30,.26,.215)*g.rgb*2.,lies);
	}
	// Seen level it is all lit tips; from above the shade between them shows.
	float level = 1.-clamp(normalize(to).y,0.,1.);
	c = max(c,0.)*mix(.86,1.10,level*level);
	NORMAL = normalize((VIEW_MATRIX*MODEL_MATRIX*vec4((n.r*2.-1.)*1.1,1.,(n.g*2.-1.)*-1.1,0.)).xyz);
	float rough = .84;
	if(crescent_rain.x+crescent_rain.w>.001){
		vec3 normal = NORMAL;
		soak(at,vec3(0.,1.,0.),.72+2.*(slow-.5)+.4*(a.a-.5),.45,VIEW_MATRIX,c,rough,normal);
		NORMAL = normal;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = .22;
	AO = .84+.16*a.a;
	AO_LIGHT_AFFECT = .3;
}

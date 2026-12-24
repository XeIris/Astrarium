shader_type spatial;
// Concrete that stands in the sea: weed up to where it is wet every day, a dark line above that, and rain's streaks.
#include "finish.gdshaderinc"
// Height of still water, in the mesh's own metres.
uniform float water = -5.2;
varying vec3 p;

void vertex(){
	turn = NORMAL;
	p = VERTEX;
}

void fragment(){
	vec3 albedo, normal;
	float rough, slow;
	// Laid by place, so that the boards it was cast against run level round every corner.
	vec3 side = abs(turn.x)>.5 ? vec3(0.,0.,1.) : vec3(1.,0.,0.);
	float along = dot(p,side);
	mat4 view = VIEW_MATRIX*MODEL_MATRIX;
	lay(vec2(along,p.y),NORMAL,normalize((view*vec4(side,0.)).xyz),normalize((view*vec4(0.,1.,0.,0.)).xyz),COLOR,albedo,rough,normal,slow);
	float ragged = texture(weave,vec2(along,p.y*.35)*.31).b-.5;
	float drip = texture(weave,vec2(along*1.9,p.y*.05)).b-.5;
	float high = p.y-water+1.1*ragged+.5*drip;
	float wet = 1.-smoothstep(1.2,2.1,high);
	float weed = 1.-smoothstep(.45,1.05,high);
	albedo *= mix(1.,.42,wet)*(1.-.5*smoothstep(.02,.16,drip)*smoothstep(-.2,-2.2,p.y));
	albedo = mix(albedo,vec3(.030,.038,.018)*(1.+2.*slow),weed*.88);
	ALBEDO = albedo;
	ROUGHNESS = clamp(mix(rough,.38,wet*(1.-.4*weed)),.03,1.);
	SPECULAR = spec;
	NORMAL = normal;
}

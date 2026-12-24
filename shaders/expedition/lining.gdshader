shader_type spatial;
// The planks under the vault, washed by the slot of light let into them. UV.y is metres along the arch.
// The lamp in the slot and the joint between two lengths of plank are drawn here, x = 0 being the middle
// of a bay, so that far ones fade and do not break up. The planks face the floor and not the sky, so what
// lights them besides the sun is `fill`, as in a room.
#include "finish.gdshaderinc"
uniform float slot = 7.5083;
uniform vec3 lamp : source_color = vec3(1.,.86,.66);
uniform float wash = .42;
uniform vec3 strip = vec3(1.9,1.62,1.25);
// Half the lamp's length and width, and half the slot's.
uniform vec3 lit = vec3(2.92,.042,.068);
uniform vec3 fill = vec3(.74,.68,.61);
varying float x;

void vertex(){
	turn = NORMAL;
	x = VERTEX.x;
}

void fragment(){
	vec3 albedo, normal;
	float rough, slow;
	lay(UV,NORMAL,TANGENT,BINORMAL,COLOR,albedo,rough,normal,slow);
	float d = abs(UV.y-slot);
	vec2 px = max(fwidth(vec2(x,UV.y)),vec2(.0004));
	float joint = (1.-smoothstep(.004,.004+px.x,abs(x)))*min(1.,.008/px.x);
	float slit = 1.-smoothstep(lit.z-px.y*.5,lit.z+px.y*.5,d);
	float lamp_ = (1.-smoothstep(lit.y-px.y*.5,lit.y+px.y*.5,d))*(1.-smoothstep(lit.x,lit.x+px.x,abs(x)));
	albedo *= 1.-.85*max(joint,slit);
	ALBEDO = albedo;
	ROUGHNESS = clamp(rough,.05,1.);
	SPECULAR = spec;
	NORMAL = normal;
	AO = 0.;
	AO_LIGHT_AFFECT = 0.;
	EMISSION = strip*lamp_+albedo*(fill*COLOR.r+lamp*wash*(.75*exp(-d*3.2)+.25*exp(-d*.7)));
}

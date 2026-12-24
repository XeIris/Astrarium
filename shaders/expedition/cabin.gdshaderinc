// A finish under the train's two ceiling strips. They run the length of the car, so what they lay on a
// surface has a closed form in its cross-section, which costs far less than an area light. Someone stands
// within a few metres of all of it, so it leaves out finish.gdshaderinc's slow change of tone.
#include "finish.gdshaderinc"
// The middle of the car's floor in the place's metres, and each strip across and up from it.
uniform vec3 middle = vec3(0.);
uniform vec2 strip = vec2(1.13,2.41);
uniform vec3 glow : source_color = vec3(1.,.95,.88);
uniform float power = .8;
#ifdef FILLED
// What the car's reflection probe would give a matte surface.
uniform vec3 fill : source_color = vec3(0.);
uniform float filled = 0.;
#endif
varying vec3 at;
varying vec3 way;

void vertex(){
	turn = NORMAL;
	at = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz-middle;
	way = mat3(MODEL_MATRIX)*NORMAL;
}

// A narrow Lambertian strip without ends, facing down: n across it, and the half of it n's z can see.
float under(vec2 to, vec3 n){
	float r = max(length(to),.12);
	to /= r;
	return max(to.y,0.)*(1.571*max(dot(n.xy,to),0.)+.5*abs(n.z))/r;
}

void fragment(){
	vec2 q = UV/tile;
	vec3 r = texture(weave,q).rgb;
	vec3 albedo = tint*(1.+vary*(2.*COLOR.b-1.));
	if(depth>0.) albedo *= max(mix(vec3(1.),texture(skin,q).rgb*2.,depth),0.);
	vec2 k = (r.xy*2.-1.)*relief;
	vec3 normal = normalize(NORMAL+TANGENT*k.x+BINORMAL*k.y);
	float worn = corner_()*bare.a;
	ALBEDO = mix(albedo,bare.rgb,worn);
	ROUGHNESS = clamp(mix(gloss+swing*(r.b-.5),rubbed,worn),.03,1.);
	METALLIC = metal;
	SPECULAR = spec;
	vec3 n = normalize(normalize(way)+mat3(INV_VIEW_MATRIX)*(normal-NORMAL));
	NORMAL = normal;
	AO = COLOR.r;
	AO_LIGHT_AFFECT = .35;
	float e = under(strip-at.xy,n)+under(vec2(-strip.x,strip.y)-at.xy,n);
	// What the floor and seats send back up.
	e += .22*(.5-.5*n.y);
	vec3 light = glow*power*e;
#ifdef FILLED
	light += fill*filled;
#endif
	EMISSION = ALBEDO*(1.-metal)*light*COLOR.r;
}

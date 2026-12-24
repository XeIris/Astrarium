shader_type spatial;
// Coastal rock and turf by slope and height, in the place's metres.
uniform float shore = -5.2;
varying vec3 p;
varying vec3 up;

float cell(vec2 q){
	vec3 a = fract(q.xyx*vec3(.1031,.103,.0973));
	a += dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}

float mist(vec2 q){
	vec2 i = floor(q), f = fract(q);
	f = f*f*(3.-2.*f);
	return mix(mix(cell(i),cell(i+vec2(1.,0.)),f.x),mix(cell(i+vec2(0.,1.)),cell(i+1.),f.x),f.y);
}

void vertex(){
	p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	up = normalize(mat3(MODEL_MATRIX)*NORMAL);
}

void fragment(){
	float far = length(CAMERA_POSITION_WORLD-p);
	vec2 q = p.xz;
	float broad = mist(q*.09)*.6+mist(q*.31)*.4;
	// Detail goes once it is finer than a pixel.
	float fine = mix(.5,mist(q*1.9)*.55+mist(q*5.7)*.45,exp(-far*.011));
	float bed = mist(vec2(p.y*1.35+broad*3.,(p.x+p.z)*.05));
	vec3 rock = mix(vec3(.115,.095,.105),vec3(.30,.245,.225),.55*bed+.45*fine);
	vec3 turf = mix(vec3(.050,.085,.035),vec3(.19,.205,.075),.5*broad+.5*fine);
	float grown = smoothstep(.60,.80,up.y+.22*(broad-.5)+.12*(fine-.5))*smoothstep(shore+1.2,shore+4.,p.y+2.*broad);
	vec3 c = mix(rock,turf,grown);
	c *= mix(.55,1.,smoothstep(shore,shore+1.6,p.y+.5*fine));
	ALBEDO = c;
	ROUGHNESS = .95;
	SPECULAR = .15;
}

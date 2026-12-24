shader_type spatial;
render_mode unshaded;
#include "res://shaders/expedition/dawn.gdshaderinc"
varying vec3 p;

void vertex(){
	p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

float swell(vec2 q){
	float t = TIME;
	float h = .5*sin(dot(q,vec2(.31,.12))+.8*t)+.32*sin(dot(q,vec2(-.18,.47))+1.05*t);
	h += .55*mist(q*.42+vec2(.31,.22)*t)+.30*mist(q*1.1-vec2(.4,.17)*t)+.14*mist(q*2.7+vec2(.3,.6)*t);
	return h;
}

void fragment(){
	vec3 eye = CAMERA_POSITION_WORLD-p;
	float far = length(eye);
	vec3 v = eye/far;
	float e = .12+far*.004;
	float h = swell(p.xz);
	vec2 slope = vec2(swell(p.xz+vec2(e,0.))-h,swell(p.xz+vec2(0.,e))-h)/e;
	// Waves smaller than a pixel only roughen the mirror.
	slope *= .26*exp(-far*.0042)+.030;
	vec3 n = normalize(vec3(-slope.x,1.,-slope.y));
	vec3 r = reflect(-v,n);
	r.y = abs(r.y)+.004;
	float fresnel = .03+.97*pow(1.-clamp(dot(v,n),0.,1.),5.);
	vec3 deep = mix(vec3(.012,.055,.105),vec3(.03,.16,.20),clamp(h*.6,0.,1.));
	vec3 water = mix(deep,dawn(normalize(r))*.86,fresnel);
	float glint = pow(max(dot(normalize(r),normalize(sun_dir)),0.),420.);
	water += vec3(6.,3.4,1.7)*glint;
	ALBEDO = mix(water,dawn(normalize(vec3(-v.x,.012,-v.z))),1.-exp(-far*.00055));
}

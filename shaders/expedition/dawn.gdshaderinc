// The dawn over the terrace in linear light. The sky draws it and the sea mirrors it.
uniform vec3 sun_dir = vec3(-.89,.25,-.38);

float cell(vec2 p){
	vec3 a = fract(p.xyx*vec3(.1031,.103,.0973));
	a += dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}

float mist(vec2 p){
	vec2 i = floor(p), f = fract(p);
	f = f*f*(3.-2.*f);
	return mix(mix(cell(i),cell(i+vec2(1.,0.)),f.x),mix(cell(i+vec2(0.,1.)),cell(i+1.),f.x),f.y);
}

float billow(vec2 p){
	return .54*mist(p)+.27*mist(p*2.13+3.1)+.13*mist(p*4.31+7.7)+.06*mist(p*8.9+1.3);
}

vec3 dawn(vec3 d){
	float h = max(d.y,0.);
	vec3 s = normalize(sun_dir);
	float near = .5+.5*dot(normalize(vec3(d.x,.001,d.z)),normalize(vec3(s.x,.001,s.z)));
	vec3 low = mix(vec3(.55,.40,.56),vec3(1.38,.66,.30),near*near);
	vec3 mid = mix(vec3(.23,.31,.58),vec3(.66,.50,.52),near*near);
	vec3 sky = mix(low,mid,smoothstep(0.,.20,h));
	sky = mix(sky,vec3(.075,.17,.43),smoothstep(.12,.72,h));
	float sun = clamp(dot(d,s),0.,1.);
	return sky+vec3(1.4,.72,.32)*(.42*pow(sun,9.)+1.1*pow(sun,160.));
}

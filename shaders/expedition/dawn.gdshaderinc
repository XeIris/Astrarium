// The sky over the island in linear light, without its clouds. The sky draws it and the sea mirrors it. With
// `mood` at zero it is the dawn the terrace was painted for; Skies turns it to any other hour and weather.
uniform vec3 sun_dir = vec3(-.89,.25,-.38);
// How far it has gone toward day, dusk, night, and a closed grey sky.
uniform vec4 mood = vec4(0.);
// How much light gets through that grey.
uniform float gloom = 1.;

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
	sky += vec3(1.4,.72,.32)*(.42*pow(sun,9.)+1.1*pow(sun,160.));
	if(mood==vec4(0.)) return sky;
	vec3 blue = mix(vec3(.56,.72,.90),vec3(.050,.170,.52),pow(h,.36));
	blue += vec3(1.,.88,.70)*(.20*pow(sun,10.)+.9*pow(sun,220.));
	sky = mix(sky,blue,mood.x);
	// The sun is under the edge of things: what is left is red low down and violet over it.
	vec3 ember = mix(vec3(.16,.13,.25),vec3(.95,.30,.12),near*near*near);
	ember = mix(ember,vec3(.13,.10,.22),smoothstep(0.,.22,h));
	ember = mix(ember,vec3(.036,.055,.140),smoothstep(.12,.75,h));
	sky = mix(sky,ember+vec3(1.1,.40,.14)*.5*pow(sun,14.),mood.y);
	vec3 dark = mix(vec3(.034,.050,.084),vec3(.0065,.0125,.034),pow(h,.35))+vec3(.10,.13,.18)*(.10*pow(sun,8.)+.5*pow(sun,300.));
	sky = mix(sky,dark,mood.z);
	// A closed sky is brightest overhead, and has no sun in it.
	vec3 lead = mix(mix(vec3(.50,.48,.52),vec3(.60,.65,.71),mood.x),vec3(.17,.17,.23),mood.y);
	lead = mix(lead,vec3(.115,.118,.135),mood.z)*(.62+.55*h)*gloom;
	return mix(sky,lead,mood.w);
}

shader_type sky;
#include "res://shaders/expedition/dawn.gdshaderinc"

void sky(){
	vec3 d = normalize(EYEDIR);
	vec3 sky = dawn(d);
	float h = max(d.y,0.);
	vec3 s = normalize(sun_dir);
	float sun = max(dot(d,s),0.);
	sky += vec3(9.,5.6,3.)*smoothstep(.99978,.99986,sun);
	// Stars hold out overhead, away from the light.
	vec2 at = d.xz/(1.+d.y)*210.;
	float star = step(.9965,cell(floor(at)))*smoothstep(.34,.05,length(fract(at)-.5));
	sky += star*smoothstep(.35,.85,h)*(1.-.8*sun)*.55;
	// A high thin deck and a low bank, both lit from the sun's side.
	vec2 p = d.xz/(h+.06);
	float high = billow(p*vec2(.62,1.9)+vec2(2.3,.4));
	float cover = smoothstep(.50,.78,high)*smoothstep(.03,.20,h)*(1.-smoothstep(.62,.95,h));
	vec3 lit = mix(vec3(.62,.44,.52),vec3(1.62,.92,.60),pow(.5+.5*dot(d,s),2.));
	sky = mix(sky,lit,cover*.80);
	float a = atan(d.z,d.x);
	float top = .035+.075*billow(vec2(a*5.,1.7))+.018*mist(vec2(a*31.,.4));
	float bank = smoothstep(top,top-.028,d.y)*smoothstep(-.01,.012,d.y);
	sky = mix(sky,mix(vec3(.34,.27,.45),vec3(1.18,.62,.42),smoothstep(.5,1.,.5+.5*dot(d,s))),bank*.72);
	COLOR = sky;
}

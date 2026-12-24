shader_type sky;
#include "res://shaders/expedition/dawn.gdshaderinc"
// The cloud decks (green_sky): how thick each is, and how the low sun lights it.
uniform sampler2D skin : filter_linear_mipmap, repeat_enable;
uniform sampler2D weave : filter_linear_mipmap, repeat_enable;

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
	// Two decks, the high one of fibres and the lower of small cells, each turned so that its light comes
	// from the sun's side. They thin out to the horizon, where a deck is seen through its own depth.
	vec2 p = d.xz/(h+.085);
	mat2 turn = mat2(vec2(-s.x,-s.z),vec2(s.z,-s.x));
	vec2 u = p*turn;
	float side = pow(.5+.5*dot(d,s),2.);
	vec3 shade = mix(vec3(.40,.34,.48),vec3(.86,.52,.42),side), lit = mix(vec3(.86,.60,.60),vec3(1.75,1.06,.68),side);
	vec2 u1 = u*vec2(.074,.092)+vec2(.23,.36), u2 = u.yx*vec2(.115,.098)+vec2(.62,.21);
	float low = smoothstep(.015,.15,h);
	float cirrus = texture(skin,u1).r, light1 = texture(weave,u1).r;
	float alto = texture(skin,u2).g*smoothstep(.34,.62,texture(skin,u*.021+.55).b), light2 = texture(weave,u2).g;
	sky = mix(sky,mix(shade,lit,clamp(light1*1.15,0.,1.)),clamp(cirrus*1.25,0.,1.)*low*.82);
	sky = mix(sky,mix(shade*.92,lit*1.04,light2),clamp(alto*1.35,0.,1.)*low*(1.-smoothstep(.75,.98,h))*.86);
	// A far bank along the horizon, two turns of the tile round it.
	float a = atan(d.z,d.x)*.31831;
	float top = .022+.070*textureLod(skin,vec2(a,.37),1.).b+.030*textureLod(skin,vec2(a*3.,.71),2.).b;
	float bank = smoothstep(top,top-.020,d.y)*smoothstep(-.01,.012,d.y);
	sky = mix(sky,mix(vec3(.34,.29,.45),vec3(1.18,.62,.42),smoothstep(.5,1.,.5+.5*dot(d,s))),bank*.66);
	// Below the horizon is the ground's light, which is what a wall in shade is lit by from under.
	COLOR = mix(sky,mix(vec3(.50,.44,.39),vec3(.62,.46,.34),side),smoothstep(-.06,-.34,d.y));
}

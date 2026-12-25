shader_type sky;
#include "res://shaders/expedition/dawn.gdshaderinc"
// The cloud decks (green_sky): how thick each is, and how the low sun lights it.
uniform sampler2D skin : filter_linear_mipmap, repeat_enable;
uniform sampler2D weave : filter_linear_mipmap, repeat_enable;
// How much of each deck there is, and how far they have drifted.
uniform float thick = 1.;
uniform vec2 drift = vec2(0.);

void sky(){
	vec3 d = normalize(EYEDIR);
	vec3 sky = dawn(d);
	float h = max(d.y,0.);
	vec3 s = normalize(sun_dir);
	float sun = max(dot(d,s),0.);
	float open = 1.-mood.w;
	sky += mix(vec3(9.,5.6,3.),vec3(1.5,1.6,1.7),mood.z)*smoothstep(.99978,.99986,sun)*open;
	// Stars hold out overhead, away from the light.
	vec2 at = d.xz/(1.+d.y)*210.;
	float star = step(mix(.9965,.9915,mood.z),cell(floor(at)))*smoothstep(.34,.05,length(fract(at)-.5));
	sky += star*mix(smoothstep(.35,.85,h)*(1.-.8*sun)*.55,smoothstep(.02,.30,h)*(.25+1.1*cell(floor(at)+5.)),mood.z)*open*(1.-mood.x);
	// Two decks, the high one of fibres and the lower of small cells, each turned so that its light comes
	// from the sun's side. They thin out to the horizon, where a deck is seen through its own depth.
	vec2 p = d.xz/(h+.085);
	mat2 turn = mat2(vec2(-s.x,-s.z),vec2(s.z,-s.x));
	vec2 u = p*turn;
	float side = pow(.5+.5*dot(d,s),2.);
	vec3 shade = mix(vec3(.40,.34,.48),vec3(.86,.52,.42),side), lit = mix(vec3(.86,.60,.60),vec3(1.75,1.06,.68),side);
	if(mood!=vec4(0.)){
		shade = mix(shade,mix(vec3(.50,.57,.68),vec3(.62,.67,.74),side),mood.x);
		lit = mix(lit,mix(vec3(1.02,1.05,1.08),vec3(1.45,1.40,1.30),side),mood.x);
		shade = mix(shade,mix(vec3(.10,.09,.16),vec3(.30,.13,.15),side),mood.y);
		lit = mix(lit,mix(vec3(.22,.14,.22),vec3(1.10,.40,.20),side),mood.y);
		shade = mix(shade,vec3(.010,.013,.021),mood.z);
		lit = mix(lit,vec3(.040,.050,.070)*(.6+side),mood.z);
	}
	vec2 u1 = u*vec2(.074,.092)+vec2(.23,.36)+drift, u2 = u.yx*vec2(.115,.098)+vec2(.62,.21)+drift.yx*1.7;
	float low = smoothstep(.015,.15,h);
	float cirrus = texture(skin,u1).r, light1 = texture(weave,u1).r;
	float alto = texture(skin,u2).g*smoothstep(.34-.4*max(thick-1.,0.),.62-.4*max(thick-1.,0.),texture(skin,u*.021+.55).b), light2 = texture(weave,u2).g;
	sky = mix(sky,mix(shade,lit,clamp(light1*1.15,0.,1.)),clamp(cirrus*1.25*thick,0.,1.)*low*.82*(1.-mood.w));
	sky = mix(sky,mix(shade*.92,lit*1.04,light2),clamp(alto*1.35*thick,0.,1.)*low*(1.-smoothstep(.75,.98,h))*.86*(1.-mood.w));
	if(mood.w>0.){
		// The underside of a closed deck: rolls of it, darker where it is thick.
		float roll = texture(skin,p*.045+drift*.6).b*.65+texture(skin,p.yx*.13-drift).g*.35;
		sky *= mix(1.,mix(1.16,.80,smoothstep(.25,.80,roll)),mood.w*low);
	}
	// A far bank along the horizon, two turns of the tile round it.
	float a = atan(d.z,d.x)*.31831;
	float top = .022+.070*textureLod(skin,vec2(a,.37),1.).b+.030*textureLod(skin,vec2(a*3.,.71),2.).b;
	float bank = smoothstep(top,top-.020,d.y)*smoothstep(-.01,.012,d.y);
	vec3 rim = mix(vec3(.34,.29,.45),vec3(1.18,.62,.42),smoothstep(.5,1.,.5+.5*dot(d,s)));
	rim = mix(mix(mix(rim,vec3(.72,.80,.90),mood.x),rim*vec3(.42,.32,.40),mood.y),vec3(.014,.019,.030),mood.z);
	sky = mix(sky,rim,bank*.66*(1.-mood.w));
	// Below the horizon is the ground's light, which is what a wall in shade is lit by from under.
	vec3 under = mix(vec3(.50,.44,.39),vec3(.62,.46,.34),side);
	under = mix(mix(mix(under,vec3(.50,.50,.45),mood.x),vec3(.11,.09,.11),mood.y),vec3(.008,.010,.013),mood.z);
	under = mix(under,under*.72*gloom,mood.w);
	COLOR = mix(sky,under,smoothstep(-.06,-.34,d.y));
}

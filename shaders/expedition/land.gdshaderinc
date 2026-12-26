// Coastal ground in the place's metres: grass where it is gentle, bedded rock where it is steep,
// shingle along the water, wet as high as the waves reach.
uniform sampler2D skin : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weave : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sward : filter_linear_mipmap_anisotropic, repeat_enable;
// The turf's slope, with slow noise in blue.
uniform sampler2D sward_weave : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shingle : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float shore = -5.2;
#include "res://shaders/expedition/rain.gdshaderinc"
#ifdef COUNTRY
#include "res://shaders/expedition/town.gdshaderinc"
#endif
// How far off the trees standing on it have given way to their tone.
#ifndef WOODS_FROM
#define WOODS_FROM 260.
#define WOODS_FULL 900.
#endif
varying vec3 p;
varying vec3 at;
varying vec3 up;

void fragment(){
	float far = length(CAMERA_POSITION_WORLD-at);
	vec3 n = normalize(up);
	vec2 q = p.xz;
	float broad = texture(sward_weave,q*.0047).b, mid = texture(sward_weave,q.yx*.029+.2).b, small = texture(sward_weave,q*.16+.5).b;
	// From where a whole hill is in view, its tiles would show as rows.
	float off = smoothstep(250.,1000.,far);
	vec2 slant = vec2(q.x*.8+q.y*.6,q.y*.8-q.x*.6);
	mid = mix(mid,.5*(texture(sward_weave,slant*.0071+.37).b+texture(sward_weave,slant.yx*.0017+.1).b),off);
	small = mix(small,.5+.6*(texture(sward_weave,slant*.0123).b-.5),off);
	float high = p.y-shore;
	float rough = (mid-.5)*.8+(small-.5)*.5;
	float grown = smoothstep(.66,.80,n.y+.16*rough)*smoothstep(1.3,2.9,high+2.2*rough);
	// Nothing finer than a pixel is worth looking up: far off, meadow, heath and woods are tones.
	vec3 meadow = mix(vec3(.084,.126,.046),vec3(.225,.21,.105),smoothstep(.36,.64,broad*.55+mid*.45));
	meadow = mix(meadow,vec3(.050,.068,.032),smoothstep(.53,.66,small*.45+mid*.55)*.75);
#ifdef COUNTRY
	meadow = mix(meadow,vec3(.235,.205,.100),(cover.g-.35)*.7);
	grown *= 1.-.92*smoothstep(.35,.75,cover.b+.35*rough);
	// A sandy shore, with grass in tufts at the back of it.
	float sandy = smoothstep(.20,.42,surf_)*smoothstep(5.2,3.6,high+1.5*rough)*smoothstep(.80,.93,n.y);
	grown = min(grown,1.-sandy*smoothstep(4.6,3.2,high+3.*(small-.5)+1.6*rough));
#endif
	vec3 bump = vec3(0.);
	float open = 1.;
	vec2 dx = dFdx(q), dy = dFdy(q);
	if(grown>.01 && far<260.){
		float near = exp(-far*.012);
		vec4 blades = textureGrad(sward,q*.62,dx*.62,dy*.62);
		vec3 k = textureGrad(sward_weave,q*.62,dx*.62,dy*.62).rgb;
		// Tussocks, a pace or two across.
		float clump = textureGrad(sward_weave,q.yx*.47+.3,dx.yx*.47,dy.yx*.47).b;
		meadow *= mix(vec3(1.),blades.rgb*2.,near)*mix(1.,.62+.76*clump,sqrt(near));
		bump = vec3(k.r-.5,0.,.5-k.g)*2.2*near*grown;
		open = mix(1.,.65+.35*clump,grown*near);
	}
	vec3 c = meadow;
	float gloss = .92;
	if(grown<.99){
		// A face is seen square on, whichever way it looks; the beds stay level round the corner, but for a slow sway. With
		// anything finer in it a bank's beds would rise and fall faster than the bank does, and fold: from far off that
		// breaks up the rows of a mountainside, and near by it smears.
		float sway = 1.6*(textureLod(sward_weave,q.yx*.029+.2,6.).b-.5)+3.*(textureLod(sward_weave,q*.0047,5.).b-.5);
		sway = mix(sway,1.6*(mid-.5),smoothstep(35.,110.,far));
		bool east = abs(n.x)>abs(n.z)+.35*(small-.5);
		bool lying = n.y>.82;
		vec3 t = lying || !east ? vec3(1.,0.,0.) : vec3(0.,0.,1.), b = lying ? vec3(0.,0.,1.) : vec3(0.,-1.,0.);
		vec2 u = lying ? p.xz : vec2(east ? p.z : p.x,-p.y+sway), ux, uy;
		ux = lying ? dx : vec2(east ? dx.y : dx.x,-dFdx(p.y));
		uy = lying ? dy : vec2(east ? dy.y : dy.x,-dFdy(p.y));
		vec4 bed = textureGrad(skin,u*.23,ux*.23,uy*.23), mass = textureGrad(skin,u*vec2(.031,.064)+.4,ux*vec2(.031,.064),uy*vec2(.031,.064));
		vec3 k = textureGrad(weave,u*.23,ux*.23,uy*.23).rgb-.5, m = textureGrad(weave,u*vec2(.031,.064)+.4,ux*vec2(.031,.064),uy*vec2(.031,.064)).rgb-.5;
		float away = smoothstep(80.,420.,far);
		if(away>0.){
			// The same stone at the scale of the hill, twice over at an angle, in place of rows of beds.
			vec2 w = slant*vec2(.0051,.0033), e = u.yx*vec2(.0019,.0027)+.3;
			mass = mix(mass,.5*(texture(skin,w)+texture(skin,e)),away);
			m = mix(m,texture(weave,w).rgb+texture(weave,e).rgb-1.,away);
			bed = mix(bed,vec4(.5,.5,.5,.55),away*.8);
			k *= 1.-away;
		}
		vec3 rock = mix(vec3(.205,.194,.158),vec3(.178,.176,.172),smoothstep(250.,1100.,high))*bed.rgb*2.*mix(vec3(1.),mass.rgb*2.,.8)*(.84+.32*broad);
		// Moss and salt-burnt grass hold on along the ledges.
		rock = mix(rock,meadow*.9,smoothstep(.50,.66,mass.a+.22*(n.y-.5)+.3*(small-.5))*smoothstep(2.,5.,high)*.75);
		float beach = smoothstep(.70,.86,n.y+.30*rough)*smoothstep(3.6,1.8,high+1.6*rough);
#ifdef COUNTRY
		beach = max(beach,sandy);
#endif
		if(beach>.01){
			vec4 stones = textureGrad(shingle,q*.21,dx*.21,dy*.21);
			rock = mix(rock,vec3(.27,.245,.215)*stones.rgb*2.*(.62+.76*stones.a),beach);
			open = mix(open,.6+.4*stones.a,beach*(1.-grown));
#ifdef COUNTRY
			vec3 sand = mix(vec3(.43,.335,.205),vec3(.36,.275,.17),mid)*(.90+.20*small);
			rock = mix(rock,sand,sandy);
			open = mix(open,1.,sandy);
#endif
		}
#ifdef COUNTRY
		bump *= 1.-sandy;
#endif
		bump += (t*(k.r*1.5+m.r*1.3)-b*(k.g*1.5+m.g*1.3))*(1.-grown)*mix(1.,.45,beach)
#ifdef COUNTRY
			*(1.-.92*sandy)
#endif
		;
		open *= mix(.62+.76*(bed.a-.18),1.,grown);
		c = mix(rock,meadow,grown);
	}
	// Woods, which is all that shows of the ground from the train.
#ifdef COUNTRY
	float woods = cover.r;
#else
	float woods = smoothstep(.50,.62,texture(sward_weave,q*.00171+.3).b*.65+broad*.35);
#endif
	c = mix(c,vec3(.030,.050,.022)*(.7+.6*small),grown*woods*smoothstep(WOODS_FROM,WOODS_FULL,far)*.9);
	vec3 lamps = vec3(0.);
#ifdef COUNTRY
	vec4 street = town(vec2(p.x,-p.z),n,mid,small,c,gloss,bump);
	lamps = street.rgb;
	grown *= street.a;
	open = mix(1.,open,street.a);
#endif
	// The swell runs up a little way and drains back, leaving its foam at the top of the reach.
	float reach = .20+.16*sin(TIME*.55+broad*30.+q.x*.05)+.35*(small-.5);
#ifdef COUNTRY
	reach = mix(reach,.15+.55*surf_+.12*(broad-.5),sandy);
#endif
	float wet = smoothstep(reach+.95,reach+.10,high);
	c *= mix(1.,.42,wet);
	gloss = mix(gloss,.50,wet);
	float foam = smoothstep(reach-.34,reach-.04,high)*smoothstep(reach+.05,reach-.02,high)*smoothstep(.35,.60,small*.6+.55*open);
#ifdef COUNTRY
	// There the sea brings its own.
	foam *= 1.-min(surf_*3.,1.);
#endif
	c = mix(c,vec3(.62,.60,.58),foam*.85);
	vec3 normal = normalize(NORMAL+(VIEW_MATRIX*MODEL_MATRIX*vec4(bump,0.)).xyz);
	soak(at,n,.70+1.6*(mid-.5),.55*(1.-wet),VIEW_MATRIX,c,gloss,normal);
	ALBEDO = c;
	NORMAL = normal;
	ROUGHNESS = gloss;
	SPECULAR = mix(.24-.14*grown,.5,wet);
	EMISSION = lamps;
	AO = clamp(open,.25,1.);
	AO_LIGHT_AFFECT = .35;
}

// What the towns' buildings are made of from near by (model_sources/campus/town_kit.py): sixteen tiles in one array, rooms
// behind the glass, and lettering. The tables are in the order of LAYERS in model_sources/campus/town.py.
uniform sampler2DArray town_tiles : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray town_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray town_rooms : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D town_signs : filter_linear_mipmap_anisotropic, repeat_disable;

const int NEAR = 128, ROOM = 192, SIGN = 193, PANE = 194, SKIN = 195;
// Metres across a tile, how rough it is, how much of its colour shows, how deep its relief is, and how much it drinks when it rains.
const float TILE[16] = {2.2,2.7,2.4,2.6,2.1,2.4,1.6,1.2,2.4,1.1,.8,1.6,.8,1.2,1.4,.9};
const float ROUGH[16] = {.88,.90,.82,.92,.80,.62,.66,.38,.84,.40,.30,.82,.20,.30,.95,.72};
const float SHOWS[16] = {1.2,.95,1.1,1.,.95,1.,1.05,1.1,1.1,1.,1.,1.,1.,1.1,.8,.9};
const float DEEP[16] = {.9,1.,1.,1.1,1.,1.,.9,.8,1.,.7,.6,1.1,.9,.3,.8,1.};
const float DRINK[16] = {.7,.8,.7,.7,.7,.35,.6,.1,.7,.05,.02,.5,.05,.15,.6,.3};
// The colours of doors, shutters and shop fronts, and those of what is painted pale.
const vec3 ACCENTS[10] = {vec3(.030,.110,.080),vec3(.028,.060,.135),vec3(.210,.034,.028),vec3(.045,.170,.180),vec3(.040,.043,.047),vec3(.330,.165,.040),vec3(.170,.230,.180),vec3(.170,.082,.044),vec3(.120,.160,.210),vec3(.340,.085,.040)};
const vec3 TRIMS[4] = {vec3(.70,.68,.62),vec3(.74,.73,.70),vec3(.60,.57,.48),vec3(.045,.050,.054)};
// What a house of each paint is built of, a tile of the array.
const int BUILT[26] = {0,0,0,0,0,0,0,0, 1,1,0,1,2,3,0,0, 0,0,1,0, 8,2,13,2, 2,2};
// Rooms: which pictures a kind of window looks into, from and how many, and how deep they are, m.
const ivec2 LOOKS[9] = {ivec2(8,4),ivec2(0,8),ivec2(12,2),ivec2(14,1),ivec2(15,1),ivec2(14,1),ivec2(12,1),ivec2(1,1),ivec2(2,1)};
const float INWARD[9] = {4.2,6.,7.,7.,7.,3.,7.,6.5,6.};

int trade_of(float seed){ return int(fract(seed*61.7)*7.999); }

// What is seen of a room `size` metres wide and high and `deep` deep through the point `f` of its front (0 to 1) along `d`, in metres
// along the wall, up it and in. The picture was taken from as far before the front as the room is deep.
vec3 look_in(int which, vec2 f, vec2 size, float deep, vec3 d, float px){
	vec2 p = f*2.-1.;
	vec3 v = vec3(d.xy/(size*.5),max(d.z,.02)/deep);
	vec2 k = (sign(v.xy)-p)/(v.xy+vec2(1e-5)*sign(v.xy)+step(abs(v.xy),vec2(0.))*1e-5);
	float t = min(min(abs(k.x),abs(k.y)),1./v.z);
	vec3 hit = vec3(p,0.)+v*t;
	vec2 at_ = clamp(hit.xy/(1.+clamp(hit.z,0.,1.))*.5+.5,0.,1.);
	return textureLod(town_rooms,vec3(at_.x,1.-at_.y,float(which)),log2(max(px*700.,1.))).rgb;
}

// A window: the room, the curtains or the blind, and whether anybody is in. `q` counts bays and floors, `u` is across the window, and
// `own` is the same number as the plain model's window has. Returns the glass's albedo; `glow` is what shines out.
vec3 window(vec2 q, vec2 u, vec2 size, int kind, float own, float seed, vec3 d, vec3 lit, float late, float share, float lamps, out vec3 glow, out float dull){
	vec2 f = fract(q);
	float px = max(length(dFdx(q)),length(dFdy(q)));
	ivec2 look = LOOKS[kind];
	int which = look.x+(kind==1 ? trade_of(seed) : int(fract(own*57.3+seed)*float(look.y)*.9999));
	bool turned = kind!=1 && fract(own*23.7)>.5;
	if(turned){ f.x = 1.-f.x; d.x = -d.x; }
	vec3 room = look_in(which,f,size,INWARD[kind],d,px);
	if(kind==5) room = vec3(.30,.32,.31)*(.8+.4*u.y);
	if(kind==6) room *= .35;
	// Cloth: a blind half down where the plain model has one, else curtains drawn back, or a net.
	float cloth = 0., way = fract(own*7.31);
	vec3 weave = mix(vec3(.62,.58,.50),mix(vec3(.45,.20,.14),vec3(.16,.25,.28),step(.5,fract(own*91.))),step(.6,fract(own*41.)));
	if(kind==0){
		float fold = .72+.28*sin(u.x*62.+own*9.);
		if(own>.62){
			cloth = step(1.-.5*fract(own*13.),u.y);
			fold = .90+.10*step(.5,fract(u.y*13.));
			weave = vec3(.62,.59,.52);
		}
		else if(way<.55) cloth = step(.5-.5*abs(u.x*2.-1.),.13+.05*fract(own*5.)+.02*u.y);
		else if(way<.75){ cloth = .55; weave = vec3(.66,.65,.61); }
		cloth *= 1.-smoothstep(.25,.7,px*.5)*.6;
		weave *= fold;
	}
	else if(kind==2){
		// Office blinds, some way down, all at one height on a floor.
		cloth = step(1.-.45*step(.6,late)*late,u.y)*.85;
		weave = vec3(.52,.52,.49)*(.75+.25*step(.35,fract(u.y*26.)));
	}
	// A shop and a lobby have their lights on by day too.
	bool open_ = kind==1 || kind==3 || kind>=7;
	float on = late<share || kind==3 || kind>=7 ? lamps : 0.;
	if(open_) on = max(on,.30*(1.-lamps));
	glow = mix(room*lit*2.1,weave*lit*(.55+.5*room.g),cloth)*on;
	dull = cloth;
	return mix(room*.34,weave*.8,cloth);
}

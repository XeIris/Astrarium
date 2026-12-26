shader_type spatial;
// FADING is for a tile that goes over from boxes to buildings or back (TownView): `gone_over` is how far it has, and under 0 for what comes.
// Everything a town is built of (sim/expedition/town_kit.gd): flat walls, whose windows, doors and courses are worked
// out here from metres along the wall and metres over the ground, so that they cost no geometry and go over into their
// own mean before they are finer than a pixel. COLOR.a is the class of the surface, and the instance says which style
// the building is, which paint it has, its own number, and how high its ridge is where it is only a box.
global uniform vec4 crescent_town; // how far the lamps are up, and the share of windows lit in homes and at work
#include "res://shaders/expedition/rain.gdshaderinc"
#include "res://shaders/expedition/town_near.gdshaderinc"
varying vec3 at;
varying vec3 up;
varying vec2 uv;
varying flat vec4 who;
varying flat vec4 paint;
varying flat float wide;
// Along the wall, how open a point is and which piece of the building it belongs to: only the near models say.
varying vec3 side;
varying vec2 told;
// Where the ground is at its door.
varying flat float foot_;

const int PLAIN = 0, PAINT = 1, TERRACE = 2, SHUTTERS = 3, FLATS = 4, CURTAIN = 5, RIBBON = 6, TIMBER = 7, SHOP = 8, ROOF = 9, GRAVEL = 10, COLLEGE = 11,
	PANEL = 12, GLASS = 13, SOLAR = 14, METAL = 15, BEACON = 16, LAMP = 17, BRICK = 18, STAND = 19;
// Shops, houses, flats, offices, the colleges' stone.
const vec3 PAINTS[34] = {vec3(.52,.30,.19),vec3(.56,.44,.24),vec3(.30,.42,.40),vec3(.60,.52,.40),vec3(.48,.24,.20),vec3(.36,.42,.30),vec3(.62,.58,.50),vec3(.32,.36,.46),
	vec3(.27,.105,.068),vec3(.34,.15,.092),vec3(.62,.58,.50),vec3(.20,.082,.058),vec3(.55,.47,.35),vec3(.42,.36,.28),vec3(.33,.38,.42),vec3(.58,.40,.27),
	vec3(.52,.49,.44),vec3(.60,.57,.52),vec3(.36,.19,.13),vec3(.44,.40,.34),vec3(.36,.35,.33),vec3(.50,.48,.44),vec3(.21,.22,.23),vec3(.42,.35,.27),vec3(.50,.42,.29),vec3(.46,.38,.27),
	vec3(.4375,.311,.168),vec3(.4025,.281,.157),vec3(.078,.070,.056),vec3(.078,.070,.056),vec3(.20,.38,.32),vec3(.20,.38,.32),vec3(.31,.145,.095),vec3(.31,.145,.095)};

const vec3 COATED[5] = {vec3(.26,.33,.37),vec3(.30,.32,.33),vec3(.25,.33,.32),vec3(.34,.30,.25),vec3(.20,.27,.35)};

float dice(vec3 q){
	vec3 a = fract(q*vec3(.1031,.1030,.0973));
	a += dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}

float cloud(vec2 q){
	vec2 i = floor(q), f = fract(q);
	f = f*f*(3.-2.*f);
	return mix(mix(dice(vec3(i,1.)),dice(vec3(i+vec2(1.,0.),1.)),f.x),mix(dice(vec3(i+vec2(0.,1.),1.)),dice(vec3(i+1.,1.)),f.x),f.y);
}

void vertex(){
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	who = INSTANCE_CUSTOM;
	paint = COLOR;
	bool stand = int(round(COLOR.a*255.))==STAND;
	bool lid = int(round(COLOR.a*255.))==ROOF && s.y!=1.;
	vec3 n = NORMAL;
	// The ridge of a plain box stands as high as its instance says.
	if((stand || lid) && VERTEX.y>1.00005){
		VERTEX.y = 1.+who.w/s.y;
	}
	if(lid && who.w>.01) n = normalize(vec3(0.,.5*s.z,sign(UV.y)*who.w));
	up = normalize((MODEL_MATRIX*vec4(n/s,0.)).xyz);
	at = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float along = abs(n.x)>.5 ? s.z : s.x;
	uv = vec2(UV.x*along,VERTEX.y*s.y);
	if(lid) uv.y = UV.y*s.z;
	else if(int(round(COLOR.a*255.))==ROOF || int(round(COLOR.a*255.))==GRAVEL || int(round(COLOR.a*255.))==SOLAR) uv.y = UV.y;
	wide = UV.y*along;
	NORMAL = n;
	if(int(round(COLOR.a*255.))>=NEAR) uv = UV;
	told = UV2;
	foot_ = MODEL_MATRIX[3].y;
	side = normalize((MODEL_MATRIX*vec4(abs(n.y)>.98 ? vec3(1.,0.,0.) : vec3(n.z,0.,-n.x),0.)).xyz);
	// Where the near model stands, the plain one only throws its shadow, from a little within its walls.
	if(who.w<-.5) VERTEX = IN_SHADOW_PASS ? VERTEX-NORMAL*.25 : vec3(0.);
	// The shadow of thin bars is drawn stouter with distance, or it breaks up into dashes, and from behind them, or it would fall on them.
	else if(IN_SHADOW_PASS && told.y>7.5 && int(round(COLOR.a*255.))>=NEAR){
		float away = length(MAIN_CAM_INV_VIEW_MATRIX[3].xyz-(MODEL_MATRIX*vec4(VERTEX,1.)).xyz), more = clamp((away-8.)*.0052,0.,.17);
		VERTEX += NORMAL*more-4.*more*(INV_VIEW_MATRIX[2].xyz*mat3(MODEL_MATRIX));
	}
}

// How much of a pixel `w` wide at x is between lo and hi.
float band(float x, float lo, float hi, float w){
	w = max(w,1e-4);
	return clamp((min(x+.5*w,hi)-max(x-.5*w,lo))/w,0.,1.);
}

// A window in its cell: its glass, and the frame round it.
vec2 pane(vec2 f, vec2 w, vec4 on, vec2 frame){
	float glass = band(f.x,on.x,on.y,w.x)*band(f.y,on.z,on.w,w.y);
	float all_ = band(f.x,on.x-frame.x,on.y+frame.x,w.x)*band(f.y,on.z-frame.y,on.w+frame.y,w.y);
	return vec2(glass,all_-glass);
}

#ifdef FADING
instance uniform float gone_over = 0.;
#endif

void fragment(){
#ifdef FADING
	float grid = fract(52.9829189*fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))));
	if(gone_over>=0. ? grid<gone_over : grid>=1.+gone_over) discard;
#endif
	int of = int(round(paint.a*255.));
	int style = int(round(who.x)) & 31;
	bool slate = (int(round(who.x))&32)>0, glazed = (int(round(who.x))&64)>0;
	vec3 n = normalize(up);
	vec3 walls = PAINTS[clamp(int(round(who.y)),0,33)];
	float seed = who.z*97.;
	vec3 tint = paint.rgb;
	if(of==STAND){
		of = style;
		if(of==COLLEGE) tint = vec3(.70,.585,.435);
	}
	vec3 c = tint;
	float gloss = .85, metal = 0., spec = .35;
	vec3 glow = vec3(0.);
	vec3 bumped = n;
	float open = 1., drink = .6;
	bool near = of>=NEAR, hall = false;
	float far = length(CAMERA_POSITION_WORLD-at);
	float grain = cloud(at.xz*.9+at.y*.7), slow = cloud(vec2(uv.x*.11+seed,uv.y*.09));
	bool lying = abs(n.y)>.7 && of!=ROOF && !near;
	if(near){
		vec3 t = normalize(side-n*dot(side,n)), b = cross(n,t);
		vec3 look = normalize(at-CAMERA_POSITION_WORLD);
		int die = int(fract(who.z*37.3)*9.999);
		if(of==ROOM){
			vec2 size = max(paint.rg*16.,vec2(.2));
			int kind = clamp(int(paint.b*25.5),0,8);
			vec2 id = floor(uv);
			float own = dice(vec3(id,seed)), late = kind==2 || kind==4 ? .35*own+.65*dice(vec3(id.y,seed,7.)) : own;
			float dull, part = kind==0 ? crescent_town.y : kind==1 ? min(max(crescent_town.y,crescent_town.z)*1.5,1.) : crescent_town.z;
			vec3 warm = kind==0 ? vec3(1.,.72,.42) : kind==1 || kind>=7 ? vec3(1.,.84,.62) : vec3(1.,.93,.80);
			c = window(uv,told,size,kind,own,who.z,vec3(dot(look,t),dot(look,b),-dot(look,n)),warm*(.55+.6*fract(own*31.)),late,part,crescent_town.x,glow,dull);
			// The head and the side of the opening shade the edge of the glass.
			c *= .55+.45*smoothstep(0.,.10,1.-told.y);
			gloss = mix(.06,.22,dull);
			spec = .75;
		}
		else if(of==SIGN){
			vec2 on_sheet = uv;
			int flag = int(told.y+.5);
			bool own_board = flag>3;
			flag &= 3;
			int trade = trade_of(who.z), line = trade*4+int(fract(who.z*29.3)*3.999);
			if(flag==1) on_sheet += vec2(float(line&1)*.5,float(line>>1)*96./4096.);
			if(flag==2) on_sheet += vec2(float(trade)*.125,0.);
			// One of the four laboratories, whose names are the next after the one that the sign is laid on.
			if(flag==3){
				int lab = 1+int(fract(who.z*29.3)*3.999);
				on_sheet += vec2(float(lab&1)*.5,float(lab>>1)*96./4096.);
			}
			vec3 board = own_board ? ACCENTS[die]*tint : tint;
			float letter = texture(town_signs,on_sheet).r;
			c = mix(board,dot(board,vec3(.33))>.18 ? vec3(.030,.034,.040) : vec3(.72,.62,.40),letter);
			gloss = mix(.42,.34,letter);
			glow = c*letter*crescent_town.x*.7;
			open = told.x;
		}
		else if(of==PANE){
			gloss = .07;
			spec = .8;
			open = told.x;
		}
		else{
			int layer = of==SKIN ? BUILT[clamp(int(round(who.y)),0,25)] : (of-NEAR)&15, how = of==SKIN ? 1 : (of-NEAR)>>4;
			c = how==1 ? walls*tint*1.25 : how==2 ? ACCENTS[die]*tint : how==3 ? TRIMS[int(fract(who.z*83.1)*3.999)]*tint : tint;
			bool turned = mod(told.y,4.)>1.5;
			hall = mod(told.y,8.)>3.5;
			vec2 m = turned ? uv.yx : uv;
			m.x += floor(seed)*.773+(turned ? 0. : fract(seed)*.1);
			vec3 skin = texture(town_tiles,vec3(m/TILE[layer],float(layer))).rgb*2.;
			vec3 relief = texture(town_relief,vec3(m/TILE[layer],float(layer))).rgb;
			vec2 k = (relief.xy*2.-1.)*DEEP[layer];
			if(turned) k = vec2(-k.y,-k.x);
			bumped = normalize(n+t*k.x-b*k.y);
			c *= max(mix(vec3(1.),skin,SHOWS[layer]),0.);
			gloss = ROUGH[layer]+(relief.b-.5);
			metal = layer==10 ? 1. : 0.;
			spec = layer==12 || layer==7 || layer==9 ? .5 : .35;
			drink = DRINK[layer];
			open = told.x;
			// Weather: rain runs from what stands out, dust settles low down and in corners. Paint and metal are kept clean.
			if(layer<4 || layer==8){
				float run = cloud(vec2(uv.x*2.6+seed,uv.y*.16)), low = smoothstep(1.3,0.,uv.y)*step(abs(n.y),.5);
				c *= mix(1.,.80+.24*run,.75)*mix(1.,.74+.2*run,low)*mix(.72,1.,smoothstep(.25,.85,open));
			}
			else if(layer==4 || layer==5) c *= (.82+.34*cloud(uv*.33+seed))*(.80+.40*dice(vec3(seed,9.,2.)));
			c *= .94+.12*slow;
		}
	}
	if(lying && of!=GRAVEL && of!=SOLAR && of!=LAMP && of!=BEACON && of!=GLASS) of = of==PLAIN || of==METAL || of==PAINT && tint.r<.75 ? of : GRAVEL;
	if(of==PAINT || of==TERRACE || of==SHUTTERS || of==FLATS) c = walls*tint*1.25;
	// The cells of the wall: how wide a bay is, how high a floor, how high the ground floor, and in each the window and its frame.
	vec2 cell = vec2(0.);
	float foot = 0.;
	vec4 on = vec4(0.);
	vec2 frame = vec2(0.);
	vec3 trim = vec3(.66,.65,.61);
	float share = crescent_town.y;
	vec3 lit = vec3(1.,.66,.34);
	bool panes = true;
	if(of==TERRACE){ cell = vec2(2.33,3.1); foot = .7; on = vec4(.28,.72,.24,.82); frame = vec2(.045,.04); }
	else if(of==SHUTTERS){ cell = vec2(1.86,3.3); foot = 3.9; on = vec4(.28,.72,.24,.80); frame = vec2(.02,.03); }
	else if(of==FLATS){ cell = vec2(3.3,3.1); foot = 4.2; on = vec4(.12,.88,.06,.78); frame = vec2(.02,.02); trim = vec3(.10,.11,.115); }
	else if(of==CURTAIN){ cell = vec2(1.6,3.9); foot = 11.; on = vec4(.035,.965,.12,.985); trim = vec3(.20,.21,.215); share = crescent_town.z; lit = vec3(.95,.88,.74); c = mix(vec3(.13,.155,.17),walls*.55,.35); }
	else if(of==RIBBON){ cell = vec2(1.6,3.8); foot = 5.; on = vec4(.03,.97,.30,.86); trim = vec3(.13,.135,.14); share = crescent_town.z; lit = vec3(.95,.88,.74); c = walls*1.1; }
	else if(of==TIMBER){ cell = vec2(1.5,3.9); foot = .2; on = vec4(.10,.90,.10,.84); frame = vec2(.03,.02); trim = vec3(.05,.045,.04); share = crescent_town.z; lit = vec3(1.,.80,.56); c = vec3(.27,.165,.095)*(.82+.36*dice(vec3(floor(uv.x/.14),seed,4.))); }
	else if(of==SHOP){ cell = vec2(2.8,4.2); foot = -.2; on = vec4(.05,.95,.14,.74); frame = vec2(.02,.015); trim = vec3(.05,.055,.055); share = max(crescent_town.y,crescent_town.z)*1.5; lit = vec3(1.,.76,.46); c = walls*.9; }
	else if(of==COLLEGE){ cell = vec2(3.9,4.4); foot = .5; on = vec4(.30,.70,.20,.80); frame = vec2(.055,.05); trim = vec3(.55,.52,.45); c = walls*tint*1.2; lit = vec3(1.,.74,.44); share = mix(crescent_town.y,crescent_town.z,.5); }
	else if(of==BRICK){ cell = vec2(3.4,3.9); foot = .4; on = vec4(.18,.82,.30,.78); frame = vec2(.03,.03); trim = vec3(.62,.61,.57); c = tint.r>.7 ? vec3(.26,.105,.07) : tint; share = crescent_town.z; if(wide<5.) panes = false; }
	else panes = false;
	if(of==CURTAIN && uv.y<11. && wide>50.) foot = 0.;
	if(panes && !lying){
		float bays = max(floor(wide/cell.x+.5),1.), bay = wide/bays;
		vec2 q = vec2(uv.x/bay+.5*bays,(uv.y-foot)/cell.y);
		vec2 w = fwidth(q);
		vec2 id = floor(q), f = fract(q);
		bool ground = uv.y<foot && foot>1.;
		if(ground){
			// The ground floor is glass between the piers that carry the rest.
			f.y = uv.y/foot;
			w.y = fwidth(uv.y)/foot;
			on = of==SHUTTERS ? vec4(.10,.90,.05,.72) : vec4(.06,.94,.08,.80);
			id.y = -1.;
		}
		// Once a cell is less than some three pixels across there is only how much of it is glass.
		float gone = smoothstep(.28,.75,max(w.x,w.y));
		vec2 cover = mix(pane(f,w,on,frame),vec2((on.y-on.x)*(on.w-on.z),frame.x*2.+frame.y*2.),gone);
		if(uv.y<foot && !ground) cover = vec2(0.);
		float own = dice(vec3(id,seed));
		// Glass takes its colour from the sky it faces; a blind is half down here and there.
		vec3 glass = mix(vec3(.030,.040,.046),vec3(.055,.070,.074),own);
		// Coated glass throws back a good part of the sky, in the building's own cast, and no two panes hang quite true.
		if(of==CURTAIN || of==RIBBON){
			glass = COATED[int(fract(seed*.713)*4.999)]*(.82+.36*own);
			vec3 along_ = normalize(side-n*dot(side,n));
			vec2 out_ = (vec2(own,fract(own*17.3))-.5)*mix(.030,.012,gone);
			bumped = normalize(n+along_*out_.x+vec3(0.,1.,0.)*out_.y);
			metal = cover.x*.72;
		}
		float blind = of==TERRACE || of==FLATS || of==SHUTTERS ? step(.62,own)*step(1.-.5*fract(own*13.),(f.y-on.z)/(on.w-on.z)) : 0.;
		glass = mix(glass,vec3(.34,.32,.28),blind*(1.-gone));
		// Louvred shutters stand open to either side of the window.
		if(of==SHUTTERS && !ground){
			float leaf = (band(f.x,on.x-.19,on.x-.03,w.x)+band(f.x,on.y+.03,on.y+.19,w.x))*band(f.y,on.z,on.w,w.y);
			vec3 green = ACCENTS[int(fract(who.z*37.3)*9.999)];
			c = mix(c,green*(.8+.4*step(.5,fract(uv.y*14.))*(1.-smoothstep(.02,.06,fwidth(uv.y)))),mix(leaf,.16,gone));
		}
		// The bar across a sash.
		if(of==TERRACE || of==COLLEGE) cover -= vec2(1.,-1.)*(1.-gone)*cover.x*max(band(f.y,.5*(on.z+on.w)-.012,.5*(on.z+on.w)+.012,w.y),band(f.x,.488,.512,w.x));
		// The head of the opening throws its shadow on the glass.
		glass *= mix(1.,.55+.45*smoothstep(on.w,on.w-.16,f.y),1.-gone);
		c = mix(c,trim,clamp(cover.y,0.,1.));
		c = mix(c,glass,cover.x);
		gloss = mix(gloss,mix(metal>0. ? .13 : .10,.35,blind),cover.x);
		spec = mix(spec,.8,cover.x);
		// Who is at home, and who is still at work: whole floors of an office go out together.
		if(crescent_town.x>.01){
			float late = of==CURTAIN || of==RIBBON ? .35*own+.65*dice(vec3(id.y,seed,7.)) : own;
			float here = mix(step(late,share),share,gone)*(ground ? step(.35,own) : 1.);
			glow = lit*(.35+.9*fract(own*31.))*cover.x*here*crescent_town.x*.85;
		}
	}
	if(of==TERRACE || of==COLLEGE || of==BRICK){
		// Courses, near by.
		float px = max(fwidth(uv.x),fwidth(uv.y));
		vec2 b = vec2(uv.x/.44+.5*mod(floor(uv.y/.15),2.),uv.y/.15);
		float each = dice(vec3(floor(b),2.));
		float seen = 1.-smoothstep(.02,.09,px);
		bool brick = of==BRICK || c.r>c.b*2.2;
		if(brick) c *= mix(1.,.80+.36*each,seen*.8)*mix(1.,1.-.25*max(1.-band(fract(b.x),.03,.97,fwidth(b.x)),1.-band(fract(b.y),.07,.93,fwidth(b.y))),seen*step(.5,1.-spec));
	}
	else if(of==ROOF){
		// Rows of tiles down the slope, each house's its own shade.
		c = tint;
		if(int(round(who.w*16.))>0 && tint.r>.75) c = glazed ? vec3(.12,.16,.17) : slate || style==COLLEGE ? vec3(.075,.083,.095) : (style==SHUTTERS || style==TERRACE || style==TIMBER ? vec3(.215,.098,.066) : (style==PANEL ? vec3(.34,.35,.36) : vec3(.56,.55,.51)));
		c *= .80+.40*dice(vec3(seed,9.,2.));
		if(who.w<.01 && tint.r>.75) c = vec3(.30,.29,.275);
		float rows_ = uv.y/.30, px = fwidth(rows_);
		c *= mix(.72+.40*fract(rows_),.92,smoothstep(.25,.7,px))*(.90+.20*mix(dice(vec3(floor(rows_),floor(uv.x/.25),5.)),.5,smoothstep(.25,.7,px)));
		gloss = .78;
	}
	else if(of==GRAVEL){
		c = tint.r>.75 ? vec3(.31,.30,.285) : tint;
		c *= .82+.24*cloud(uv*.35+seed)+.12*grain;
		gloss = .95;
	}
	else if(of==PANEL || of==GLASS){
		c = tint;
		float ribs = uv.x/(of==PANEL ? .5 : 1.4), px = fwidth(ribs);
		c *= mix(of==PANEL ? .84+.26*smoothstep(.1,.4,abs(fract(ribs)-.5)) : 1.-.5*(1.-band(fract(ribs),.05,.95,px)),.97,smoothstep(.25,.8,px));
		gloss = of==PANEL ? .5 : .12;
		spec = of==PANEL ? .4 : .7;
	}
	else if(of==SOLAR){
		vec2 k = uv/vec2(1.05,1.75), px = fwidth(k);
		float line = band(fract(k.x),.03,.97,px.x)*band(fract(k.y),.02,.98,px.y);
		c = mix(vec3(.30,.31,.32),vec3(.012,.020,.042),mix(line,.9,smoothstep(.3,.8,max(px.x,px.y))));
		gloss = .14;
		spec = .7;
	}
	else if(of==METAL){ gloss = .42; metal = .55; }
	else if(of==LAMP){ c = tint; glow = tint*crescent_town.x*1.1; if(told.x>0.) glow *= 2.2; }
	else if(of==BEACON){ c = tint; glow = vec3(2.2,.10,.05)*crescent_town.x*step(fract(TIME*.45),.5); }
	// Dirt under what overhangs and low on the walls, and a wall is never one tone all over.
	if(near){}
	else if(!lying && of!=ROOF){
		c *= .90+.16*slow+.06*grain;
		c *= mix(1.,.74,smoothstep(1.6,.0,uv.y)*(1.-metal)*step(.5,1.-spec+.2));
	}
	else c *= .94+.12*grain;
	// A great hall's own lamps, which light what stands or hangs in it at any height, most from above.
	if(hall) glow += c*vec3(1.,.85,.66)*crescent_town.x*(1.-.6*metal)*mix(.22,.42,n.y*.5+.5)*mix(.45,1.,open);
	// What the street's lamps and the shops throw on the walls over the pavement, where no light is lit for them.
	else if(crescent_town.x>.01 && !lying && of!=ROOM && of!=LAMP && of!=BEACON && of!=SIGN){
		float high = at.y-foot_;
		// Not on roofs, but on the floor and the ceiling of an arcade.
		if(of==ROOF || near && uv.y<0. && (n.y>.3 && high>2.2 || n.y<-.3 && high>5.)) high = 99.;
		glow += c*vec3(1.,.70,.40)*crescent_town.x*(1.-metal)*.42*exp(-max(high-1.5,0.)*.30)*(.6+.4*cloud(vec2(uv.x*.12+seed,1.)));
	}
	vec3 normal = normalize((VIEW_MATRIX*vec4(bumped,0.)).xyz);
	soak(at,n,cloud(at.xz*.8),drink,VIEW_MATRIX,c,gloss,normal);
	ALBEDO = c;
	NORMAL = normal;
	ROUGHNESS = gloss;
	METALLIC = metal;
	SPECULAR = spec;
	EMISSION = glow;
	AO = open;
	AO_LIGHT_AFFECT = .35;
}

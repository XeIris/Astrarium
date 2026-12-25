shader_type spatial;
// What an instrument's own small screen shows, moving, drawn from its middle in the model's own metres. `kind`
// below 0 lets each instance pick one of the first five, so a row of consoles is not one picture.
uniform vec2 size = vec2(.528,.298);
uniform int kind = -1;
uniform float power = 1.;
varying vec2 q;
varying flat float die;

const vec3 CYAN = vec3(.16,.62,.74);
const vec3 AMBER = vec3(.95,.46,.10);
const vec3 GREEN = vec3(.16,.66,.34);
const vec3 WHITE = vec3(.62,.68,.70);

float cell(vec2 p){
	vec3 a = fract(p.xyx*vec3(.1031,.103,.0973));
	a += dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}

// Coverage of what is nearer than w to a line; one thinner than a pixel fades instead of breaking up.
float ink(float d, float w, float px){
	return (1.-smoothstep(w,w+px,abs(d)))*min(1.,2.*w/px);
}

float slab_(vec2 p, vec2 lo, vec2 hi, float px){
	vec2 d = smoothstep(lo-px*.5,lo+px*.5,p)*(1.-smoothstep(hi-px*.5,hi+px*.5,p));
	return d.x*d.y;
}

// A figure on a grid of three by five, p from 0 to 1 with y up.
float figure(int n, vec2 p){
	int row[11] = {31599,11415,29671,29647,23497,31183,31215,29257,31727,31695,0};
	ivec2 at = ivec2(floor(vec2(p.x*4.,(1.-p.y)*6.)));
	if(at.x<0||at.x>2||at.y<0||at.y>4) return 0.;
	return float((row[n]>>(14-at.y*3-at.x))&1);
}

// A line of made-up figures: each cell of `step_` holds one, some are blank.
float words(vec2 p, vec2 step_, float seed, float fill, float px){
	vec2 id = floor(p/step_);
	float r = cell(id+seed);
	if(r>fill) return 0.;
	float sharp = figure(int(cell(id*1.7+seed)*9.99),fract(p/step_));
	return mix(sharp,.35,smoothstep(.10,.30,px/step_.y));
}

float wave(float x, float s){
	return .5*sin(x*3.1+s*7.)+.28*sin(x*7.7+s*13.)+.12*sin(x*19.+s*5.);
}

vec3 traces(vec2 p, float a, float px){
	vec3 c = vec3(0.);
	for(int k = 0; k<4; k++){
		float y0 = .36-.235*float(k);
		float x = p.x+.5*a;
		c += vec3(.03,.07,.08)*(ink(p.y-y0+.10,.0012,px)+ink(fract(x*5.)/5.-.1,.0008,px)*step(abs(p.y-y0),.10));
		float s = die*9.+float(k)*1.7;
		float t = x*2.4+TIME*.10;
		float y = wave(t,s)*.075;
		float slope = (wave(t+.02,s)-wave(t-.02,s))*.075*60.;
		c += (k==1 ? AMBER : k==3 ? GREEN : CYAN)*ink((p.y-y0-y)/sqrt(1.+slope*slope),.0035,px)*step(x,a*.84);
		c += WHITE*.8*words(p-vec2(a*.5-.24,y0-.02),vec2(.034,.05),floor(TIME*.7)*step(.5,cell(vec2(s,3.)))+s,.9,px)*slab_(p,vec2(a*.5-.24,y0-.02),vec2(a*.5-.07,y0+.03),px);
	}
	return c;
}

vec3 timeline(vec2 p, float a, float px){
	vec3 c = vec3(0.);
	float x = p.x+.5*a;
	for(int k = 0; k<9; k++){
		float y = .33-.085*float(k);
		float r = cell(vec2(float(k),die*31.)), s = cell(vec2(float(k)+9.,die*17.));
		float from = .34+.75*r*(a-.8), to = from+.12+.45*s;
		vec3 tone = to<a*.62 ? GREEN*.55 : (from<a*.62 ? AMBER*.8 : CYAN*.45);
		c = mix(c,tone,slab_(vec2(x,p.y),vec2(from,y-.024),vec2(min(to,a-.04),y+.024),px));
		c += WHITE*.45*words(vec2(x-.04,p.y-y+.018),vec2(.030,.042),float(k)+die*50.,.8,px)*slab_(vec2(x,p.y),vec2(.04,y-.018),vec2(.27,y+.024),px);
		c += vec3(.02,.05,.06)*ink(p.y-y+.0425,.001,px);
	}
	c += vec3(.03,.07,.08)*ink(fract(x*4.)/4.-.125,.0008,px)*step(.30,x);
	c += vec3(.9,.25,.15)*ink(x-a*.62,.003,px)*step(p.y,.40);
	return c;
}

// The stack on its pad, tanks filling, with its arms.
vec3 stack(vec2 p, float a, float px){
	vec3 c = vec3(0.);
	vec2 r = p-vec2(-a*.22,0.);
	float wide = r.y>.10 ? .038 : .060;
	wide = r.y>.27 ? mix(.030,.004,clamp((r.y-.27)/.13,0.,1.)) : wide;
	float body = step(-.36,r.y)*step(r.y,.40);
	c += CYAN*ink(abs(r.x)-wide,.0022,px)*body;
	float ledge[5] = {-.36,-.15,-.07,.10,.27};
	for(int k = 0; k<5; k++) c += CYAN*.8*ink(r.y-ledge[k],.002,px)*step(abs(r.x),wide);
	float full = .06+.13*cell(vec2(die,2.));
	c += vec3(.05,.22,.42)*slab_(r,vec2(-.052,-.34),vec2(.052,-.34+full),px)+vec3(.10,.30,.30)*slab_(r,vec2(-.052,-.06),vec2(.052,-.06+full*.9),px);
	c += WHITE*.4*(ink(r.x-.17,.004,px)+ink(r.x-.23,.004,px))*step(r.y,.36)*step(-.40,r.y);
	c += WHITE*.35*ink(fract(r.y*12.)/12.-.04,.002,px)*step(.17,r.x)*step(r.x,.23)*step(r.y,.36)*step(-.40,r.y);
	for(int k = 0; k<3; k++) c += AMBER*.7*ink(r.y-(-.12+.17*float(k)),.004,px)*step(.06,r.x)*step(r.x,.17);
	c += WHITE*.4*ink(r.y+.405,.004,px)*step(abs(r.x),.33);
	for(int k = 0; k<7; k++){
		float y = .32-.11*float(k);
		c += WHITE*.7*words(p-vec2(a*.12,y-.022),vec2(.034,.05),float(k)*3.+die*40.,.85,px)*slab_(p,vec2(a*.12,y-.022),vec2(a*.30,y+.028),px);
		c = mix(c,cell(vec2(float(k),die*7.))>.18 ? GREEN : AMBER,slab_(p,vec2(a*.36,y-.018),vec2(a*.36+.075,y+.022),px));
	}
	return c;
}

float land(vec2 p){
	// Its shores wander less evenly than its sines do.
	p += .16*sin(p.yx*5.3+vec2(1.,2.6))+.05*sin(p.yx*17.+vec2(.4,3.));
	float s = 0.;
	for(int k = 1; k<5; k++) s += sin(p.x*float(k)*3.1+float(k*k))*sin(p.y*float(k)*4.3+float(k)*2.1)/float(k);
	return s;
}

vec3 track(vec2 p, float a, float px){
	vec3 c = vec3(.012,.035,.055);
	float l = land(p*1.5+3.);
	float e = max(fwidth(l),.001);
	c = mix(c,vec3(.020,.054,.060),smoothstep(-e,e,l-.42));
	c += vec3(.018,.056,.062)*(1.-smoothstep(0.,e*1.2,abs(l-.42)));
	c += vec3(.02,.05,.06)*(ink(fract(p.x*6.)/6.-.083,.0008,px)+ink(fract(p.y*6.)/6.-.083,.0008,px));
	for(int k = -1; k<2; k++){
		float x = p.x*3.3/a+float(k)*.42+die*3.;
		float y = .27*sin(x*2.1);
		float slope = .27*2.1*3.3/a*cos(x*2.1);
		c += (k==0 ? AMBER : CYAN*.6)*ink((p.y-y)/sqrt(1.+slope*slope),k==0 ? .0032 : .0018,px);
	}
	float x0 = fract(TIME*.004+die)*a*.8-a*.4;
	vec2 at = vec2(x0,.27*sin((x0*3.3/a+die*3.)*2.1));
	float d = length(p-at);
	return c+vec3(1.,.8,.4)*(1.-smoothstep(.010,.010+px,d))+AMBER*ink(d-.026,.002,px);
}

vec3 table(vec2 p, float a, float px){
	vec3 c = vec3(0.);
	float x = p.x+.5*a;
	float row = floor((p.y+.5)/.062);
	float y = fract((p.y+.5)/.062);
	if(row>=14.||row<1.) return c;
	c += vec3(.012,.026,.032)*mod(row,2.);
	float col = floor(x/(a/4.));
	float in_ = fract(x/(a/4.))*(a/4.);
	float state = cell(vec2(row+col*17.,die*23.));
	vec3 tone = col<.5 ? WHITE*.55 : (state>.93 ? AMBER : state>.75 ? GREEN : WHITE*.8);
	float tick = floor(TIME*(.3+state))*step(1.,col);
	return c+tone*words(vec2(in_-.05,(y-.12)*.062),vec2(.030,.048),row*7.+col*31.+die*90.+tick,.85,px)*step(.05,in_)*step(in_,.05+(col<.5 ? .27 : .18))*step(.12,y);
}

// Where the three pads are in their counts, across the wall.
vec3 board(vec2 p, float a, float px){
	vec3 c = vec3(0.);
	for(int k = 0; k<3; k++){
		float x0 = -.5*a+.04+float(k)*(a-.04)/3., w = (a-.04)/3.-.04;
		vec2 r = p-vec2(x0,-.36);
		c += vec3(.018,.040,.050)*slab_(r,vec2(0.),vec2(w,.74),px)+CYAN*.5*(ink(r.y-.74,.0025,px)*step(0.,r.x)*step(r.x,w));
		c += WHITE*words(r-vec2(.03,.64),vec2(.052,.075),float(k)*5.+2.,1.,px)*slab_(r,vec2(.03,.64),vec2(.24,.715),px);
		c = mix(c,k==1 ? AMBER : GREEN,slab_(r,vec2(w-.13,.645),vec2(w-.03,.700),px));
		// A bar for each of the systems that have to be ready.
		for(int j = 0; j<6; j++){
			float y = .53-.075*float(j), full = .35+.65*cell(vec2(float(j)+3.,float(k)+1.));
			c += vec3(.04,.09,.10)*slab_(r,vec2(.19,y),vec2(w-.03,y+.030),px);
			c = mix(c,full>.93 ? GREEN*.7 : CYAN*.7,slab_(r,vec2(.19,y),vec2(.19+(w-.22)*full,y+.030),px));
			c += WHITE*.55*words(r-vec2(.03,y-.004),vec2(.024,.036),float(j)+float(k)*9.,.9,px)*slab_(r,vec2(.03,y-.004),vec2(.15,y+.036),px);
		}
	}
	c += WHITE*.9*words(p-vec2(-.5*a+.04,.42),vec2(.040,.055),41.,.85,px)*slab_(p,vec2(-.5*a+.04,.42),vec2(-.5*a+.50,.475),px);
	return c;
}

// Seven bars to a figure: which are lit, from the top one clockwise and the middle last.
float seven(int n, vec2 p, float px){
	int lit[10] = {63,6,91,79,102,109,125,7,127,111};
	p.x -= p.y*.10;
	float on = 0.;
	vec4 seat[7] = {vec4(0.,.42,.17,.045),vec4(.21,.21,.045,.16),vec4(.21,-.21,.045,.16),vec4(0.,-.42,.17,.045),vec4(-.21,-.21,.045,.16),vec4(-.21,.21,.045,.16),vec4(0.,0.,.17,.045)};
	for(int k = 0; k<7; k++){
		float bar = slab_(p-seat[k].xy,-seat[k].zw,seat[k].zw,px);
		on = max(on,bar*(((lit[n]>>k)&1)==1 ? 1. : .035));
	}
	return on;
}

vec3 count(vec2 p, float px){
	// Three and a half hours, over again.
	int left = 12600-int(mod(TIME,12600.));
	int parts[6] = {left/36000,(left/3600)%10,(left/600)%6,(left/60)%10,(left/10)%6,left%10};
	float s = 0.;
	p *= 1.28;
	s += slab_(p-vec2(-2.55,0.),vec2(-.15,-.045),vec2(.15,.045),px);
	s += slab_(p-vec2(-3.05,.42),vec2(-.22,-.045),vec2(.22,.045),px)+slab_(p-vec2(-3.05,0.),vec2(-.045,-.46),vec2(.045,.42),px);
	for(int k = 0; k<6; k++) s += seven(parts[k],p-vec2(-1.85+.72*float(k)+.42*float(k/2),0.),px);
	for(int k = 0; k<2; k++) s += slab_(abs(p-vec2(-.55+1.86*float(k),0.)),vec2(-.045,.17),vec2(.045,.26),px);
	return vec3(1.7,.62,.16)*s;
}

void vertex(){
	q = VERTEX.xy;
	die = fract(float(INSTANCE_ID)*.6180340+.13);
}

void fragment(){
	vec2 p = q/size.y;
	float a = size.x/size.y;
	float px = max(length(fwidth(p))*.7,.0004);
	int what = kind<0 ? int(fract(die*7.31)*4.999) : kind;
	vec3 c = vec3(.006,.011,.014);
	if(what==9) c += count(p,px);
	else {
		c += what==0 ? traces(p,a,px) : what==1 ? timeline(p,a,px) : what==2 ? stack(p,a,px) : what==3 ? track(p,a,px) : what==4 ? table(p,a,px) : board(p,a,px);
		// A title along the top.
		if(what<5) c += vec3(.015,.045,.055)*step(.44,p.y)+WHITE*.6*words(p-vec2(-.5*a+.03,.45),vec2(.026,.038),die*70.,.8,px)*slab_(p,vec2(-.5*a+.03,.45),vec2(-.5*a+.45,.488),px);
	}
	ALBEDO = vec3(.012);
	ROUGHNESS = .24;
	SPECULAR = .5;
	EMISSION = c*power;
}

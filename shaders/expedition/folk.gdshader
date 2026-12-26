shader_type spatial;
render_mode specular_disabled;

#include "res://shaders/expedition/rain.gdshaderinc"
#include "res://shaders/expedition/folk.gdshaderinc"

// Colour of the eyes, and how heavy the lashes are; colour of the brows, and how thick; colour of the lips, and age.
instance uniform vec4 eyes = vec4(.25,.17,.11,.5);
instance uniform vec4 brows = vec4(.12,.08,.06,.5);
instance uniform vec4 lips = vec4(.62,.32,.29,0.);
// Half width of an eye and how far it opens, mm; how far the corners of the mouth turn up; stubble.
instance uniform vec4 cast = vec4(16.5,15.,.6,0.);
instance uniform float mouth = 14.;

const float SKIN = 1., FACE = 2., HAIR = 3., HIDE = 4., GLOW = 5.;
varying float kind;
varying vec3 bind;

void vertex(){
	bind = VERTEX;
	kind = floor(COLOR.a*255.+.5);
	pose(CUSTOM0,CUSTOM1,UV2.y,VERTEX,NORMAL);
}

float hash(float n){
	return fract(sin(n*127.1+3.7)*43758.5453);
}

// Noise that is long one way, for cloth that has been worn.
float creased(vec2 q){
	vec2 i = floor(q), f = fract(q);
	f = f*f*(3.-2.*f);
	float a = hash(i.x+57.*i.y), b = hash(i.x+1.+57.*i.y), c = hash(i.x+57.*(i.y+1.)), d = hash(i.x+1.+57.*(i.y+1.));
	return mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
}

float folds(vec2 q){
	return creased(q+creased(q*.7+9.)*1.6)-.5;
}

float line(float d, float half_, float aa){
	return 1.-smoothstep(half_-aa,half_+aa,abs(d));
}

// The features, painted where a face is looked at: `q` is mm from between the eyes, +y up.
vec3 painted(vec2 q, vec3 skin, float t){
	float aa = max(.35,.75*length(vec2(dFdx(q.x),dFdy(q.x)))+.25*length(vec2(dFdx(q.y),dFdy(q.y))));
	float side = sign(q.x);
	float age = lips.a;
	vec3 col = skin;
	vec3 shade = skin*vec3(.72,.50,.47);
	// Cheeks, and what stubble there is.
	vec2 b = (vec2(abs(q.x)-41.,q.y+27.))/vec2(17.,11.);
	col = mix(col,skin*vec3(1.05,.76,.72),.42*exp(-dot(b,b)));
	float jaw = smoothstep(-44.,-58.,q.y)*smoothstep(10.,16.,length(vec2(q.x*.8,q.y+73.)))+.8*exp(-pow((q.y+58.)/6.,2.)-pow(q.x/20.,2.));
	col = mix(col,skin*vec3(.62,.60,.63),cast.w*.55*clamp(jaw,0.,1.)*smoothstep(66.,46.,abs(q.x)));
	// The nose: its underside and one side of its tip.
	float under = exp(-pow(q.x/7.5,2.)-pow((q.y+49.)/2.6,2.));
	col = mix(col,shade,.30*under);
	col = mix(col,shade*.62,.34*exp(-pow((abs(q.x)-4.6)/1.7,2.)-pow((q.y+48.2)/1.1,2.)));
	// What the years draw: from the nose to the mouth, under the eyes, over the brow.
	if(age>.02){
		float fold = abs(q.x)-(11.+.36*(-46.-q.y));
		col = mix(col,shade,.75*age*line(fold,.5,aa+.5)*smoothstep(-46.,-51.,q.y)*smoothstep(-71.,-62.,q.y));
		float bag = q.y+11.5+3.5*pow((abs(q.x)-33.)/14.,2.)*-1.+2.5;
		col = mix(col,shade,.55*age*line(bag,.45,aa+.5)*smoothstep(17.,9.,abs(abs(q.x)-33.)));
		col = mix(col,shade,.38*age*(line(q.y-37.-1.2*cos(q.x*.09),.4,aa+.5)+line(q.y-46.-1.*cos(q.x*.09),.4,aa+.5))*smoothstep(32.,20.,abs(q.x)));
		float crow = abs(q.x)-54.;
		col = mix(col,shade,.55*age*line(q.y-.35*crow-1.,.35,aa+.4)*smoothstep(-2.,1.,crow)*smoothstep(9.,5.,crow));
	}
	// The mouth.
	float open = mind.w*7.;
	float u = q.x/mouth;
	float curve = -73.2+cast.z*2.4*u*u;
	float full = 1.-u*u;
	if(abs(u)<1.35){
		vec3 lip = lips.rgb*lips.rgb;
		float upper = smoothstep(-aa,aa,curve+open*.35*full+3.4*full*(1.-.35*exp(-u*u*26.))-q.y)*smoothstep(-aa,aa,q.y-curve);
		float lower = smoothstep(-aa,aa,q.y-(curve-open*.65*full-5.4*sqrt(max(full,0.))))*smoothstep(-aa,aa,curve-q.y);
		col = mix(col,lip,clamp(upper*.80+lower*.62,0.,1.)*step(abs(u),1.));
		float inside = smoothstep(-aa,aa,curve+open*.35*full-q.y)*smoothstep(-aa,aa,q.y-(curve-open*.65*full))*step(.3,open)*step(abs(u),1.);
		col = mix(col,vec3(.055,.012,.014),inside);
		col = mix(col,vec3(.70,.66,.62),inside*smoothstep(-aa,aa,q.y-(curve+open*.35*full-1.6))*.8);
		col = mix(col,vec3(.10,.028,.028),.86*line(q.y-curve,.55*(1.-.5*u*u),aa)*smoothstep(1.12,.92,abs(u))*(1.-step(.3,open)));
	}
	// The eyes. Everyone blinks in a time of their own.
	float mine = mind.z;
	float beat = 2.7+3.1*hash(floor(t/6.)+mine*91.);
	float shut = smoothstep(.10,.03,abs(mod(t+mine*37.,beat)-.12));
	float w = cast.x;
	float out_ = (abs(q.x)-33.5)/w;
	float bow = pow(max(0.,1.-out_*out_),.72);
	float tilt = 1.3*out_;
	float high = cast.y*.56, low = cast.y*.44;
	float wide = (1.-shut)*(1.-.16*age)*(1.-.45*smoothstep(.0,.5,mind.y+.30*(1.-step(.25,abs(mod(act.w,4.)-1.)))));
	float lid = tilt+high*bow*wide-(1.-wide)*low*.7*bow;
	float rim = tilt-low*bow;
	float in_ = smoothstep(-aa,aa,lid-q.y)*smoothstep(-aa,aa,q.y-rim)*step(abs(out_),1.);
	if(abs(out_)<1.5 && abs(q.y)<20.){
		vec2 look = vec2(clamp(mind.x*7.,-4.2,4.2),clamp(-mind.y*4.,-2.,2.));
		vec2 e = vec2(q.x-side*33.-look.x,q.y-tilt*.0-.6-look.y);
		float r = cast.y*.50;
		float d = length(e*vec2(1.,.94));
		vec3 white = mix(vec3(.80,.77,.76),vec3(.46,.40,.42),smoothstep(1.,6.5,q.y-(lid-7.)));
		vec3 iris = eyes.rgb*eyes.rgb;
		iris = mix(iris*1.9+.02,iris*.42,smoothstep(-r*.7,r*.5,e.y));
		vec3 eye = mix(white,iris,smoothstep(aa,-aa,d-r));
		eye = mix(eye,iris*.22,line(d-r+.35,.45,aa)*.8);
		eye = mix(eye,vec3(.012),smoothstep(aa,-aa,d-r*.40));
		eye = mix(eye,vec3(1.),smoothstep(aa,-aa,length(e-vec2(-1.9,2.3))-1.35)*.92);
		col = mix(col,eye,in_);
		vec3 ink = mix(brows.rgb*brows.rgb*.35,vec3(.02,.012,.012),.55);
		float heavy = mix(.75,1.9,eyes.a)*(.65+.55*smoothstep(-.9,.9,out_));
		float lash = line(q.y-lid-heavy*.45,heavy,aa)*smoothstep(1.16,1.02,abs(out_)-.06*step(0.,out_)*eyes.a);
		col = mix(col,ink,lash);
		col = mix(col,shade*.55,.55*line(q.y-rim+.2,.38,aa)*smoothstep(1.02,.7,abs(out_-.15)));
		col = mix(col,shade*.8,.50*line(q.y-tilt-high*bow-3.4-1.2*out_,.42,aa+.2)*smoothstep(1.05,.75,abs(out_-.05)));
	}
	float v = (abs(q.x)-34.5)/17.;
	float thick = mix(1.1,2.5,brows.a)*(1.-.42*smoothstep(-.2,1.,v));
	float arch = 16.8+2.6*(1.-v*v)+1.4*v;
	col = mix(col,brows.rgb*brows.rgb*.8,.90*line(q.y-arch,thick,aa+.25)*smoothstep(1.06,.92,abs(v)));
	return col;
}

void fragment(){
	vec3 base = COLOR.rgb*COLOR.rgb*(.22*COLOR.rgb+.78);
	vec3 n = normalize(NORMAL);
	vec3 up = normalize((INV_VIEW_MATRIX*vec4(n,0.)).xyz);
	float shade = UV2.x;
	ROUGHNESS = .92;
	if(kind==FACE && abs(UV.x)<.5) base = painted(UV*1000.,base,TIME);
	else if(kind==HAIR){
		// The band of light that lies round smooth hair, broken along the strands.
		float strand = creased(vec2(UV.x*900.,UV.y*18.));
		float ring = exp(-pow((dot(n,VIEW)-.80+.05*strand)/.055,2.))*smoothstep(.1,.5,up.y+.25);
		base *= .84+.30*strand;
		base += (base*1.1+.018)*ring*.9;
	} else if(kind<.5){
		float px = length(fwidth(UV));
		vec2 q = UV*vec2(8.,4.6)+bind.y*2.+COLOR.r*9.;
		float worn = folds(q);
		// Soft hollows that catch the edge of the light, turned as the cloth lies here.
		vec2 slope = vec2(folds(q+vec2(.05,0.)),folds(q+vec2(0.,.05)))-worn;
		vec2 sx = dFdx(UV), sy = dFdy(UV);
		float area = sx.x*sy.y-sx.y*sy.x;
		if(abs(area)>1e-14){
			vec3 a = dFdx(VERTEX), b = dFdy(VERTEX);
			vec3 along = normalize((a*sy.y-b*sx.y)*sign(area)), down = normalize((b*sx.x-a*sy.x)*sign(area));
			n = normalize(n-(along*slope.x*1.2+down*slope.y*.8)*2.6*smoothstep(.02,.004,px));
		}
		base *= 1.+.10*worn;
	} else if(kind==HIDE) ROUGHNESS = .5;
	else if(kind==GLOW) EMISSION = base*.8*(.6+.4*creased(UV2*40.));
	if(kind==SKIN || kind==FACE){
		// The stage's tone curve takes the warmth out of what is bright, skin most of all.
		base = max(vec3(0.),mix(vec3(dot(base,vec3(.30,.59,.11))),base,1.08))*vec3(1.,.95,.91)+vec3(.012,.008,.006);
	}
	base *= mix(vec3(.50,.42,.48),vec3(1.),shade);
	vec3 at = (INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
	if(kind!=GLOW) soak(at,up*.6,1.,kind==SKIN || kind==FACE ? .12 : .55,VIEW_MATRIX,base,ROUGHNESS,n);
	NORMAL = n;
	ALBEDO = base;
	AO = mix(.55,1.,shade);
	BACKLIGHT = kind==SKIN || kind==FACE ? vec3(1.) : vec3(0.);
}

void light(){
	float d = dot(NORMAL,LIGHT);
	// Two tones with a soft turn between them, as she is drawn (shaders/character/cloth.gdshader).
	float lit = .40*smoothstep(-.10,1.,d)+.46*smoothstep(.10,.17,d);
	vec3 tone = vec3(lit);
	tone += BACKLIGHT*vec3(.16,.035,.02)*smoothstep(-.12,.10,d)*smoothstep(.34,.12,d);
	DIFFUSE_LIGHT += tone*ATTENUATION*LIGHT_COLOR/PI;
	vec3 h = normalize(VIEW+LIGHT);
	DIFFUSE_LIGHT += (1.-ROUGHNESS)*vec3(.5)*smoothstep(.90,.97,dot(NORMAL,h))*ATTENUATION*LIGHT_COLOR/PI;
}

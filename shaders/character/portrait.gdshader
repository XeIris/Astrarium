shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/character/neck.gdshaderinc"
#include "res://shaders/character/grade.gdshaderinc"

uniform bool refined;
uniform vec3 sway;

// This standalone studio works in display colors, then hands linear RGB to Godot.
uniform int part;
uniform vec3 light_dir;
uniform vec3 light_color;
uniform vec3 fill_color;
uniform vec2 blink;
uniform float smile;
uniform bool fringe;
uniform float look_y;
uniform float look_x;
uniform bool cel;
uniform float sunset;
uniform vec3 base;
// Colour of the hair relative to Terrace's own.
uniform vec3 dye = vec3(1.);
varying vec3 p;
varying vec3 key;
varying vec3 front;
varying vec3 side;
varying vec3 eye_view;

void vertex(){
	p = VERTEX * vec3(1., -1., 1.) / 0.00076;
	if(part==9){
		float tip=smoothstep(12.,135.,p.y);
		VERTEX+=sway*tip*.00076;
	}
	key = mat3(VIEW_MATRIX)*light_dir;
	front = MODEL_NORMAL_MATRIX[2];
	side = MODEL_NORMAL_MATRIX[0];
	eye_view = transpose(mat3(MODELVIEW_MATRIX))*vec3(0.,0.,1.);
}

// A dye lifts the middle of the range most, so the roots stay dark and the shine
// keeps its shape.
vec3 dyed(vec3 col){
	vec3 lifted = col*dye;
	return lifted/(1.+max(vec3(0.),lifted-col)*.55);
}

float patch(vec2 delta,vec2 radius){
	vec2 a = delta/radius;
	return exp(-dot(a,a));
}

float dot_at(vec2 delta,float r){
	return 1.0-smoothstep(r-.023,r+.023,length(delta));
}

// The pigment lies behind the glass. Both offsets are in iris-local
// coordinates so a turn displaces the reflection and pupil independently.
vec3 gem(vec2 uv, float upper, float s, vec3 light){
	vec2 dome = uv*2.-1.;
	vec2 aim = vec2(look_x,look_y);
	vec2 sight = eye_view.xy*vec2(1.,-1.) - vec2(s*.22,0.);
	vec2 q = dome - (sight-.29*aim)*vec2(s,1.)*.175*(1.-dot(dome,dome));
	float r = length(q);
	float a = atan(q.y,q.x);
	float gold = smoothstep(-.46,.74,q.y);
	vec3 c = mix(vec3(.26,.11,.084),vec3(1.,.66,.18),gold);
	float grain = .044*sin(39.*a+2.*r) + .033*cos(61.*a-3.*r);
	c += (.7+.3*cos(12.*a)+grain)*vec3(.64,.43,.09)*patch(q-vec2(0.,.4),vec2(.74,.28));
	c += grain*smoothstep(.33,.6,r);
	float pupil = length((q-vec2(.0,-.045))*vec2(1.19,1.));
	c = mix(c,vec3(.146,.059,.041),1.-smoothstep(.37,.435,pupil));
	c = mix(c,vec3(.126,.05,.05),smoothstep(.77,.99,r));
	c += vec3(.17,.085,.02)*smoothstep(.012,.1,q.y)*exp(-pow(abs(r-.74)/.034,2.));
	c = mix(c,vec3(.125,.061,.098),upper*.68);
	vec2 spec = (sight*.56 + light.xy*vec2(.36,-.39) - aim*.24)*vec2(s,1.);
	spec += vec2(-.11*s,-.14);
	vec2 h = dome-spec;
	float sheen = patch(h,vec2(.51,.23)) + .42*patch(h+vec2(.21,-.03),vec2(.49,.42));
	c += vec3(.128,.133,.185)*sheen;
	float reflection = smoothstep(-.05,.025,h.y+.10*h.x)*(1.-smoothstep(.1,.28,h.y+.10*h.x));
	c += vec3(.12,.079,.085)*reflection*patch(h,vec2(.75,.21));
	c += vec3(1.,.98,.88)*dot_at(h*vec2(.89,1.09),.118);
	c += vec3(.9,.78,.6)*dot_at(h+vec2(.20*s,-.11),.042);
	c += vec3(.85,.66,.32)*dot_at(dome+spec*.68-vec2(.28*s,.17),.074);
	return c;
}

vec3 complexion(vec3 n, float d, vec3 l){
	float x = abs(p.x);
	float y = p.y;
	float eye = patch(vec2(x-48.,y+5.),vec2(34.,15.));
	float blush = patch(vec2(x-56.,y-19.),vec2(35.,18.));
	float warm = patch(vec2(x,y-36.),vec2(16.,16.));
	float cheek = smoothstep(26.,70.,p.z);
	float mouth = y-68.+(2.9+smile*3.8)*pow(min(x/27.5,1.),2.);
	vec3 skin = vec3(.996,.824,.722);
	skin -= vec3(.007,.092,.064)*(blush+.58*warm)*cheek;
	skin -= vec3(.11,.18,.135)*eye*cheek;
	skin -= vec3(.015,.071,.052)*patch(vec2(x-14.,y-9.),vec2(9.,21.))*cheek;
	skin += .052*patch(vec2(x-34.,y-15.),vec2(17.,7.))*cheek;
	skin += vec3(.09,.08,.07)*patch(vec2(x-61.,y-11.+.22*(x-61.)),vec2(2.05,.78))*cheek;
	// The nose catches light along one ridge. Keep the philtrum and lips
	// independent of the vertex normals controlling the cheek.
	float ridge = patch(vec2(p.x-l.x*4.,y-30.),vec2(3.5,8.));
	float tip = patch(vec2(p.x-l.x*4.,y-34.),vec2(2.1,2.4));
	skin += (ridge*.044+tip*.13)*cheek;
	float plane = smoothstep(17.,37.,y)*(1.-smoothstep(38.,46.,y));
	skin -= vec3(.050,.070,.062)*plane*patch(vec2(p.x+l.x*9.,0.),vec2(6.,1.))*cheek;
	// No nostrils: the underside is one soft plane that fades into the lip.
	skin -= vec3(.030,.066,.055)*patch(vec2(x,y-44.),vec2(9.,4.6))*cheek;
	float lip = patch(vec2(x,mouth),vec2(23.,5.25));
	skin = mix(skin,vec3(.82,.315,.25),lip*.82*cheek);
	skin -= vec3(.07,.09,.07)*patch(vec2(x-6.,mouth+3.),vec2(11.,2.4))*cheek;
	skin -= vec3(.09,.105,.09)*patch(vec2(x,mouth-9.),vec2(14.,3.6))*cheek;
	skin += .22*patch(vec2(p.x-3.,mouth-4.),vec2(5.,1.1))*cheek;
	// Art-directed shadow front, expressed in the rotating face frame.
	float edge = d + .13 + .12*cheek;
	edge -= .21*plane*abs(l.x)*patch(vec2(p.x+l.x*12.,0.),vec2(11.,1.));
	edge -= .19*eye*max(l.y,0.);
	float shade = 1.-smoothstep(-.015,.075,edge);
	if(cel){
		float turn = clamp(l.x,-1.,1.);
		float local = p.x*turn*.011 + .72*l.z - y*l.y*.005 + .13*blush;
		float under = smoothstep(78.,109.,y)*.32;
		float trace = mix(d,local,cheek*.90) + .12 - under;
		// Three planes for the cast shadow. Its tip stays at the bridge,
		// while the far corner travels with the light across the cheek.
		float h = y - 34.;
		float horizontal = -p.x*sign(turn);
		float wedge = max(max(-h-.8*horizontal-1., h-.44*horizontal-4.),
		                  max(horizontal-.32*h-13.*abs(turn),-horizontal-.6*h));
		float nose = (1.-smoothstep(-.45,.45,wedge))*cheek*abs(turn);
		float lit = smoothstep(-.029,.029,trace);
		skin *= mix(vec3(.843,.706,.717),vec3(1.,.99,.978),lit);
		skin -= vec3(.108,.167,.13)*nose;
		skin += vec3(.099,.12,.087)*patch(vec2(p.x-turn*6.,h+1.),vec2(2.5,4.))*cheek;
	}else{
		skin *= mix(vec3(.94,.78,.76),vec3(1.),smoothstep(-.65,.62,d));
		skin *= mix(vec3(1.),vec3(.858,.725,.71),shade);
	}
	if(fringe){
		float hairline = -55.+34.*smoothstep(20.,95.,x) + 48.*exp(-pow(abs(p.x+3.)/18.,2.));
		hairline += 12.*sin(.05*p.x)-l.x*6.;
		float contact = (1.-smoothstep(hairline-18.,hairline+19.,y))*.26;
		contact += .18*smoothstep(66.,95.,x)*(1.-smoothstep(8.,80.,y));
		if(cel) contact = .18*(1.-smoothstep(hairline-1.,hairline+1.,y));
		skin *= 1.-contact*vec3(.68,1.,.94);
	}
	return skin;
}

void fragment(){
	vec3 n = normalize(NORMAL);
	// The face has outward proxy normals, including at a grazing silhouette.
	if(part!=1 && dot(n,VIEW)<0.) n = -n;
	float d = dot(n,key);
	vec3 l = vec3(dot(side,light_dir),dot(cross(front,side),light_dir),dot(front,light_dir));
	float rim = pow(1.-clamp(dot(n,VIEW),0.,1.),4.);
	vec3 col = base;
	float s = sign(p.x);
	float shut = p.x > 0. ? blink.x : blink.y;
	if(part==1){
		col = complexion(n,d,l);
		col *= 1.-.20*rim;
	} else if(part==2 || part==3){
		float t = clamp((abs(p.x)-25.)/50.,0.,1.);
		float border = 3.5-5.1*t+pow(max(.0,sin(3.14159*t)),.78)*(-3.7+shut*10.6+(1.-shut)*look_y*4.);
		float upper = 1.-smoothstep(border-2.5,border+2.,p.y);
		if(part==3){
			if(length(UV*2.-1.)>1.) discard;
			col = gem(UV,upper,s,l);
		}else{
			col = mix(vec3(1.,.941,.876),vec3(.66,.506,.48),upper*.74);
			col -= vec3(.035,.20,.18)*pow(abs(t-.5)*2.,2.);
			col -= .063*(1.-abs(dot(VIEW,n)));
			float waterline = 3.5-5.1*t+6.8*pow(max(.0,sin(3.14159*t)),.78);
			col += .095*patch(vec2(t-.3,p.y-waterline+1.1),vec2(.1,.48));
		}
	} else if(part==4 && refined){
		col=neck_color(p,l,d,cel);
	} else if(part==4){
		float neck_shadow = 141. - .51*p.x*l.x - 14.*l.y - .007*p.x*p.x;
		float below = smoothstep(neck_shadow-2.,neck_shadow+1.,p.y);
		col = mix(vec3(.68,.36,.27),vec3(1.,.839,.71),below*(.73+.27*d));
	} else if(part==5){
		col *= .58+.44*smoothstep(-.16,.18,d);
		col += .045*sin(UV.x*410.)*smoothstep(.18,.95,d);
	} else if(part==6){
		col *= .74+.32*d;
		col += vec3(.37,.49,.57)*pow(max(0.,d),15.);
	} else if(part==7){
		// A folded rim over a softly shaded bowl. Only the canal is dark.
		col = mix(vec3(.900,.640,.560),vec3(.850,.560,.490),smoothstep(.42,.60,UV.y));
		col = mix(col, vec3(1.,.812,.718),smoothstep(.60,.72,UV.y));
		vec2 bowl = vec2(cos(UV.x*6.2831853),sin(UV.x*6.2831853))*UV.y;
		col -= vec3(.20,.22,.19)*patch(bowl-vec2(.20,.10),vec2(.20,.26));
		col += vec3(.13,.095,.08)*patch(bowl-vec2(-.48,.22),vec2(.16,.23));
		col += vec3(.09,.113,.09)*patch(bowl-vec2(.42,-.72),vec2(.38,.2));
	} else if(part==9){
		float phase = UV.x*6.2831853;
		float id = floor(UV.x);
		float offset = .5+.5*sin(id*5.61+1.3);
		float comb = sin(fract(UV.x)*3.14159);
		float grain = sin(phase*9.+offset)*.014+.009*sin(phase*19.);
		float stroke = .5+.5*cos(phase*6.+4.*id+UV.y*2.);
		float wisps = pow(stroke,14.)*smoothstep(.04,.46,comb);
		float along = phase+.25*sin(UV.y*9.);
		float crown = 1.-smoothstep(-72.,-8.,p.y);
		float band = p.y+80.+.12*p.x-6.*sin(p.x*.047)+6.*sin(p.x*.045+p.z*.053);
		float streak = pow(.5+.5*sin(phase*4.+.48*UV.y+id),16.);
		float sidefall = smoothstep(.05,.65,abs(n.x));
		float lit = cel ? smoothstep(.12,.16,d) : smoothstep(-.25,.49,d);
		float strand = pow(.5+.5*cos(along),2.);
		float depth = .5+.5*sin(7.*phase+.3*sin(UV.y*4.));
		col = mix(vec3(.058,.051,.083),vec3(.178,.148,.206),lit);
		col *= .805+grain+.068*strand+.05*depth+.1*offset+.055*comb;
		col *= 1.-.26*smoothstep(.875,1.,abs(fract(UV.x)*2.-1.));
		col += vec3(.023,.015,.021)*streak*sidefall*lit;
		float ink = .5+.5*sin(.113*p.x+.086*p.z+sin(phase));
		// Give each bank a separate glint that follows the roll of the lock.
		band += 24.*offset-10.-2.*depth-6.*comb;
		band += 15.*sin(.024*p.z+.028*p.x)*crown;
		float brush = 1.-smoothstep(1.5,4.9,abs(band)-3.3*ink-1.8*stroke);
		float sheen = cel ? brush*smoothstep(.08,.37,ink)*.69+.28*exp(-pow(abs(band)/29.,2.))
		                  : .75*exp(-pow(abs(band)/24.,2.))+.52*brush*comb;
		col += vec3(.14,.115,.14)*sheen*(.27+.73*lit)*(.17+.24*depth+.58*ink);
		float curl = smoothstep(19.,20.,id);
		float bounce = exp(-pow(abs(p.y-48.+.16*p.x+24.*offset)/27.,2.));
		col += vec3(.066,.048,.076)*bounce*comb*(strand+.56)*(.68+.42*lit);
		col += vec3(.019,.013,.023)*curl*comb*streak*(.25+lit);
		col += vec3(.083,.052,.074)*wisps*(.58*sheen+.44*bounce+.1)*(.38+.62*lit);
		col *= 1.-.24*smoothstep(25.,139.,p.y);
		float inner = smoothstep(26.,94.,p.y)*(1.-smoothstep(94.,146.,length(p.xz)));
		col *= 1.-.30*inner;
		col += vec3(.23,.115,.087)*max(.0,-n.x*key.x)*smoothstep(.25,.86,-d);
		col += vec3(.088,.06,.079)*smoothstep(.12,.86,UV.y)*(.6+.4*strand);
		col += vec3(.56,.21,.08)*pow(max(n.x,0.),4.)*(.225+.77*sunset)*(.35+.65*strand);
		float ridge = smoothstep(.71,1.,comb)*crown*(.4+.6*offset);
		float high = smoothstep(39.,40.,id)*(1.-.58*smoothstep(45.,46.,id));
		float gloss = smoothstep(.20,.62,UV.y) * (1.-smoothstep(.65,.94,UV.y));
		float crest = 1.-smoothstep(.06,.17,abs(UV.y-.29-.3*offset+.054*depth));
		col += vec3(.052,.039,.051)*ridge*(.4+lit*.6);
		col += vec3(.097,.076,.085)*high*gloss*(.23+.72*wisps+.32*comb)*(.52+.48*lit);
		col += vec3(.113,.087,.12)*high*crest*(.12+.31*comb+.58*streak)*lit;
		float fine = phase*3.1+sin(UV.y*7.4+id)*.95+UV.y*1.8;
		float trace = pow(.5+.5*cos(fine),23.) * smoothstep(.13,.45,comb);
		float feather = smoothstep(.26,.86,depth)*smoothstep(.18,.76,ink);
		col += vec3(.079,.052,.062)*crown*trace*(.13+.58*feather+.37*high)*(.4+.6*lit);
		col += vec3(.044,.034,.041)*crown*crest*feather*lit;
		col *= 1.-.08*crown*smoothstep(.8,1.,strand);
		col *= 1.-.72*clamp(UV2.x,0.,1.);
		col *= 1.-.26*rim;
		col = dyed(col);
	} else if(part==10){
		col *= .78+.22*d;
		col += .025*sin(240.*UV.x)+.012*cos(500.*UV.y);
		col *= mix(.62,1.,smoothstep(.013,.021,UV.x));
		col *= mix(.67,1.,smoothstep(.025,.04,UV.y));
	} else if(part==8){
		col = mix(base,vec3(.39,.22,.22),.40*smoothstep(.65,1.,UV.x));
	}
	float illum = (part==2 || part==3) ? .39 : smoothstep(-.3,.84,d);
	col *= mix(fill_color,light_color,illum);
	float graze = pow(max(0.,dot(n,normalize(vec3(.97,.21,-.15)))),4.);
	col += vec3(.71,.36,.16)*graze*sunset*(part==9 ? .71 : .96);
	col += vec3(.98,.58,.34)*rim*.29*max(d,0.)*smoothstep(.0,.3,dot(n,VIEW));
	ALBEDO = shown(col);
}

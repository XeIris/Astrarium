shader_type spatial;
render_mode unshaded, cull_disabled;

uniform int part;
uniform vec3 light_dir;
uniform vec3 light_color;
uniform vec3 fill_color;
uniform vec2 blink;
uniform float smile;
uniform bool fringe;
uniform float look_y;
uniform float look_x;
uniform float sunset;
uniform bool cel;
uniform sampler2D hair_depth : filter_linear, repeat_disable;
uniform vec2 corners;
uniform float part_lips;
uniform float iris_lift;
// Colour of the eyes relative to Terrace's amber.
uniform vec3 stain = vec3(1.);
#include "res://shaders/character/grade.gdshaderinc"

varying vec3 p;
varying vec3 key;
varying vec3 toward;
varying vec3 eye_view;

float spot(vec2 q,vec2 scale) {
	q /= scale;
	return exp(-dot(q,q));
}

float band(float x,float a,float b) {
	return 1.-smoothstep(a,b,abs(x));
}

float solid(vec2 q,float radius){
	float aa=clamp(fwidth(q.y)*.61,.012,.065);
	return 1.-smoothstep(radius-aa,radius+aa,length(q));
}

// Only the vertical terms of terrace.eye_plane change with the lift.
float eye_depth(float y){
	return -.17*y-.008*y*y;
}

#include "res://shaders/character/speech.gdshaderinc"

void vertex(){
	p=VERTEX*vec3(1.,-1.,1.)/.00076;
	float corner=p.x>0.?corners.x:corners.y;
	if(part==3){
		float d=eye_depth(p.y);
		p.y-=iris_lift;
		p.z+=eye_depth(p.y)-d;
	}else if(corner>0. && p.z>50. && (part==1 || part==12 || part==16)){
		// The cheek and lower lid rise together on the smiling side.
		float closed=p.x>0.?blink.x:blink.y;
		float lift=spot(vec2(abs(p.x)-54.,p.y-9.),vec2(18.,8.));
		p.y-=corner*1.45*lift*smoothstep(1.,6.,p.y)*(1.-closed);
		if(part==1){
			p.y-=corner*3.3*spot(vec2(abs(p.x)-37.,p.y-44.),vec2(18.,16.));
		}
	}
	if(speaking){
		if(part==20) lip_return(p,UV);
		else articulate(p,p.x>0.?blink.x:blink.y);
	}
	VERTEX=p*vec3(1.,-1.,1.)*.00076;
	vec3 side = MODEL_NORMAL_MATRIX[0], front = MODEL_NORMAL_MATRIX[2];
	toward=vec3(dot(side,light_dir),dot(cross(front,side),light_dir),dot(front,light_dir));
	key=mat3(VIEW_MATRIX)*light_dir;
	eye_view=transpose(mat3(MODELVIEW_MATRIX))*vec3(0.,0.,1.);
}

float fringe_mask(vec2 q){
	// A shallow cast from the actual bob occupies the forehead, anchored in head space.
	vec2 shadow=vec2(toward.x,-toward.y)*9.+vec2(0.,-4.);
	vec2 at=(q+shadow+vec2(128.,112.))/vec2(256.,192.);
	vec2 a=vec2(.004,.0053);
	float covered=0.;
	for(int i=-1;i<=1;i++){
		for(int j=-1;j<=1;j++){
			float z=255.*texture(hair_depth,at+vec2(float(i),float(j))*a).r;
			covered+=smoothstep(-4.,8.,z-p.z);
		}
	}
	return covered/9.;
}

vec3 complexion(float d,float lid){
	float x=abs(p.x),y=p.y;
	vec2 q=vec2(x,y);
	float face=smoothstep(15.,70.,p.z);
	float upperzone=spot(q-vec2(52.,-7.),vec2(36.,14.));
	float pad=speaking ? (p.x>0.?cheek_lift.x:cheek_lift.y) : 0.;
	float cheek=spot(q-vec2(57.,18.-pad*4.),vec2(32.,13.));
	float cheek2=spot(q-vec2(44.,34.),vec2(41.,23.));
	vec3 c=vec3(.996,.847,.755);
	c+=vec3(.016,.015,.015)*spot(q-vec2(14.,30.),vec2(60.,57.));
	c-=vec3(.016,.098,.072)*cheek*face+vec3(.005,.043,.032)*cheek2*face;
	c-=vec3(.068,.178,.145)*upperzone*face;
	c-=vec3(.13,.231,.165)*spot(q-vec2(74.,-2.),vec2(14.,7.5))*face;
	c-=vec3(.08,.155,.11)*spot(vec2(x-48.,y-lid+1.9),vec2(25.,4.))*face;
	c-=vec3(.018,.12,.086)*spot(q-vec2(11.,0.),vec2(12.,13.))*face;
	c-=vec3(.013,.058,.047)*spot(q-vec2(0.,35.),vec2(13.,10.))*face;
	c+=vec3(.02,.052,.06)*spot(q-vec2(42.,12.),vec2(14.,1.7))*face;
	c+=vec3(.045,.112,.125)*spot(vec2(x-60.,y-13.3+.16*(x-60.)+pad*2.8),vec2(2.7,.61))*face;
	c+=vec3(.052,.077,.072)*spot(vec2(x-63.2,y-12.1+pad*2.8),vec2(.85,.68))*face;
	// Threshold of the turning shadow is a designed curve at each facial height.
	float across=-p.x*sign(toward.x);
	float contour=77.-13.*spot(vec2(0.,y-3.),vec2(1.,19.))+6.*spot(vec2(0.,y-28.),vec2(1.,19.));
	contour-=.44*max(y-45.,0.);
	float high = smoothstep(.66,.995,toward.y);
	float threshold=contour+91.*(toward.z-.62);
	float side=threshold-across*abs(toward.x);
	side+=.15*(p.z-98.);
	// Keep the expression readable under a high key. The chin and
	// upper lids take the shadow independently of the mouth.
	float jaw_shadow = 101.-y-.0058*x*x+.09*p.x*toward.x;
	side=mix(side,min(jaw_shadow,side+8.),high);
	float edge=mix((d+.22)*77.,side,face*.95);
	float softness=cel ? 1.5 : mix(4.,11.,smoothstep(48.,104.,y));
	float lit=smoothstep(-softness,softness,edge);
	c-=high*face*vec3(.054,.082,.092)*(upperzone+.52*spot(q-vec2(1.,42.),vec2(8.,4.)));
	c*=mix(vec3(.859,.732,.734),vec3(1.),lit);
	c*=mix(vec3(.959,.899,.894),vec3(1.),smoothstep(-32.,34.,edge));
	float nose_y=y-34.5;
	float wedge=max(max(-nose_y-.67*across-1.9,nose_y-.23*across-2.4),
	                max(.24*nose_y+across-11.*abs(toward.x),-across-.68*nose_y));
	float nose=(1.-smoothstep(-.7,.8,wedge))*face;
	float side_nose = smoothstep(.18,.89,abs(toward.x));
	c-=vec3(.067,.096,.085)*nose*side_nose;
	c-=vec3(.033,.085,.072)*spot(vec2(p.x+7.*toward.x,nose_y),vec2(4.,7.1))*face;
	c+=vec3(.087,.118,.11)*spot(vec2(p.x-3.*toward.x,nose_y+.8),vec2(1.61,1.06))*face;
	c+=vec3(.067,.064,.063)*spot(vec2(p.x-3.*toward.x,nose_y+4.7),vec2(2.4,6.2))*face;
	// No nostrils. The underside is one soft plane, widest under the tip.
	c-=vec3(.056,.092,.090)*spot(q-vec2(0.,42.),vec2(5.2,2.1))*face;
	c*=1.-vec3(.063,.101,.103)*smoothstep(61.,130.,length(vec2(x,y*.88)));
	if(fringe && face>.01 && y<77.){
		float occ=fringe_mask(p.xy);
		float roots=1.-smoothstep(-46.,6.,y);
		c*=1.-vec3(.117,.206,.176)*face*occ*(.8+.2*lit+.31*high);
		c*=1.-vec3(.11,.16,.115)*roots*face;
	}
	return c;
}

vec3 lips(vec3 c){
	float x=abs(p.x),y=p.y;
	float front=smoothstep(64.,94.,p.z);
	float u=clamp(x/(23.9+2.*smile),0.,1.);
	float corner=p.x>0.?corners.x:corners.y;
	float line=y-68.+(2.85+smile*3.85)*pow(u,2.65);
	line+=4.6*corner*smoothstep(.04,.95,u);
	line-=part_lips*2.8*(1.-smoothstep(0.,.83,u));
	float paint=spot(vec2(x,line),vec2(17.,4.5));
	float topLip = line+2.75+.84*spot(vec2(x-4.,0.),vec2(4.2,1.));
	float edge = 1.-smoothstep(3.1,4.45,abs(topLip-.8)+.010*x*x);
	c=mix(c,vec3(.823,.346,.277),(paint*.65+.184*edge)*front);
	c-=vec3(.056,.084,.086)*spot(vec2(x-5.,line+1.35),vec2(8.,1.38))*front;
	c-=vec3(.058,.094,.092)*spot(vec2(x,line-7.2),vec2(9.,1.66))*front;
	c+=vec3(.09,.162,.162)*spot(vec2(p.x+2.,line-3.27),vec2(3.9,.54))*front;
	return c;
}

vec3 iris(vec2 uv,float upper,float s){
	vec2 disc=(uv*2.-1.)*vec2(s,1.);
	vec2 seek=vec2(look_x,look_y);
	vec2 view=eye_view.xy*vec2(1.,-1.);
	vec2 q=disc-(view-.28*seek)*.16*(1.-dot(disc,disc));
	float r=length(q),a=atan(q.y,q.x);
	vec3 night=vec3(.135,.065,.117);
	vec3 c=mix(vec3(.228,.111,.141),vec3(.795,.351,.058),smoothstep(-.5,.56,q.y));
	float ray=cos(a*21.+3.1*sin(4.*a)+r*3.)+cos(a*36.+sin(a*11.));
	c+=vec3(.108,.084,.055)*ray*band(r-.64,.04,.29)*.36;
	float pool=spot(q-vec2(0.,.67),vec2(.69,.355));
	c+=vec3(.221,.282,.139)*pool;
	float inside=length((q-vec2(0.,-.105))*vec2(1.23,1.));
	c=mix(c,vec3(.121,.046,.079),1.-smoothstep(.38,.43,inside));
	c+=vec3(.35,.135,.081)*band(inside-.429,.011,.058)*smoothstep(-.08,.46,q.y);
	c=mix(c,night,smoothstep(.75,.965,r));
	float glimmer=band(length((q-vec2(0.,.016))*vec2(.91,1.07))-.706,.016,.068);
	c+=vec3(.15,.118,.056)*glimmer*smoothstep(.23,.64,q.y);
	c*=stain;
	c=mix(c,night,upper*.48);
	vec2 h=disc-(.31*view+vec2(toward.x*.27,-toward.y*.23)-.23*seek);
	vec2 g=h-vec2(-.10,-.028);
	c+=vec3(.14,.125,.17)*spot(g,vec2(.47,.23));
	c+=vec3(.120,.102,.155)*band(g.y+.16*g.x+.41*g.x*g.x,.022,.07)*band(g.x,.25,.65);
	c+=vec3(.86,.90,.95)*solid(g*vec2(.90,1.),.130);
	c+=vec3(.86,.88,.88)*solid(g+vec2(.215,-.083),.041);
	c+=vec3(.66,.52,.32)*solid(q-vec2(.29,.54),.060);
	c+=vec3(.43,.31,.225)*solid(q-vec2(.466,.425),.029);
	return c;
}

void fragment(){
	vec3 n=normalize(NORMAL);
	if(part!=1 && dot(n,VIEW)<0.) n=-n;
	float d=dot(n,key);
	float x=abs(p.x),y=p.y;
	float s=sign(p.x);
	float shut=p.x>0.?blink.x:blink.y;
	float t=clamp((x-25.)/50.,0.,1.);
	float wave=pow(max(.0,sin(t*3.14159)),.78);
	float glance=look_y*(look_y>0.?4.8:2.8);
	float lid=3.5-5.1*t+wave*mix(-9.75+glance-.6*smile,6.55,shut);
	float upper=1.-smoothstep(lid+2.5,lid+7.,y);
	vec3 c;
	if(part==1){
		c=complexion(d,lid);
		if(speaking){
			if(p.z>80. && abs(p.x)<34. && y>48. && y<101.){
				vec4 opening=speaking_lips(c,p);
				if(opening.a<0.) discard;
				c=opening.rgb;
			}
			float cheek=p.x>0.?cheek_lift.x:cheek_lift.y;
			c-=vec3(.008,.072,.046)*cheek*spot(vec2(x-53.,y-19.),vec2(28.,16.));
		}else{
			c=lips(c);
		}
		float graze = 1.-clamp(dot(n,VIEW),0.,1.);
		c*=1.-.15*pow(graze,5.);
	} else if(part==3){
		if(length(UV*2.-1.)>1.)discard;
		c=iris(UV,upper,s);
	} else if(part==2){
		c=mix(vec3(1.,.946,.899),vec3(.565,.428,.474),upper*.79);
		c-=vec3(.08,.18,.17)*pow(abs(t-.48)*2.,2.);
	} else if(part==8){
		c=mix(vec3(.236,.121,.145),vec3(.375,.207,.188),smoothstep(.68,1.,UV.x));
	} else if(part==11){
		c=mix(vec3(.096,.061,.093),vec3(.233,.115,.13),.48*band(x-66.,1.,18.)+.38*UV.y);
		c+=vec3(.11,.067,.077)*spot(vec2(x-58.,y-lid+2.82),vec2(8.,.86));
	} else if(part==12){
		c=mix(vec3(.242,.102,.118),vec3(.68,.287,.207),.73*(1.-smoothstep(47.,78.,x)));
	} else if(part==13){
		c=vec3(.701,.397,.322);
	} else if(part==20){
		c=mix(vec3(.472,.148,.175),vec3(.235,.066,.113),smoothstep(0.,.57,UV.y));
	} else if(part==17){
		c=mix(vec3(.228,.073,.11),vec3(.404,.129,.15),UV.y);
	} else if(part==18){
		float visible=1.-smoothstep(.35,.5,abs(UV.x-.5));
		c=mix(vec3(.33,.089,.107),vec3(1.,.897,.825),visible*(.56+.44*diction.z));
		c*=.90+.10*UV.y;
	} else if(part==19){
		c=mix(vec3(.711,.26,.26),vec3(.33,.085,.117),smoothstep(.2,.84,UV.y));
		c*=1.-.4*abs(UV.x-.5);
	} else if(part==14){
		float u=x/(23.9+2.*smile);
		c=mix(vec3(.298,.121,.127),vec3(.792,.347,.278),.77*band(u-.41,.03,.36));
		float inside=part_lips*(1.-smoothstep(.34,.79,u));
		vec3 inner=mix(vec3(.244,.072,.105),vec3(.654,.253,.232),smoothstep(.32,.84,UV.y));
		inner+=vec3(.54,.46,.381)*band(UV.y-.209-.22*u*u,.028,.109);
		c=mix(c,inner,inside);
	} else {
		c=vec3(.58,.23,.205);
	}
	float illum=(part==2||part==3||part>=17)?.39:smoothstep(-.3,.84,d);
	c*=mix(fill_color,light_color,illum);
	float graze = pow(max(0.,dot(n,normalize(vec3(.97,.21,-.15)))),4.);
	if(part<17) c+=vec3(.58,.313,.149)*graze*sunset;
	ALBEDO=shown(c);
}

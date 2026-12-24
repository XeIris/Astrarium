shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/character/neck.gdshaderinc"
#include "res://shaders/character/grade.gdshaderinc"

uniform vec3 light_dir;
uniform vec3 light_color;
uniform vec3 fill_color;
uniform float sunset;
uniform bool cel;
uniform float eye_height;
uniform int fabric;
uniform float divider;

varying vec3 point;
varying vec3 surface_normal;
varying vec3 key;
varying vec3 toward;

void vertex(){
	// Skinning has already moved VERTEX. Keep seams and markings on the same fibres.
	point = vec3(UV2,(COLOR.r-.5)*.5);
	surface_normal = NORMAL;
	key = mat3(VIEW_MATRIX)*light_dir;
	toward = transpose(MODEL_NORMAL_MATRIX)*light_dir;
}

float spot(float x){
	return exp(-x*x);
}

void fragment(){
	if(divider>0. && SCREEN_UV.x>=divider) discard;
	vec3 n = normalize(NORMAL);
	if(dot(n,VIEW)<0.) n=-n;
	float d=dot(n,key);
	float rim=1.-max(0.,dot(n,VIEW));
	float direct=smoothstep(-.36,.94,d);
	float width=cel ? .022 : .09;
	float lit=.51*direct+.49*smoothstep(.13-width,.13+width,d);
	float x=abs(point.x), h=point.y;
	vec3 local=normalize(surface_normal);
	float front=smoothstep(.0,.67,local.z);
	float side=abs(local.x);
	vec3 col;
	if(fabric==0){
		// Shade stays a warm rose of the lit tone. A thin saturated band at
		// the turn stands in for light carried under the skin.
		col=mix(vec3(.872,.626,.574),vec3(1.,.848,.757),lit);
		col+=vec3(.030,-.030,-.040)*spot((d-.06)/.13);
		col+=vec3(.018,.026,.040)*smoothstep(.1,1.,local.y)*(1.-lit);
		vec3 p=vec3(point.x,eye_height-point.y,point.z)/.00076;
		col=mix(col,neck_color(p,toward,d,cel),smoothstep(1.328,1.37,h));
		float warm=spot((h-.451)/.066)+spot((h-1.06)/.044)*smoothstep(.148,.2,x);
		col-=vec3(.012,.053,.034)*(warm+.58*spot((h-.063)/.044));
		float u=x-.102;
		float cap=spot((h-.457)/.029)*spot(u/.028);
		float tendon=spot((h-.439)/.012)*spot((abs(u)-.018)/.009);
		float collar=spot((h-1.334-.12*x)/.007)*spot((x-.062)/.05);
		col-=vec3(.018,.064,.049)*(.61*cap+.54*tendon+.88*collar)*front;
		col+=vec3(.042,.064,.052)*spot((h-.467)/.012)*spot(u/.02)*front;
		col-=vec3(.02,.042,.024)*spot((h-.453-.22*u)/.008)*spot(u/.021)*max(-local.z,0.);
		float shin=spot((x-.104+(.32-h)*.063)/.015)*spot((h-.305)/.138);
		col+=vec3(.028,.041,.038)*shin*front;
		float instep=smoothstep(.04,.14,point.z)*(1.-smoothstep(.02,.1,h));
		col-=vec3(.01,.058,.035)*instep;
		if(h<.05){
			float nail=(1.-smoothstep(-.65,.65+fwidth(UV.y),UV.y))*smoothstep(.18,.62,local.y);
			col=mix(col,col*vec3(.985,.911,.936)+.045,nail);
			col+=vec3(.075,.079,.075)*nail*spot((UV.y+1.1)/.79);
		}
		col*=1.-.16*spot(h/.012);
		float ankle=spot((h-.067+.34*(x-.122))/.013)*spot((point.z+.012)/.019);
		col-=vec3(.01,.046,.03)*ankle*side;
		col-=vec3(.012,.033,.023)*front*spot((h-.954)/.007)*spot(x/.007);
		col*=1.-.19*spot(UV.x/8.);
		col*=1.-.13*spot((x-.165)/.027)*spot((h-1.236)/.068);
		col*=1.-.18*spot(x/.066)*spot((h-.68)/.099);
	}else{
		vec3 knit=vec3(.238,.244,.343);
		if(fabric==2) knit=vec3(.906,.848,.788);
		if(fabric==3) knit=vec3(.138,.134,.203);
		float diffuse=clamp(.5+.5*d,0.,1.);
		col=knit*mix(vec3(.48,.4,.52),vec3(1.08,1.04,1.),.57*lit+.43*diffuse);
		col*=1.-.18*max(-local.y,0.);
		float line=1.-smoothstep(.9,1.4+fwidth(UV.y),abs(UV.y-21.));
		col=mix(col,vec3(.89,.49,.248)*(.7+.3*lit),line);
		if(fabric==1){
			float panel=x-(h>1.0 ? .076+.031*spot((h-1.226)/.071) : .114+.023*spot((h-.752)/.106));
			col+=vec3(.066,.074,.096)*smoothstep(-.001,.001,panel)*(.5+.5*lit);
			float accent=smoothstep(.006,.007,panel)-smoothstep(.011,.012,panel);
			accent*=1.-smoothstep(.019,.02,abs(h-.715-.43*panel));
			col=mix(col,vec3(.92,.49,.205),accent*(.6+.4*lit));
			col*=1.-.28*spot(panel/.0012);
			float thread=1.-smoothstep(.00045,.00095+fwidth(panel),abs(panel-.003));
			col+=.104*thread*step(.0,sin(1370.*h));
			// The small orbit sits on the left, clear of the armhole.
			vec2 q=vec2(point.x-.061,h-1.255);
			float ring=abs(length(q)-.009);
			float orbit=abs(q.y-.28*q.x)+max(0.,abs(q.x)-.018);
			float ink=1.-smoothstep(.0005,.0012+fwidth(q.x),min(ring,orbit));
			col=mix(col,vec3(.99,.776,.467),ink*smoothstep(.04,.088,point.z));
		}
		float sheen=pow(max(0.,dot(n,normalize(key+VIEW))),10.);
		col+=vec3(.046,.044,.058)*sheen;
		col+=.026*smoothstep(.79,.94,side)*lit;
		col*=1.-.31*spot(UV.x/1.8);
	}
	col*=1.-.12*smoothstep(.72,1.,rim);
	col*=mix(fill_color,light_color,direct);
	col+=vec3(.63,.32,.135)*sunset*pow(max(0.,dot(n,normalize(vec3(.97,.21,-.15)))),4.);
	ALBEDO=shown(col);
}

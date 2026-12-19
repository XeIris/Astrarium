shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://tools/portrait/neck.gdshaderinc"

uniform bool refined;
uniform vec2 finger_curl;
uniform mat3 left_hand;
uniform mat3 right_hand;
uniform float divider;
uniform float eye_height;
uniform vec3 base;
uniform int finish;
uniform vec3 light_dir;
uniform vec3 light_color;
uniform vec3 fill_color;
uniform float sunset;
uniform bool cel;
varying vec3 key;
varying vec3 point;
varying vec3 toward;

// The glove, nail plates and hand use the same palm-local knuckle
// lines. Apply the curl in bind space and carry it through the wrist.
mat2 knuckle(float a){
	return mat2(vec2(cos(a),-sin(a)),vec2(sin(a),cos(a)));
}

void vertex(){
	point = vec3(COLOR.g-.5,2.*COLOR.r,COLOR.b-.5);
	float s = sign(point.x);
	float curl = s>0. ? finger_curl.x : finger_curl.y;
	if(curl>0. && abs(point.x)>.19 && point.y<.823){
		vec3 across = vec3(.825*s,0.,.565);
		vec3 axis = vec3(-.565*s,0.,.825);
		vec3 delta = point-vec3(.259*s,.812,.046);
		vec2 finger = vec2(dot(delta,across),delta.y);
		float thumb = smoothstep(.024,.041,dot(delta,axis))*smoothstep(.006,.027,-finger.x);
		float bend = curl*(1.-thumb);
		float end = .66*bend*smoothstep(.016,.044,-finger.y);
		float base_joint = .68*bend*smoothstep(-.009,.022,-finger.y);
		vec2 joint = vec2(0.,-.033);
		vec2 move = knuckle(base_joint)*(joint+knuckle(end)*(finger-joint))-finger;
		mat3 wrist = s>0. ? left_hand : right_hand;
		VERTEX += wrist*(across*move.x+vec3(0.,move.y,0.));
		vec3 n = transpose(wrist)*NORMAL;
		vec2 n2 = vec2(dot(across,n),n.y);
		vec2 change = knuckle(base_joint+end)*n2-n2;
		NORMAL = normalize(NORMAL+wrist*(across*change.x+vec3(0.,change.y,0.)));
	}
	key = mat3(VIEW_MATRIX)*light_dir;
	toward = transpose(MODEL_NORMAL_MATRIX)*light_dir;
}

// Fade the thread before it becomes smaller than a pixel on a distant figure.
float rib(float t){
	return sin(t*6.283185)*(1.-smoothstep(.22,.61,fwidth(t)));
}

void fragment(){
	if(SCREEN_UV.x<divider) discard;
	vec3 n = normalize(NORMAL);
	if(dot(n,VIEW)<0.) n = -n;
	float d = dot(n,key);
	float edge = 1.-max(0.,dot(n,VIEW));
	float light = smoothstep(-.16,.98,d);
	float step_width = cel ? .028 : .078;
	float plane = smoothstep(.43-step_width,.44+step_width,d);
	float lit = .52*light+.48*plane;
	float spec = max(0.,dot(n,normalize(key+VIEW)));
	float contact = clamp(UV2.x,0.,1.);
	float seam = UV2.y;
	float width = max(.25,fwidth(seam)*.65);
	float hem = 1.-smoothstep(.25,.9+width,seam);
	float thread = 1.-smoothstep(.1,.38+width,abs(seam-3.2));
	thread *= .59+.41*rib((UV.x+UV.y)/4.1);
	float weave = .6*rib((UV.x+UV.y)*.94)+.32*rib((UV.x-UV.y)*1.38);
	vec3 shadow = mix(vec3(.575,.49,.545),vec3(.73,.64,.65),light);
	vec3 col = base*mix(shadow,vec3(1.015,.996,1.),lit);
	col += vec3(.022,.019,.032)*pow(spec,9.);
	if(finish==1){
		// Webbing holds a narrow crosswise sheen.
		col += .027*rib(UV.y*.68)+.017*rib(UV.x*.82);
		col += vec3(.069,.057,.038)*pow(spec,17.);
	} else if(finish==2){
		float streak = smoothstep(.77,.83,spec);
		col = base*(.42+.31*light+.43*streak);
		col += vec3(.91,.92,.98)*(.46*pow(spec,42.)+.23*pow(edge,3.));
		col += .23*smoothstep(.22,.27,n.y);
	} else if(finish==3){
		col += .042*pow(edge,2.)+.10*pow(spec,17.);
	} else if(finish==4){
		col = base*(.61+.28*lit);
	} else if(finish==5 && refined && point.y>1.2){
		vec3 p=vec3(point.x,eye_height-point.y,point.z)/.00076;
		col=neck_color(p,toward,d,cel);
	} else if(finish==5){
		float shade = smoothstep(1.465,1.474,point.y+.38*point.x*key.x);
		float collar = smoothstep(1.38,1.436,point.y)*(1.-smoothstep(1.442,1.47,point.y));
		col = mix(base*vec3(.82,.59,.59),base,lit);
		col *= mix(vec3(1.),vec3(.67,.427,.386),shade);
		col *= 1.-.105*collar;
	} else if(finish==6){
		col += .043*rib(UV.x*.41);
	} else if(finish==7){
		col = base*(.52+.41*lit)+vec3(.14,.21,.22)*smoothstep(.12,.17,n.y+n.x*.25);
	} else {
		col += .027*weave;
		float side = smoothstep(.55,.94,abs(n.x));
		float bounce = max(-n.y,0.)*smoothstep(-.8,.26,d);
		col += vec3(.075,.039,.021)*bounce;
		col += vec3(.038,.045,.065)*side*(.32+.68*light);
		col += .008*rib((UV.y+UV.x)*.53);
		float seam_shadow = 1.-smoothstep(.2,5.6,seam);
		col *= 1.-.074*seam_shadow;
	}
	col += .085*thread;
	col *= 1.-.33*hem;
	col *= mix(fill_color,light_color,light);
	col *= 1.-.54*contact;
	if(finish==0){
		col *= .92+.08*smoothstep(.18,.88,point.y);
		col *= 1.-.12*exp(-pow(abs(point.y-1.042)/.053,2.));
	}
	col *= 1.-.30*smoothstep(.75,1.,edge);
	float graze = pow(max(0.,dot(n,normalize(vec3(.97,.21,-.15)))),5.);
	col += vec3(.69,.35,.18)*graze*(.083+.80*sunset)*(1.-contact);
	ALBEDO = pow(clamp(col,vec3(.001),vec3(1.)),vec3(2.2));
}

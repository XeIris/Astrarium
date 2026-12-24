shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/character/neck.gdshaderinc"
#include "res://shaders/character/grade.gdshaderinc"

uniform bool refined;
uniform float divider;
uniform float eye_height;
uniform vec3 base;
// Colour of the trim relative to the suit's own orange.
uniform vec3 tint = vec3(1.);
uniform int finish;
uniform vec3 light_dir;
uniform vec3 light_color;
uniform vec3 fill_color;
uniform float sunset;
uniform bool cel;
#include "res://shaders/character/swing.gdshaderinc"
// Slope along each axis of the cut and shade, baked from the drafted surface.
// The second map holds the folds of a bent joint, and in alpha the share of
// the first that a bend leaves.
uniform sampler2D folds : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D flexed : repeat_disable, filter_linear_mipmap_anisotropic;
const float SLOPE = .8;
// Bend of each knee, hip, elbow and shoulder, left then right, 0 to 1.
uniform float bend[8];
varying vec2 cut;
varying float closed;
varying vec3 key;
varying vec3 point;
varying vec3 toward;

void vertex(){
	cut = CUSTOM0.xy;
	int zone = int(CUSTOM0.z+.5);
	float height = 2.*COLOR.r;
	VERTEX += swing(CUSTOM0.zw)+press(CUSTOM0.zw,COLOR.rgb,NORMAL);
	closed = 0.;
	if(zone==2 || zone==3) closed = mix(bend[zone-2],bend[zone],smoothstep(.63,.73,height));
	if(zone>=4) closed = mix(bend[zone],bend[zone+2],smoothstep(1.17,1.25,height));
	point = vec3(COLOR.g-.5,2.*COLOR.r,COLOR.b-.5);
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
	vec3 fold_map = texture(folds,cut).xyz*2.-1.;
	vec4 flex_map = texture(flexed,cut);
	fold_map = fold_map*mix(1.,flex_map.a,closed)+(flex_map.xyz*2.-1.)*closed;
	vec2 sx = dFdx(cut), sy = dFdy(cut);
	float area = sx.x*sy.y-sx.y*sy.x;
	if(abs(area)>1e-14){
		// The cut has no stored tangents. Its axes follow the skinned surface.
		vec3 px = dFdx(VERTEX), py = dFdy(VERTEX);
		vec3 along = (px*sy.y-py*sx.y)*sign(area), across = (py*sx.x-px*sy.x)*sign(area);
		along = normalize(along-n*dot(n,along));
		across = normalize(across-n*dot(n,across));
		n = normalize(n+(FRONT_FACING ? SLOPE : -SLOPE)*(fold_map.x*along+fold_map.y*across));
	}
	if(dot(n,VIEW)<0.) n = -n;
	float d = dot(n,key);
	float edge = 1.-max(0.,dot(n,VIEW));
	float light = smoothstep(-.16,.98,d);
	float step_width = cel ? .022 : .060;
	// A second, lower step separates cloth turned away from the light from
	// cloth facing down, so the shaded side still shows its form.
	float plane = smoothstep(.36-step_width,.37+step_width,d);
	float deep = 1.-smoothstep(-.42-step_width,-.40+step_width,d+.18*n.y);
	float lit = .52*light+.48*plane;
	float spec = max(0.,dot(n,normalize(key+VIEW)));
	float contact = clamp(UV2.x+fold_map.z,0.,1.);
	float seam = UV2.y;
	float width = max(.25,fwidth(seam)*.65);
	float hem = 1.-smoothstep(.25,.9+width,seam);
	float thread = 1.-smoothstep(.1,.38+width,abs(seam-3.2));
	thread *= .59+.41*rib((UV.x+UV.y)/4.1);
	float weave = .6*rib((UV.x+UV.y)*.94)+.32*rib((UV.x-UV.y)*1.38);
	vec3 shadow = mix(vec3(.640,.565,.640),vec3(.770,.690,.725),light);
	shadow *= 1.-.13*deep;
	vec3 hue = base*tint;
	vec3 col = hue*mix(shadow,vec3(1.03,1.012,1.005),lit);
	col += vec3(.022,.019,.032)*pow(spec,9.);
	if(finish==1){
		// Webbing holds a narrow crosswise sheen.
		col += .027*rib(UV.y*.68)+.017*rib(UV.x*.82);
		col += vec3(.069,.057,.038)*pow(spec,17.);
	} else if(finish==2){
		float streak = smoothstep(.77,.83,spec);
		col = hue*(.42+.31*light+.43*streak);
		col += vec3(.91,.92,.98)*(.46*pow(spec,42.)+.23*pow(edge,3.));
		col += .23*smoothstep(.22,.27,n.y);
	} else if(finish==3){
		col += .042*pow(edge,2.)+.10*pow(spec,17.);
	} else if(finish==4){
		col = hue*(.61+.28*lit);
	} else if(finish==5 && refined && point.y>1.2){
		vec3 p=vec3(point.x,eye_height-point.y,point.z)/.00076;
		col=neck_color(p,toward,d,cel);
	} else if(finish==5){
		float shade = smoothstep(1.465,1.474,point.y+.38*point.x*key.x);
		float collar = smoothstep(1.38,1.436,point.y)*(1.-smoothstep(1.442,1.47,point.y));
		col = mix(hue*vec3(.82,.59,.59),hue,lit);
		col *= mix(vec3(1.),vec3(.67,.427,.386),shade);
		col *= 1.-.105*collar;
	} else if(finish==6){
		col += .043*rib(UV.x*.41);
	} else if(finish==7){
		col = hue*(.52+.41*lit)+vec3(.14,.21,.22)*smoothstep(.12,.17,n.y+n.x*.25);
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
	// A shaded hollow takes the tone of the cloth's own shadow. Plain
	// darkening turns the light canvas olive.
	if(finish==0){
		vec3 hollow = hue*vec3(.655,.555,.625)*mix(fill_color,light_color,.4);
		float fold = smoothstep(.15,.15+max(.09,fwidth(contact)),contact);
		col = mix(col,hollow,min(.86,.74*contact+.30*fold));
	}else col *= 1.-.40*contact-.07*smoothstep(.17,.22,contact);
	if(finish==0){
		col *= .92+.08*smoothstep(.18,.88,point.y);
		col *= 1.-.12*exp(-pow(abs(point.y-1.042)/.053,2.));
	}
	col *= 1.-.30*smoothstep(.75,1.,edge);
	float graze = pow(max(0.,dot(n,normalize(vec3(.97,.21,-.15)))),5.);
	col += vec3(.69,.35,.18)*graze*(.083+.80*sunset)*(1.-contact);
	ALBEDO = shown(col);
}

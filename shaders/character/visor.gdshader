shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never;
// The helmet's glass: clear in front of her face, brighter toward its rim, with the
// sky and a window's worth of light painted on as two soft bands.
#include "res://shaders/character/grade.gdshaderinc"
uniform vec3 base = vec3(.62,.76,.84);
uniform vec3 light_dir;
uniform vec3 light_color = vec3(1.);
uniform vec3 fill_color = vec3(1.);
// 1 with the gold sun shield down, for a helmet with nobody in it.
uniform float shield = 0.;
varying vec3 key;

// What the shield mirrors: night above, a band of sunrise at the horizon, dark ground.
vec3 dawn(vec3 r){
	// The horizon stands low in the glass, since the shield tips toward the ground.
	float h = r.y+.34+.08*sin(3.*r.x+1.);
	vec3 sky = mix(vec3(.94,.50,.22),vec3(.10,.10,.23),smoothstep(.02,.34,h));
	sky = mix(mix(vec3(.05,.04,.075),vec3(.17,.12,.16),smoothstep(-.7,-.05,h)),sky,smoothstep(-.04,.02,h));
	return sky+vec3(.75,.42,.16)*smoothstep(.10,.0,abs(h-.05))*smoothstep(-.5,.6,r.x);
}

void vertex(){
	key = mat3(VIEW_MATRIX)*light_dir;
}

void fragment(){
	vec3 n = normalize(NORMAL);
	float edge = 1.-clamp(dot(n,VIEW),0.,1.);
	float spec = max(dot(n,normalize(key+VIEW)),0.);
	vec3 r = reflect(-VIEW,n);
	float slant = r.x*.72+r.y*.52;
	float band = smoothstep(.50,.56,slant)*smoothstep(.80,.74,slant);
	band += .55*smoothstep(.85,.88,slant)*smoothstep(.96,.93,slant);
	float glow = .60*pow(edge,2.6)+.16*band+.85*pow(spec,90.);
	vec3 paint = mix(base*mix(fill_color,light_color,.5),vec3(1.)*light_color,clamp(.45*band+pow(spec,60.),0.,1.));
	vec3 mirror = dawn(mat3(INV_VIEW_MATRIX)*r)*mix(vec3(1.),light_color,.4)*(.80+.5*edge);
	mirror += vec3(1.,.88,.66)*(.10*band+.9*pow(spec,120.));
	ALBEDO = shown(mix(paint,mirror,shield));
	ALPHA = mix(clamp(.045+glow,0.,.92),1.,shield);
}

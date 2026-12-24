shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never;
// The helmet's glass: clear in front of her face, brighter toward its rim, with the
// sky and a window's worth of light painted on as two soft bands.
#include "res://shaders/character/grade.gdshaderinc"
uniform vec3 base = vec3(.62,.76,.84);
uniform vec3 light_dir;
uniform vec3 light_color = vec3(1.);
uniform vec3 fill_color = vec3(1.);
varying vec3 key;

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
	ALBEDO = shown(paint);
	ALPHA = clamp(.045+glow,0.,.92);
}

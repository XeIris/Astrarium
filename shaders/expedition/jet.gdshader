shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Water thrown up from a nozzle and falling back: broken into drops the higher it is. v runs up its skin.
#include "wind.gdshaderinc"
uniform sampler2D weave : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D skin : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 1.;
varying float die;
varying float up;
// 1 on what falls, round the jet itself.
varying float falls;

void vertex(){
	die = MODEL_MATRIX[3].x*.37+MODEL_MATRIX[3].z*.71;
	up = VERTEX.y;
	falls = step(.030+.030*up,length(VERTEX.xz));
	VERTEX.xz *= 1.+.12*sin(TIME*7.+up*9.+die*5.);
	// The wind takes the drops the further the longer they are up.
	VERTEX.xz += (inverse(mat3(MODEL_MATRIX))*vec3(crescent_air.x,0.,crescent_air.y)).xz*up*up*.012*(1.+falls);
	VERTEX.y *= 1.+.06*sin(TIME*2.3+die*3.)+.03*sin(TIME*5.9+die*7.);
}

void fragment(){
	float a = texture(skin,vec2(UV.x*2.3+die,UV.y*.55-TIME*1.5)).r, b = texture(skin,vec2(UV.x*6.1-die,UV.y*1.7-TIME*2.1)).r;
	float drops = smoothstep(.50,.95,a*b*4.*(1.1-.25*up));
	ALPHA = mix(.16+.50*drops,.30*drops*smoothstep(0.,.25,up),falls);
	ALBEDO = vec3(.60,.65,.68);
	ROUGHNESS = .4;
	BACKLIGHT = vec3(.25);
}

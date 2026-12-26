shader_type spatial;
// The island's open country (sim/expedition/country.gd): a flat piece of grid lifted to the baked
// heights, and what covers them.
#define COUNTRY
#define WOODS_FROM 420.
#define WOODS_FULL 1500.
uniform sampler2D tall : filter_nearest, repeat_disable;
// Woods, dry ground, bare ground and the water's reach.
uniform sampler2D covers : filter_linear, repeat_disable;
uniform float step_ = 64.;
// Which point of the grid this piece's own corner is.
instance uniform vec2 corner = vec2(0.);
// How open the water by it is to the swell (sea.gdshader): there the shore is sand.
uniform sampler2D open_ : filter_linear, repeat_disable, hint_default_black;
varying vec4 cover;
varying float surf_;
#include "res://shaders/expedition/land.gdshaderinc"

float tall_(ivec2 k){
	return texelFetch(tall,clamp(k,ivec2(0),textureSize(tall,0)-1),0).r;
}

void vertex(){
	ivec2 k = ivec2(corner+vec2(VERTEX.x,-VERTEX.z)/step_+.5);
	VERTEX.y = tall_(k);
	NORMAL = normalize(vec3(tall_(k-ivec2(1,0))-tall_(k+ivec2(1,0)),2.*step_,tall_(k+ivec2(0,1))-tall_(k-ivec2(0,1))));
	cover = textureLod(covers,(vec2(k)+.5)/vec2(textureSize(covers,0)),0.);
	surf_ = textureLod(open_,(vec2(k)+.5)/vec2(textureSize(open_,0)),0.).r;
	p = vec3(float(k.x)*step_,VERTEX.y,-float(k.y)*step_);
	at = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	up = NORMAL;
}

shader_type spatial;
// Shallow water that runs along UV.x over a stony bed (`sheet`). A pool has no way it runs: speed 0.
#include "rain.gdshaderinc"
uniform sampler2D skin : filter_linear_mipmap, repeat_enable;
uniform sampler2D weave : filter_linear_mipmap, repeat_enable;
uniform sampler2D sheet : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float speed = .22;
uniform vec3 bed : source_color = vec3(.30,.27,.21);
varying vec2 q;

void vertex(){
	q = VERTEX.xz;
}

void fragment(){
	float t = TIME;
	vec2 a = texture(weave,vec2(UV.x*.7-t*speed*.7,UV.y*.9)).rg-.5, b = texture(weave,vec2(UV.x*1.7-t*speed*1.3+.3,UV.y*1.5+t*.03)).rg-.5;
	vec2 k = a+.6*b;
	vec3 stones = texture(sheet,q*.55+k*.05).rgb*2.;
	ALBEDO = stones*bed*.45;
	// Its axes are the surface's own, along the run and across it.
	NORMAL = normalize(NORMAL+(TANGENT*k.x-BINORMAL*k.y)*(speed>0. ? .55 : .16));
	vec3 w = (INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
	vec2 ring = rings(w.xz,TIME)*crescent_rain.z*under_sky(w)*smoothstep(.05,.008,length(fwidth(w.xz)))*.55;
	NORMAL = normalize(NORMAL+(VIEW_MATRIX*vec4(ring.x,0.,ring.y,0.)).xyz);
	ROUGHNESS = .05;
	SPECULAR = .5;
}

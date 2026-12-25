shader_type spatial;
#include "rain.gdshaderinc"
// Shallow water over dark stone, stirred by the wind and by the rain.
uniform sampler2D skin : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weave : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 1.;
uniform vec3 deep : source_color = vec3(.10,.13,.13);
global uniform vec4 crescent_air;
varying vec3 p;

void vertex(){
	p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment(){
	vec2 go = vec2(crescent_air.x,crescent_air.y);
	vec3 a = texture(weave,p.xz*.55+go*TIME*.012).rgb*2.-1., c = texture(weave,p.zx*.83-go.yx*TIME*.017).rgb*2.-1.;
	vec2 k = (a.xy+c.xy)*(.05+.02*length(go));
	if(crescent_rain.z>.001) k += rings(p.xz,TIME)*crescent_rain.z*smoothstep(.05,.008,length(fwidth(p.xz)))*.55;
	NORMAL = normalize(NORMAL+(VIEW_MATRIX*vec4(k.x,0.,k.y,0.)).xyz);
	ALBEDO = deep*(.8+.4*texture(skin,p.xz*.31).g);
	ROUGHNESS = .05;
	SPECULAR = .5;
}

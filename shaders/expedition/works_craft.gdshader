shader_type spatial;
render_mode cull_disabled;
// A craft's own material (CraftModel) in the assembly hall's light.
#include "works_hall.gdshaderinc"
uniform vec4 albedo : source_color = vec4(1.);
uniform sampler2D colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D worn : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform float rough = 1.;
uniform float metal = 0.;

void vertex(){
	at_ = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment(){
	vec3 c = albedo.rgb*texture(colour,UV).rgb;
	vec3 r = texture(worn,UV).rgb;
	vec3 up = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	ALBEDO = c;
	ROUGHNESS = clamp(rough*r.g,.05,1.);
	METALLIC = metal*r.b;
	NORMAL_MAP = texture(relief,UV).rgb;
	AO = gloom(at_);
	AO_LIGHT_AFFECT = 0.;
	EMISSION = c*lamps(at_,up);
}

#include "works_light.gdshaderinc"

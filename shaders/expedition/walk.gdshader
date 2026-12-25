shader_type spatial;
// Gravel rolled into its own fines (green_gravel). UV.y is how far in from the kerb, m.
uniform sampler2D skin : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weave : filter_linear_mipmap_anisotropic, repeat_enable;
// Slow noise in blue, the lawn's.
uniform sampler2D slow : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(.55,.52,.47);
uniform vec3 fines : source_color = vec3(.60,.56,.49);
#include "rain.gdshaderinc"
varying vec2 q;

void vertex(){
	q = VERTEX.xz;
}

void fragment(){
	float broad = texture(slow,q*.043).b, mid = texture(slow,q.yx*.21+.4).b;
	vec2 u = q, v = vec2(q.x*.6-q.y*.8,q.x*.8+q.y*.6)*.83+.21;
	float which = smoothstep(.42,.58,texture(slow,q*.33+.1).b);
	vec4 a = mix(texture(skin,u),texture(skin,v),which);
	vec3 n = mix(texture(weave,u),texture(weave,v),which).rgb;
	// Feet pack the middle hard and push the loose stones out to the kerb.
	float in_ = UV.y+.7*(mid-.5);
	float trod = smoothstep(.55,1.6,in_)*smoothstep(.30,.62,broad+.25*(mid-.5));
	float buried = trod*smoothstep(.62,.22,a.a);
	vec3 c = tint*a.rgb*2.;
	c = mix(c,fines*mix(.94,1.06,mid),buried*.72);
	c *= 1.+.30*(broad-.5)+.16*(mid-.5);
	// Dust and leaf mould lie against the kerb.
	c *= mix(.72,1.,smoothstep(.0,.16,UV.y));
	// Still damp where the night's dew has run together.
	float damp = smoothstep(.66,.80,1.-broad+.30*(.5-mid))*(1.-.6*a.a);
	c *= 1.-.38*damp;
	float flat_ = 1.-.62*buried;
	vec3 normal = normalize((VIEW_MATRIX*MODEL_MATRIX*vec4((n.r*2.-1.)*flat_*.75,1.,(n.g*2.-1.)*-flat_*.75,0.)).xyz);
	float rough = .90-.42*damp;
	soak((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,vec3(0.,1.,0.),.50+1.1*(broad-.5)+2.2*(mid-.5)+.16*(a.a-.5),.75*(1.-damp),VIEW_MATRIX,c,rough,normal);
	ALBEDO = c;
	NORMAL = normal;
	ROUGHNESS = rough;
	SPECULAR = .35;
	AO = .70+.30*a.a;
	AO_LIGHT_AFFECT = .3;
}

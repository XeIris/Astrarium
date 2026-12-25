shader_type spatial;
// The floor of a pine garden: moss (pine_moss) with the needles that fall on it (pine_litter, `sheet`).
// COLOR.r is how much litter lies there, COLOR.g how near a path's edge it is.
uniform sampler2D skin : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weave : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sheet : filter_linear_mipmap_anisotropic, repeat_enable;
#include "rain.gdshaderinc"
varying vec2 q;

void vertex(){
	q = VERTEX.xz;
}

void fragment(){
	float broad = texture(skin,q*.031).g, mid = texture(skin,q.yx*.137+.3).g;
	vec2 u = q*.625, v = vec2(q.x*.6-q.y*.8,q.x*.8+q.y*.6)*.41+.2;
	float which = smoothstep(.40,.60,texture(skin,q*.21+.6).g);
	vec3 moss = mix(texture(skin,u),texture(skin,v),which).rgb*2.;
	vec3 n = mix(texture(weave,u),texture(weave,v),which).rgb-.5;
	vec3 needles = mix(texture(sheet,q*1.1),texture(sheet,v*2.3),which).rgb*2.;
	float lies = smoothstep(.35,.75,COLOR.r+1.1*(mid-.5)+.9*(broad-.5)-.25*(moss.g-1.));
	vec3 green = mix(vec3(.070,.105,.022),vec3(.135,.150,.040),smoothstep(.36,.62,broad*.6+mid*.4));
	vec3 c = mix(moss*green,needles*vec3(.120,.080,.050),lies);
	// Feet and rain leave a dark line of fines beside a path.
	float edge = COLOR.g*smoothstep(.2,.6,COLOR.g+.8*(mid-.5));
	c = mix(c,needles.ggg*vec3(.135,.115,.090),edge*.8);
	c *= .86+.5*(broad-.35);
	vec3 normal = normalize(NORMAL+(VIEW_MATRIX*vec4(n.r*2.4,0.,-n.g*2.4,0.)).xyz*mix(1.,.5,lies));
	float rough = .94;
	if(crescent_rain.x+crescent_rain.w>.001) soak((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz),.72+2.*(broad-.35)+.4*(mid-.5),.45,VIEW_MATRIX,c,rough,normal);
	ALBEDO = c;
	NORMAL = normal;
	ROUGHNESS = rough;
	SPECULAR = .18;
	AO = clamp(.55+.45*moss.g,.3,1.);
	AO_LIGHT_AFFECT = .3;
}

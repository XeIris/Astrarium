shader_type spatial;
// Shallow water in a stone basin, in the place's metres: the tiles under it, bent by the ripples that go out from
// where the jets come down.
#include "rain.gdshaderinc"
#include "wind.gdshaderinc"
uniform sampler2D weave : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D skin : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 1.;
uniform vec3 tint : source_color = vec3(.25,.42,.42);
// The jets: x, z, how far apart, and how many a side.
uniform vec4 jets = vec4(0.,0.,3.,3.);
varying vec3 p;

void vertex(){
	p = VERTEX;
}

void fragment(){
	float t = TIME;
	vec3 a = texture(weave,p.xz*.34+vec2(.021,.013)*t).rgb, b = texture(weave,p.zx*.57+vec2(-.028,.019)*t).rgb;
	vec3 there = (INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
	vec2 ring = rings(there.xz,TIME)*crescent_rain.z*under_sky(there)*smoothstep(.05,.008,length(fwidth(there.xz)))*.55;
	vec2 slope = (a.xy+b.xy-1.)*(.13+.02*length(crescent_air.xy))+ring;
	vec2 near = p.xz-jets.xy-jets.z*clamp(round((p.xz-jets.xy)/jets.z),-(jets.w-1.)*.5,(jets.w-1.)*.5);
	float r = length(near);
	slope += near/max(r,.02)*sin(r*19.-t*9.)*.20*exp(-r*1.5);
	vec3 eye = normalize(p-(inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).xyz);
	vec2 floor_ = p.xz+eye.xz/max(-eye.y,.2)*.18+slope*.5;
	vec2 g = abs(fract(floor_*5.)-.5), w = fwidth(p.xz*5.);
	float joint = max(smoothstep(.46-w.x,.47,g.x),smoothstep(.46-w.y,.47,g.y))*(1.-smoothstep(.2,.7,max(w.x,w.y)));
	vec2 id = floor(floor_*5.);
	float die = fract(sin(dot(id,vec2(12.9898,78.233)))*4375.85);
	float light = pow(clamp(texture(skin,floor_*.45+slope).r*texture(skin,floor_.yx*.61-slope+t*.02).r*3.4,0.,1.6),3.);
	ALBEDO = tint*(.72+.42*die)*(1.-.45*joint)*(.8+.5*light)*exp(-.10/max(-eye.y,.12)*vec3(1.4,.5,.45));
	NORMAL = normalize((VIEW_MATRIX*MODEL_MATRIX*vec4(-slope.x,1.,-slope.y,0.)).xyz);
	ROUGHNESS = .14;
	SPECULAR = .5;
	float foam = smoothstep(.42,.06,r+.25*(a.b-.5));
	ALBEDO = mix(ALBEDO,vec3(.62,.66,.67),foam*.75);
	ROUGHNESS = mix(ROUGHNESS,.6,foam);
}

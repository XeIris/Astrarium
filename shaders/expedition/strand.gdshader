shader_type spatial;
// Sand in the place's metres: loose and trodden above, firm and dark where the waves have been, a line of weed and
// shells between, and the swell's last reach over it.
#include "rain.gdshaderinc"
uniform sampler2D skin : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weave : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 2.4;
uniform vec3 tint : source_color = vec3(.62,.54,.42);
uniform float water = -5.2;
varying vec3 p;

float cell(vec2 q){
	vec3 a = fract(q.xyx*vec3(.1031,.103,.0973));
	a += dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}

void vertex(){
	p = VERTEX;
}

void fragment(){
	float far = length(CAMERA_POSITION_WORLD-(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz);
	vec2 q = p.xz/tile;
	vec3 grain = texture(skin,q).rgb*2.;
	vec3 r = texture(weave,q).rgb, wide = texture(weave,q.yx*.137+.3).rgb;
	float broad = texture(weave,q*.031).b-.5, mid = wide.b-.5;
	float high = p.y-water;
	// How far the last wave came up, and how far the tide did.
	float reach = .17+.13*sin(TIME*.55+broad*24.+p.z*.05)+.5*broad+.12*mid;
	float tide = .95+1.1*broad+.18*mid;
	float damp = 1.-smoothstep(tide-.12,tide+.22,high);
	float wet = 1.-smoothstep(reach-.02,reach+.34,high);
	vec3 c = tint*mix(vec3(1.),grain,1.2)*(1.+.55*broad+.30*mid);
	c *= mix(vec3(1.),vec3(.60,.58,.56),damp)*mix(1.,.62,wet);
	// What the tide left: weed in clots along its line, and shells scattered about it.
	float off_ = (high-tide-.10)/.13, line = exp(-off_*off_);
	float clot = texture(skin,q*vec2(1.9,1.1)+.37).g*2.*texture(weave,q*3.1).b;
	float weed = smoothstep(.52,.66,clot*.62+line*.42)*smoothstep(.06,.5,line);
	c = mix(c,vec3(.055,.045,.022)*(.6+grain.r*.6),weed*.92);
	vec2 at = p.xz*7., id = floor(at);
	float die = cell(id);
	vec2 off = fract(at)-.5-.5*(vec2(cell(id+7.),cell(id+19.))-.5);
	float size = mix(.05,.16,cell(id+31.));
	float shell = step(1.-.30*line-.012,die)*(1.-smoothstep(size*.75,size,length(off*vec2(1.,1.5))))*(1.-smoothstep(9.,22.,far));
	c = mix(c,mix(vec3(.60,.55,.48),vec3(.42,.28,.22),cell(id+53.)),shell*.9);
	float foam = smoothstep(reach-.22,reach-.02,high)*(1.-smoothstep(reach-.02,reach+.05,high))*smoothstep(.40,.62,wide.r*.5+r.b*.5);
	c = mix(c,vec3(.62,.61,.59),foam*.85);
	vec3 normal;
	float rough;
	// Feet leave nothing where the water has been.
	float loose = mix(1.,.10,damp)*exp(-far*.02);
	vec2 k = (r.xy*2.-1.)*loose+(wide.xy*2.-1.)*.5*mix(1.,.25,damp);
	normal = normalize(NORMAL+(VIEW_MATRIX*MODEL_MATRIX*vec4(k.x,0.,-k.y,0.)).xyz*.75);
	rough = mix(mix(.95,.72,damp),.16,wet*(1.-foam)*(1.-weed));
	// Rain goes straight through sand and leaves no pools.
	if(crescent_rain.x+crescent_rain.w>.001) soak((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz),1.,1.-damp,VIEW_MATRIX,c,rough,normal);
	ALBEDO = c;
	NORMAL = normal;
	ROUGHNESS = rough;
	SPECULAR = mix(.25,.5,damp);
	AO = clamp(.55+.45*r.b*2.-.35*weed*(1.-clot),.3,1.);
	AO_LIGHT_AFFECT = .3;
}

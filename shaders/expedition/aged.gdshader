shader_type spatial;
// What stands on a pad: the flights' own shapes, which have no UVs, in the campus's tiles. Each face is laid
// in the shape's own metres from the side it looks to, in pours or plates, and rain and rust have run down it.
#include "finish.gdshaderinc"
#include "rain.gdshaderinc"
// Width and height of a pour or a plate, m, none where it is 0, and the line between two.
uniform vec2 slab = vec2(0.);
uniform float joint = .02;
uniform vec3 fill : source_color = vec3(.12);
// What rain has left down a face, and what shows where a coat has gone; a is how much.
uniform vec4 runs : source_color = vec4(.10,.09,.08,.5);
uniform vec4 rust : source_color = vec4(.26,.11,.05,0.);
// Laid on other ground: how many steps nearer the eye, as shaders/flight/decal.gdshader has it.
uniform float lift = 0.;
// It is not drawn over this height: a road that ends where the deck of slabs begins.
uniform float under = 1e4;
varying vec3 p;
varying vec3 up;
varying vec3 sky;
varying flat vec2 own;

float cell(vec2 q){
	vec3 a = fract(q.xyx*vec3(.1031,.103,.0973));
	a += dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}

void vertex(){
	p = VERTEX;
	up = NORMAL;
	sky = mat3(MODEL_MATRIX)*NORMAL;
	turn = NORMAL;
	// Pieces that are alike are not worn alike.
	own = vec2(cell(floor(MODEL_MATRIX[3].xz*2.)),cell(floor(MODEL_MATRIX[3].zy*2.)+7.));
	POSITION = PROJECTION_MATRIX*vec4((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz*(1.-2e-4*lift),1.);
}

void fragment(){
	if(p.y>under) discard;
	vec3 ax = abs(up);
	vec3 t = ax.y>.6 ? vec3(1.,0.,0.) : (ax.x>ax.z ? vec3(0.,0.,1.) : vec3(1.,0.,0.));
	vec3 b = ax.y>.6 ? vec3(0.,0.,1.) : vec3(0.,1.,0.);
	vec2 q = vec2(dot(p,t),dot(p,b));
	float mine = own.x, cut = 0., below = 9.;
	vec2 edge = vec2(0.);
	if(slab.x>0.){
		vec2 at = q/slab, id = floor(at), in_ = fract(at)-.5;
		vec2 gap = (.5-abs(in_))*slab, aa = max(fwidth(q)*.8,vec2(.0005));
		vec2 line = (1.-smoothstep(vec2(joint),vec2(joint)+aa,gap))*min(vec2(1.),2.*joint/aa);
		cut = max(line.x,line.y);
		mine = cell(id+own*31.);
		edge = sign(in_)*(1.-smoothstep(vec2(joint),vec2(joint*2.5),gap))*step(aa,vec2(joint*3.))*.4;
		below = (.5-in_.y)*slab.y;
	}
	mat4 view = VIEW_MATRIX*MODEL_MATRIX;
	vec3 tv = normalize((view*vec4(t,0.)).xyz), bv = normalize((view*vec4(b,0.)).xyz);
	vec3 albedo, normal;
	float rough, slow;
	lay(q+own*9.+mine*3.,NORMAL,tv,bv,vec4(1.,1.,mine,1.),albedo,rough,normal,slow);
	normal = normalize(normal+tv*edge.x+bv*edge.y);
	float side = 1.-smoothstep(.45,.85,abs(sky.y));
	vec2 r = vec2(q.x+own.x*17.,p.y);
	float broad = texture(weave,vec2(r.x*.19,r.y*.013+own.y)).b, thin = texture(weave,vec2(r.x*.83+.4,r.y*.037)).b;
	float wet = smoothstep(.47,.63,broad*.62+thin*.38)*side*runs.a;
	albedo = mix(albedo,albedo*runs.rgb*2.,wet);
	float gone = 0.;
	if(rust.a>0.){
		float patch_ = texture(weave,q*.117+own).b*.55+texture(weave,q*.51+.3).b*.45;
		// Most of it is under a seam, where water stands, and it runs from there.
		float seam = exp(-below*1.1)*smoothstep(.42,.60,thin)*side;
		gone = smoothstep(.66-.14*rust.a,.72-.10*rust.a,patch_+.16*seam)*min(rust.a*1.6,1.);
		albedo = mix(albedo,rust.rgb*(.7+.7*patch_),gone);
		albedo = mix(albedo,albedo*mix(vec3(1.),rust.rgb*2.6,.6),seam*rust.a*.7);
	}
	// Dust and lichen lie on what is level.
	albedo *= mix(vec3(1.),vec3(.88,.87,.81),smoothstep(.6,.9,sky.y)*.7);
	albedo = mix(albedo,fill*(1.+slow),cut*.85);
	rough = mix(rough,.9,max(cut,gone))-.06*wet;
	if(crescent_rain.x+crescent_rain.w>.001){
		vec3 w = (INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
		soak(w,normalize(sky),.5+2.4*slow+.3*cut,smoothstep(.25,.80,gloss)*(1.-metal),VIEW_MATRIX,albedo,rough,normal);
	}
	ALBEDO = albedo;
	ROUGHNESS = clamp(rough,.05,1.);
	METALLIC = metal*(1.-max(gone,cut));
	SPECULAR = spec;
	NORMAL = normal;
	AO = 1.-.5*cut;
	AO_LIGHT_AFFECT = .3;
}

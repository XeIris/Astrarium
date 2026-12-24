shader_type spatial;
render_mode unshaded;
#include "res://shaders/expedition/dawn.gdshaderinc"
// The sea is drawn round the camera's place: `middle` is where that is on the island's own
// map, whose waves stay put as a train goes by, and `home` turns this place to its axes.
uniform vec2 middle = vec2(0.);
uniform mat3 home = mat3(1.);
// A square of sea (green_ripple): its slopes and crests, and its height and old foam.
uniform sampler2D weave : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D skin : filter_linear_mipmap_anisotropic, repeat_enable;
// Heights of the ground on the island's map: round the terrace, along the shore below it and under the
// headland, and where each lies.
uniform sampler2D bed : filter_linear, repeat_disable;
uniform vec4 bed_at = vec4(0.,0.,1.,1.);
uniform sampler2D strand : filter_linear, repeat_disable;
uniform vec4 strand_at = vec4(0.,0.,1.,1.);
uniform sampler2D head : filter_linear, repeat_disable;
uniform vec4 head_at = vec4(0.,0.,1.,1.);
uniform float level = -5.2;
varying vec3 at;
varying vec2 p;

void vertex(){
	at = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	p = VERTEX.xz+middle;
}

// How deep it is, m, as far as the maps know.
float depth_(vec2 q){
	float best = -40.;
	vec2 u = (q-bed_at.xy)/bed_at.zw, v = (q-head_at.xy)/head_at.zw, w = (q-strand_at.xy)/strand_at.zw;
	if(clamp(w,.01,.99)==w) best = textureLod(strand,w,0.).r;
	else if(clamp(u,0.,1.)==u) best = textureLod(bed,u,0.).r;
	if(clamp(v,0.,1.)==v) best = max(best,textureLod(head,v,0.).r);
	return level-best;
}

const float PIERS[8] = {-8.2,-3.,2.4,7.8,14.,20.,26.,32.};

// How far from the nearest of the terrace's piers, m.
float pier(vec2 q){
	float best = 9.;
	for(int i = 0; i<8; i++){
		vec2 z = i<4 ? vec2(-6.2,0.) : vec2(-12.2,-5.);
		float x = max(abs(q.x-PIERS[i])-.6,0.);
		best = min(best,length(vec2(x,max(min(abs(q.y-z.x),abs(q.y-z.y))-.6,0.))));
	}
	return best;
}

void fragment(){
	vec3 eye = home*(CAMERA_POSITION_WORLD-at);
	float far = length(eye);
	vec3 v = eye/far;
	float t = TIME;
	// Three trains of waves that cross, of sizes with no common measure. What is too fine for its
	// distance is not drawn but only roughens the mirror.
	mat2 a = mat2(vec2(.906,.423),vec2(-.423,.906)), b = mat2(vec2(.819,-.574),vec2(.574,.819));
	vec2 p1 = a*p, p2 = b*p;
	vec3 big = texture(weave,p1/73.+vec2(-.022,.004)*t).rgb, some = texture(weave,p2/21.7+vec2(-.050,.011)*t).rgb, fine = texture(weave,p1.yx/6.1+vec2(.030,-.085)*t).rgb;
	float k2 = exp(-far*.0030), k3 = exp(-far*.020);
	vec2 slope = ((big.rg*2.-1.)*a*.11+(some.rg*2.-1.)*b*.15*k2+(fine.gr*2.-1.)*a*.13*k3)*vec2(1.,-1.);
	slope *= .25+.75*exp(-far*.0011);
	float rough = .035+.115*(1.-k2)+.03*(1.-k3);
	vec3 n = normalize(vec3(-slope.x,1.,-slope.y));
	vec3 r = reflect(-v,n);
	// Facets turned away are hidden behind the ones before them, so a level look sees the sky higher up.
	r.y = abs(r.y)+rough*.55;
	r = normalize(r);
	float fresnel = .02+.98*pow(1.-clamp(dot(v,n)+rough*.35,0.,1.),5.);
	float rise = texture(skin,p1/73.+vec2(-.022,.004)*t).r-.5;
	float deep = depth_(p);
	vec3 body = mix(vec3(.008,.036,.062),vec3(.014,.074,.092),clamp(.5+2.2*rise+.8*slope.x,0.,1.));
	float shoal = exp(-max(deep,0.)*.42);
	body = mix(body,vec3(.060,.170,.140),shoal*.85);
	body = mix(body,vec3(.150,.125,.090),exp(-max(deep,0.)*1.9)*.8);
	vec3 water = mix(body,dawn(r)*.88,fresnel);
	// The sun's own light, off whatever share of the facets lies at the right slope to send it here.
	vec3 s = normalize(sun_dir), h = normalize(v+s);
	vec2 want = -h.xz/h.y, off = want-(-vec2(n.x,n.z)/n.y)*-1.;
	float width = rough*rough*1.4+.0007;
	float glint = exp(-dot(off,off)/(2.*width))/(6.283*width)*(.02+.98*pow(1.-max(dot(h,v),0.),5.));
	water += vec3(2.1,1.24,.62)*min(glint*.30,9.);
	// Foam: at the land's edge and in the lines that run in to it, round the piers, and on a few crests.
	vec2 old = texture(skin,p2/5.3+vec2(.012,.02)*t).gb;
	float lace = old.x*.75+.55*texture(skin,p1/13.1-vec2(.01,.016)*t).g;
	float wash = 0.;
	if(deep<4.){
		float line = sin(deep*2.6+t*.55+5.*big.b+3.*rise+.13*(p.x+p.y));
		wash = smoothstep(.62,1.,line)*exp(-max(deep-.2,0.)*.75)*.8+smoothstep(.42,.02,deep+.6*rise);
	}
	if(p.x>-12. && p.x<36. && p.y>-16. && p.y<4.) wash = max(wash,smoothstep(.75,.0,pier(p)+.5*rise+.12*sin(t*.9+p.x))*.9);
	wash += smoothstep(.5,.95,some.b)*smoothstep(.60,.80,rise+.5)*.7*k2;
	wash = min(wash,1.);
	float foam = wash*smoothstep(1.02-wash*.74,1.40-wash*.74,lace+.18);
	water = mix(water,vec3(.60,.50,.50),foam*.9);
	ALBEDO = mix(water,dawn(normalize(vec3(-v.x,.012,-v.z))),1.-exp(-far*.00042));
}

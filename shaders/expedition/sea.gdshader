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
// The sun's or the moon's light on it, the daylight there is for the water itself, and how high the wind has it.
uniform vec3 ray = vec3(2.1,1.24,.62);
uniform vec3 daylight = vec3(1.);
uniform float chop = 1.;
// The same for the area she is in or nearest to, in that area's own metres, and how the map's become those;
// and the island's whole country, which knows only where the shallows are.
uniform sampler2D near_bed : filter_linear, repeat_disable;
uniform vec4 near_at = vec4(0.,0.,1.,1.);
uniform vec3 near_x = vec3(0.,0.,-9.);
uniform vec3 near_z = vec3(0.,0.,-9.);
uniform float near_level = -5.2;
uniform sampler2D tall : filter_linear, repeat_disable;
uniform vec3 country_x = vec3(0.,0.,-9.);
uniform vec3 country_z = vec3(0.,0.,-9.);
// How open the water is to the swell, on the same grid, and how far the fine part of the sheet is from `middle`.
uniform sampler2D open_ : filter_linear, repeat_disable, hint_default_black;
uniform vec2 shift = vec2(0.);
varying vec3 at;
varying vec2 p;
varying vec2 tilt;

// How deep it is, m, as far as the maps know.
float depth_(vec2 q){
	float best = -40.;
	vec2 u = (q-bed_at.xy)/bed_at.zw, v = (q-head_at.xy)/head_at.zw, w = (q-strand_at.xy)/strand_at.zw;
	if(clamp(w,.01,.99)==w) best = textureLod(strand,w,0.).r;
	else if(clamp(u,0.,1.)==u) best = textureLod(bed,u,0.).r;
	if(clamp(v,0.,1.)==v) best = max(best,textureLod(head,v,0.).r);
	if(best>-40.) return level-best;
	vec2 n = (vec2(dot(q,near_x.xy)+near_x.z,dot(q,near_z.xy)+near_z.z)-near_at.xy)/near_at.zw;
	if(clamp(n,.02,.98)==n) return near_level-textureLod(near_bed,n,0.).r;
	vec2 c = vec2(dot(q,country_x.xy)+country_x.z,dot(q,country_z.xy)+country_z.z);
	if(clamp(c,0.,1.)!=c) return 40.;
	// In the triangles that country.gd draws, so that the water knows where it meets them.
	vec2 g = c*vec2(textureSize(tall,0))-.5;
	ivec2 i = clamp(ivec2(floor(g)),ivec2(0),textureSize(tall,0)-2);
	vec2 f = g-vec2(i);
	float ne = texelFetch(tall,i+ivec2(1,0),0).r, sw = texelFetch(tall,i+ivec2(0,1),0).r;
	bool near = f.x+f.y<=1.;
	float own = texelFetch(tall,near ? i : i+1,0).r;
	if(!near) f = 1.-f.yx;
	return level-(own+f.x*(ne-own)+f.y*(sw-own));
}

float swell_(vec2 q){
	vec2 c = vec2(dot(q,country_x.xy)+country_x.z,dot(q,country_z.xy)+country_z.z);
	return clamp(c,0.,1.)!=c ? 0. : textureLod(open_,c,0.).r;
}

float dice(float n){ return fract(sin(n*127.1)*43758.5453); }

// The swell over ground that shelves: how high the water stands there above the still sea, how much of it is foam, how
// far up the beach the last wave has run, and how far through its time that is. `d` is the still depth.
// A wave runs as fast as the root of its depth, so its crests lie along the lines of equal depth, close up as they come in
// and stand up. In water no deeper than a wave is high it breaks, and goes on in as a bore.
const float EVERY = 8.5;
vec4 surf(vec2 q, float d, float sw, float t){
	float slow = sin(q.x*.011+1.3*sin(q.y*.007))*sin(q.y*.013+q.x*.004);
	float ph = t/EVERY+.45*slow+2.*sqrt(max(d,0.))/(.045*3.13*EVERY);
	float n = floor(ph+.5), u = ph-n;
	float high = sw*(.66+.70*min(chop,1.8))*(.60+.60*dice(n)+.22*sin(q.x*.021+q.y*.017+n*2.1));
	float most = .72*max(d,0.)+.05;
	float h = min(high,most)*smoothstep(-.15,.35,d), steep = smoothstep(.42,1.05,high/most), broke = smoothstep(.80,1.10,high/most);
	float front = mix(.32,.055,steep), s = clamp(u<0. ? 1.+u/front : 1.-u/.47,0.,1.);
	float off = smoothstep(11.,6.,d);
	float y = h*(mix(s*s*(3.-2.*s),s*s,step(0.,u)*steep)-.25)*off;
	// Up the beach fast, and back more slowly.
	float turn = t/EVERY+.45*slow, v = fract(turn);
	float run = sw*(.26+.26*min(chop,1.8))*(.55+.6*dice(floor(turn)))*(v<.2 ? sin(v*7.854) : pow(1.-(v-.2)/.8,1.4));
	y += run*smoothstep(1.3,0.,d);
	float foam = broke*off*(u>0. ? exp(-u*EVERY/2.6) : smoothstep(-front*1.1,-front*.3,u));
	float film = run+d;
	foam = max(foam,smoothstep(.13,.03,film)*step(d,.35)*smoothstep(1.,.45,v)*min(sw*3.,1.));
	return vec4(y,foam,run,v);
}

void vertex(){
	VERTEX.xz += shift;
	p = VERTEX.xz+middle;
	tilt = vec2(0.);
	vec2 from = abs(VERTEX.xz-shift);
	float fine = smoothstep(118.,96.,max(from.x,from.y));
	float sw = fine>0. ? swell_(p) : 0.;
	if(sw>.02){
		float d = depth_(p);
		if(d<11. && d>-2.5){
			float y = surf(p,d,sw,TIME).x;
			vec2 e = vec2(.9,0.);
			tilt = vec2(surf(p+e.xy,depth_(p+e.xy),sw,TIME).x-y,surf(p+e.yx,depth_(p+e.yx),sw,TIME).x-y)/e.x*fine;
			VERTEX.y += y*fine;
		}
	}
	at = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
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
	slope *= (.25+.75*exp(-far*.0011))*min(chop,1.9);
	slope -= clamp(tilt,vec2(-1.2),vec2(1.2));
	float rough = .035+.115*(1.-k2)+.03*(1.-k3);
	vec3 n = normalize(vec3(-slope.x,1.,-slope.y));
	vec3 r = reflect(-v,n);
	// Facets turned away are hidden behind the ones before them, so a level look sees the sky higher up.
	r.y = abs(r.y)+rough*.55;
	r = normalize(r);
	float fresnel = .02+.98*pow(1.-clamp(dot(v,n)+rough*.35,0.,1.),5.);
	float rise = texture(skin,p1/73.+vec2(-.022,.004)*t).r-.5;
	float deep = depth_(p), sw = deep<11. ? swell_(p) : 0.;
	vec4 surge = sw>.02 ? surf(p,deep,sw,t) : vec4(0.);
	deep += surge.z*smoothstep(1.3,0.,deep);
	vec3 body = mix(vec3(.008,.036,.062),vec3(.014,.074,.092),clamp(.5+2.2*rise+.8*slope.x,0.,1.));
	float shoal = exp(-max(deep,0.)*.42);
	body = mix(body,vec3(.060,.170,.140),shoal*.85);
	body = mix(body,vec3(.150,.125,.090),exp(-max(deep,0.)*1.9)*.8);
	// The light comes through a crest just before it breaks.
	body += vec3(.010,.060,.050)*smoothstep(.25,.9,surge.x)*(1.-surge.y);
	vec3 water = mix(body*daylight,dawn(r)*.88,fresnel);
	// The sun's own light, off whatever share of the facets lies at the right slope to send it here.
	vec3 s = normalize(sun_dir), h = normalize(v+s);
	vec2 want = -h.xz/h.y, off = want-(-vec2(n.x,n.z)/n.y)*-1.;
	float width = rough*rough*1.4+.0007;
	float glint = exp(-dot(off,off)/(2.*width))/(6.283*width)*(.02+.98*pow(1.-max(dot(h,v),0.),5.));
	water += ray*min(glint*.30,9.);
	// Foam: at the land's edge and in the lines that run in to it, round the piers, and on a few crests.
	vec2 old = texture(skin,p2/5.3+vec2(.012,.02)*t).gb;
	float lace = old.x*.75+.55*texture(skin,p1/13.1-vec2(.01,.016)*t).g;
	float wash = 0.;
	if(deep<4.){
		float line = sin(deep*2.6+t*.55+5.*big.b+3.*rise+.13*(p.x+p.y));
		wash = smoothstep(.62,1.,line)*exp(-max(deep-.2,0.)*.75)*.8*(1.-min(sw*2.5,1.))+smoothstep(.42,.02,deep+.6*rise)*(1.-.75*min(sw*2.5,1.));
	}
	if(p.x>-12. && p.x<36. && p.y>-16. && p.y<4.) wash = max(wash,smoothstep(.75,.0,pier(p)+.5*rise+.12*sin(t*.9+p.x))*.9);
	wash = max(wash,surge.y);
	wash += smoothstep(.5,.95,some.b)*smoothstep(.60-.10*max(chop-1.,0.),.80-.14*max(chop-1.,0.),rise+.5)*.7*max(k2,.35*max(chop-1.,0.));
	wash = min(wash,1.);
	float foam = wash*smoothstep(1.02-wash*.74,1.40-wash*.74,lace+.18);
	water = mix(water,vec3(.60,.50,.50)*daylight,foam*.9);
	ALBEDO = mix(water,dawn(normalize(vec3(-v.x,.012,-v.z))),1.-exp(-far*.00042));
}

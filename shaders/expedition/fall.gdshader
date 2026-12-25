shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords;
// Rain or snow round the eye (sim/expedition/skies.gd): one box of it, laid again and again, so the eye is always in the
// middle and each drop falls through the place. INSTANCE_CUSTOM is a drop's lot. None is drawn under a roof.
global uniform sampler2D crescent_roofs : filter_nearest, repeat_disable;
global uniform vec4 crescent_roof_at;
global uniform vec4 crescent_air;
uniform vec3 box = vec3(16.,10.,16.);
// How far it has fallen, m, how fast it falls, and how much of it there is.
uniform float fallen = 0.;
uniform float speed = 8.;
uniform float amount = 1.;
uniform bool flake = false;
uniform vec3 tone = vec3(.6);
// The ground by her feet, for what is not in the map of roofs.
uniform float foot = 0.;
// A car's roof, or no size at all.
uniform mat4 hood = mat4(1.);
uniform vec3 hood_size = vec3(0.);
varying float show;

void vertex(){
	vec4 lot = INSTANCE_CUSTOM;
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 way = vec3(crescent_air.x,-speed,crescent_air.y)/speed;
	vec3 at = lot.xyz*box+way*fallen*(flake ? .75+.5*lot.w : .9+.2*lot.w);
	if(flake) at += vec3(sin(fallen*.9+lot.w*40.),0.,cos(fallen*.7+lot.x*50.))*.35;
	at = eye+mod(at-eye,box)-box*.5;
	float far = distance(at,eye);
	vec2 u = (at.xz-crescent_roof_at.xy)*crescent_roof_at.zw;
	float top = clamp(u,0.,1.)==u ? texture(crescent_roofs,u).r : -1e4;
	show = step(lot.w,amount)*step(max(top,foot-6.),at.y)*smoothstep(.35,1.2,far)*smoothstep(box.x*.5,box.x*.32,far);
	vec3 under = (hood*vec4(at,1.)).xyz;
	if(abs(under.x)<hood_size.x && abs(under.z)<hood_size.z && under.y<hood_size.y) show = 0.;
	vec3 to = normalize(eye-at);
	if(flake){
		vec3 side = normalize(cross(vec3(0.,1.,0.),to));
		VERTEX = at+(side*VERTEX.x+cross(to,side)*VERTEX.y)*mix(.010,.022,lot.w)*step(.01,show);
	} else {
		vec3 long_ = normalize(way), side = normalize(cross(long_,to));
		// No thinner than a pixel, but fainter for it.
		float wide = max(.0016,far*.0009);
		show *= min(.0016/wide*2.2,1.);
		VERTEX = at+(side*VERTEX.x*wide-long_*VERTEX.y*(.20+.16*lot.w))*step(.0005,show);
	}
}

void fragment(){
	float round_ = flake ? smoothstep(1.,.3,length(UV*2.-1.)) : 1.;
	ALBEDO = tone;
	ALPHA = clamp(show*round_*(flake ? .9 : .60*(1.-abs(UV.y*2.-1.))),0.,1.);
	FOG = vec4(0.);
}

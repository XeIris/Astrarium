shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords;
// Where the drops land round the eye: little crowns that open and are gone, on the ground or on a roof's top.
global uniform sampler2D crescent_roofs : filter_nearest, repeat_disable;
global uniform vec4 crescent_roof_at;
uniform float side = 13.;
uniform float amount = 1.;
uniform vec3 tone = vec3(.6);
uniform float foot = 0.;
varying float show;

void vertex(){
	vec4 lot = INSTANCE_CUSTOM;
	vec3 eye = CAMERA_POSITION_WORLD;
	float beat = TIME*2.6+lot.w*17., age = fract(beat);
	vec2 at = (lot.xy+fract(floor(beat)*vec2(.618,.414)*(1.+lot.z)))*side;
	at = eye.xz+mod(at-eye.xz,side)-side*.5;
	vec2 u = (at-crescent_roof_at.xy)*crescent_roof_at.zw;
	float top = clamp(u,0.,1.)==u ? texture(crescent_roofs,u).r : -1e4;
	float far = distance(vec3(at.x,foot,at.y),eye);
	show = step(lot.z,amount)*step(top,foot+.05)*(1.-age)*smoothstep(side*.5,side*.3,far);
	float r = .012+.034*age;
	VERTEX = vec3(at.x+VERTEX.x*r,foot+VERTEX.y*(.045*sin(age*3.14)+.004),at.y+VERTEX.z*r)*step(.001,show)+(1.-step(.001,show))*vec3(at.x,-1e4,at.y);
}

void fragment(){
	ALBEDO = tone;
	ALPHA = clamp(show*(1.-UV.y)*.65,0.,1.);
}

shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Where a drop has just landed: a little crown that opens and is gone. Each stands on the ground at its own spot
// (Skies._land). INSTANCE_CUSTOM is when it began, when it ends, and its lot. None is drawn under a roof.
global uniform sampler2D crescent_roofs : filter_nearest, repeat_disable;
global uniform vec4 crescent_roof_at;
uniform float clock = 0.;
uniform float amount = 1.;
uniform vec3 tone = vec3(.6);
varying float show;

void vertex(){
	vec4 lot = INSTANCE_CUSTOM;
	vec3 at = MODEL_MATRIX[3].xyz;
	float age = (clock-lot.x)/max(lot.y-lot.x,.01), far = distance(at,CAMERA_POSITION_WORLD);
	vec2 u = (at.xz-crescent_roof_at.xy)*crescent_roof_at.zw;
	float top = clamp(u,0.,1.)==u ? textureLod(crescent_roofs,u,0.).r : -1e4;
	show = step(lot.z,amount)*step(top,at.y+.05)*step(0.,age)*clamp(1.-age,0.,1.)*smoothstep(9.,5.5,far);
	float r = (.012+.034*clamp(age,0.,1.))*step(.001,show);
	VERTEX = vec3(VERTEX.x*r,.006+VERTEX.y*(.045*sin(clamp(age,0.,1.)*3.14)+.004)*step(.001,show),VERTEX.z*r);
}

void fragment(){
	ALBEDO = tone;
	ALPHA = clamp(show*(1.-UV.y)*.65,0.,1.);
}

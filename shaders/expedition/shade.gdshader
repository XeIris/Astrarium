shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
// The soft dark a body leaves on the floor under lamps that throw no shadow. INSTANCE_CUSTOM.r is how dark.
varying flat float deep;

void vertex(){
	deep = INSTANCE_CUSTOM.r;
}

void fragment(){
	float r = length(UV*2.-1.);
	float f = smoothstep(1.,.0,r);
	ALBEDO = vec3(1.-deep*f*f*(1.6-.6*f));
}

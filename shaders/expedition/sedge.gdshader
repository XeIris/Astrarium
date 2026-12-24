shader_type spatial;
render_mode cull_disabled;
// Blades of sedge in a planter: dark at the root, straw at a few tips. COLOR.b is the clump's number.
uniform vec3 low : source_color = vec3(.13,.18,.09);
uniform vec3 high : source_color = vec3(.42,.47,.22);
uniform vec3 dry : source_color = vec3(.58,.50,.32);
uniform vec2 span = vec2(.47,.42);
varying float tall;

void vertex(){
	tall = clamp((VERTEX.y-span.x)/span.y,0.,1.);
}

void fragment(){
	float mine = COLOR.b;
	vec3 c = mix(low,high,smoothstep(0.,.7,tall)*(.6+.6*fract(mine*7.)));
	c = mix(c,dry,smoothstep(.55,1.,tall)*fract(mine*13.)*.7);
	ALBEDO = c*mix(.45,1.,COLOR.r);
	ROUGHNESS = .62;
	SPECULAR = .3;
	BACKLIGHT = c*.5*tall;
	if(!FRONT_FACING) NORMAL = -NORMAL;
}

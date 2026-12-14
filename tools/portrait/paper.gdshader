shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float evening;
void vertex(){
	POSITION = vec4(VERTEX.xy * 2., 0.00001, 1.);
}

void fragment(){
	vec2 xy = SCREEN_UV;
	float rad = length((xy-vec2(.48,.4))*vec2(1.16,1.));
	vec3 paper = mix(vec3(.96,.918,.863),vec3(.664,.609,.604),smoothstep(.02,.95,rad));
	vec3 sky = mix(vec3(.155,.195,.325),vec3(.72,.55,.54),smoothstep(.08,1.17,xy.y));
	sky += vec3(.33,.163,.05)*exp(-7.*length((xy-vec2(1.,.64))*vec2(.54,1.)));
	vec3 tone = mix(paper,sky,evening);
	ALBEDO = pow(tone,vec3(2.2));
}

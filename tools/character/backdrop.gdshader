shader_type spatial;
render_mode unshaded, cull_disabled;
void vertex(){
	POSITION = vec4(VERTEX.xy*2.,0.00001,1.);
}
uniform float floor_y;
uniform float stride;
void fragment(){
	vec2 pos = SCREEN_UV - vec2(0.5,0.4);
	vec3 sky = mix(vec3(.075,.105,.18),vec3(.43,.52,.65),1.0-smoothstep(.05,.86,length(pos)));
	vec2 foot = SCREEN_UV-vec2(0.5,floor_y);
	float shadow = exp(-dot(foot*vec2(10.,52.),foot*vec2(10.,52.)));
	sky *= 1.0 - 0.64*shadow;
	if(foot.y > -0.1){
		float line = abs(fract((foot.y+stride)*9.)-.5);
		sky += .038*(1.-smoothstep(0.,.018,line))*smoothstep(-.1,.0,foot.y);
	}
	sky *= 1.-.74*smoothstep(.90,.98,SCREEN_UV.y);
	ALBEDO = pow(sky,vec3(2.2));
}

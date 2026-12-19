shader_type spatial;
render_mode cull_disabled;
varying vec3 p;

void vertex(){
	p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

float band(float d, float width){
	float aa = min(.1, fwidth(d)*.62);
	return 1.-smoothstep(width-aa, width+aa, abs(d));
}

void fragment(){
	vec2 uv = p.xz;
	float x = abs(uv.x);
	float z = uv.y;
	float salt = fract(sin(dot(floor(uv*180.),vec2(1.13,7.76)))*1423.6);
	float lane = band(x,1.74);
	vec3 paint = mix(vec3(.205,.29,.37),vec3(.375,.45,.495),lane);
	if(z>21.99 && z<30.01) paint *= vec3(.64,.99,.94);
	if(z>34.) paint = mix(paint,vec3(.18,.325,.41),.68);
	vec2 line = abs(fract((uv+vec2(.83,0.))/1.66)-.5);
	float gap = min(line.x,line.y);
	paint *= 1.-.46*band(gap,.003)+.11*band(gap-.008,.0025);
	paint += .02*(salt-.5);
	paint = mix(paint,vec3(.8,.88,.92),max(band(x-1.695,.015),.66*band(x-1.575,.008)));
	float edge = max(band(x-4.63,.064),band(x-4.77,.024));
	float stripe = band(fract(uv.y*2.+x*1.6)-.5,.236);
	if(z>8.2 && z<11.75){
		paint = mix(paint,vec3(.047,.12,.19),.93*lane);
		edge = max(edge, lane*max(band(z-8.32,.049),band(z-11.64,.049)));
		edge = max(edge,band(x-1.35,.12)*stripe);
	}
	float ticks = band(fract(z*2.)-.5,.022)*band(x-1.47,.063);
	paint = mix(paint,vec3(.9,.95,1.),ticks);
	if(z>32.1 && z<33.01) edge = max(edge,band(x,.55)*band(z-32.27,.085)*stripe);
	paint = mix(paint,vec3(.99,.39,.065),edge);
	float ring = length(uv);
	paint = mix(paint,vec3(.86,.93,.99),.84*max(band(ring-1.18,.015),band(ring-1.25,.004)));
	ALBEDO = max(vec3(0.),paint);
	ROUGHNESS = .84;
}

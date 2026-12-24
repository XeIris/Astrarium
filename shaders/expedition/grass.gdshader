shader_type spatial;
render_mode cull_disabled;
varying float tall;
varying float shade;

void vertex(){
	vec3 root = MODEL_MATRIX[3].xyz;
	tall = UV.y;
	shade = fract(sin(dot(root.xz,vec2(12.9898,78.233)))*43758.5);
	float gust = sin(TIME*1.6+root.x*1.3+root.z*.7)+.5*sin(TIME*3.7+root.x*3.1+shade*6.);
	VERTEX.x += gust*.022*tall*tall;
	VERTEX.z += gust*.013*tall*tall;
	NORMAL = normalize(mix(NORMAL,vec3(0.,1.,0.),.8));
}

void fragment(){
	vec3 leaf = mix(vec3(.030,.095,.055),vec3(.30,.40,.13),tall);
	ALBEDO = leaf*(.75+.5*shade);
	ROUGHNESS = .8;
	BACKLIGHT = vec3(.22,.26,.06)*tall;
}

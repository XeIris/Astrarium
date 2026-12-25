shader_type canvas_item;
// The island from above (ui/island_map.gd): sea, shore, grass, woods and bare hillsides, shaded from the same
// heights that are walked on. In the terrace's metres.
uniform sampler2D tall : filter_nearest, repeat_disable;
uniform sampler2D covers : filter_linear, repeat_disable;
uniform vec3 country_x;
uniform vec3 country_z;
// The ground of the area it is nearest to, in that area's own metres, and how the map's become those.
uniform sampler2D bed : filter_linear, repeat_disable;
uniform vec4 bed_at = vec4(0.,0.,1.,1.);
uniform vec3 bed_x = vec3(0.,0.,-9.);
uniform vec3 bed_z = vec3(0.,0.,-9.);
uniform float bed_up = 0.;
uniform float level = -5.2;
// Pixels, the pixel that shows `middle`, metres to a pixel, and how far the map is turned.
uniform vec2 size = vec2(200.);
uniform vec2 pivot = vec2(100.);
uniform vec2 middle;
uniform float each = 1.;
uniform vec2 turn = vec2(1.,0.);

float far_off(vec2 q){
	vec2 c = vec2(dot(q,country_x.xy)+country_x.z,dot(q,country_z.xy)+country_z.z);
	if(clamp(c,0.,1.)!=c) return -40.;
	vec2 g = c*vec2(textureSize(tall,0))-.5;
	ivec2 i = clamp(ivec2(floor(g)),ivec2(0),textureSize(tall,0)-2);
	vec2 f = g-vec2(i);
	return mix(mix(texelFetch(tall,i,0).r,texelFetch(tall,i+ivec2(1,0),0).r,f.x),mix(texelFetch(tall,i+ivec2(0,1),0).r,texelFetch(tall,i+1,0).r,f.x),f.y);
}

float high(vec2 q){
	vec2 n = (vec2(dot(q,bed_x.xy)+bed_x.z,dot(q,bed_z.xy)+bed_z.z)-bed_at.xy)/bed_at.zw;
	float y = far_off(q);
	// Both are drawn, one through the other, so what is higher is what is seen.
	if(clamp(n,0.,1.)!=n) return y;
	// How deep the open sea is they do not agree on, so toward its edge the finer one gives way.
	vec2 in_ = min(n,1.-n);
	return max(y,mix(y,bed_up+textureLod(bed,n,0.).r,smoothstep(0.,.15,min(in_.x,in_.y))));
}

void fragment(){
	vec2 u = (UV*size-pivot)*each;
	vec2 q = middle+vec2(turn.x*u.x+turn.y*u.y,-turn.y*u.x+turn.x*u.y);
	float y = high(q);
	// Lit from the map's north-west, over a slope as wide as a few pixels.
	float d = max(each*1.5,6.);
	vec2 a = vec2(turn.x,-turn.y)*d, b = vec2(turn.y,turn.x)*d;
	vec2 fall = vec2(high(q+a)-high(q-a),high(q+b)-high(q-b))/(2.*d);
	float lit = clamp(.86-dot(fall,vec2(-.62,-.62))*1.5,.45,1.5);
	vec2 c = vec2(dot(q,country_x.xy)+country_x.z,dot(q,country_z.xy)+country_z.z);
	float wood = textureLod(covers,c,0.).r;
	vec3 land = mix(vec3(.215,.275,.200),vec3(.120,.185,.140),wood);
	land = mix(land,vec3(.310,.295,.270),smoothstep(.35,.75,length(fall)));
	land = mix(land,vec3(.60,.61,.63),smoothstep(1100.,1750.,y));
	land = mix(vec3(.430,.395,.305),land,smoothstep(level+.3,level+2.4,y));
	vec3 sea = mix(vec3(.050,.110,.155),vec3(.105,.225,.270),exp(-max(level-y,0.)*.22));
	float wide = max(fwidth(y),.04);
	COLOR = vec4(mix(sea,land*lit,smoothstep(-wide,wide,y-level)),1.);
}

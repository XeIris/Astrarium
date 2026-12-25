// What the weather does to a surface (sim/expedition/skies.gd): it darkens and shines when it is wet, water stands
// in the hollows of what is level, and snow lies on it. A point with a roof over it stays dry.
// How wet, how far the puddles have filled, how hard it is raining, and how deep the snow lies, all 0 to 1.
global uniform vec4 crescent_rain;
// The highest roof over each point of the place, in the place's metres: where its corner is, and one over its size.
global uniform sampler2D crescent_roofs : filter_linear, repeat_disable;
global uniform vec4 crescent_roof_at;

float wet_cell(vec2 q){
	vec3 a = fract(q.xyx*vec3(.1031,.103,.0973));
	a += dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}

// Rings from the drops that have just fallen: the slope they give still water.
vec2 rings(vec2 q, float t){
	vec2 out_ = vec2(0.);
	for(int k = 0; k<2; k++){
		vec2 c = q*(k==0 ? 3.1 : 4.7)+float(k)*7.3;
		vec2 id = floor(c);
		float age = fract(t*(.8+.5*wet_cell(id+3.))+wet_cell(id));
		vec2 d = fract(c)-.5-.3*(vec2(wet_cell(id+11.),wet_cell(id+23.))-.5);
		float r = length(d), w = r-age*.55;
		out_ += d/max(r,.01)*sin(w*42.)*exp(-w*w*160.)*(1.-age);
	}
	return out_;
}

// 1 in the open, 0 under a roof.
float under_sky(vec3 w){
	vec2 u = (w.xz-crescent_roof_at.xy)*crescent_roof_at.zw;
	if(clamp(u,0.,1.)!=u) return 1.;
	return smoothstep(-.7,-.15,w.y-texture(crescent_roofs,u).r);
}

// `w` is the point and `up` the surface's normal, both in the place's metres; `hollow` is 0 to 1, low where water
// would gather. `drink` is how much the stuff darkens when it is soaked.
void soak(vec3 w, vec3 up, float hollow, float drink, mat4 view, inout vec3 albedo, inout float rough, inout vec3 normal){
	if(crescent_rain.x+crescent_rain.w<=.001) return;
	float open = under_sky(w);
	if(open<=.001) return;
	float flat_ = smoothstep(.90,.995,up.y);
	float wet = crescent_rain.x*open*mix(.62,1.,smoothstep(.1,.8,up.y));
	float px = length(fwidth(w.xz));
	albedo *= mix(1.,1.-.52*drink,wet);
	rough = mix(rough,min(rough,.34),wet*.85);
	float stands = smoothstep(.05+.40*crescent_rain.y,-.03+.40*crescent_rain.y,hollow)*flat_*wet*step(.02,crescent_rain.y);
	if(stands>.001){
		albedo *= mix(1.,.62,stands);
		rough = mix(rough,.075,stands);
		vec2 ring = rings(w.xz,TIME)*crescent_rain.z*smoothstep(.05,.008,px)*.55;
		vec3 still = normalize((view*vec4(ring.x,1.,ring.y,0.)).xyz);
		normal = normalize(mix(normal,still,stands));
	}
	float snow = crescent_rain.w*open*smoothstep(.35,.75,up.y+.4*(clamp(hollow,0.,1.)-.5));
	albedo = mix(albedo,vec3(.72,.75,.80)*(.90+.16*clamp(hollow,0.,1.)),snow);
	rough = mix(rough,.85,snow);
	normal = normalize(mix(normal,normalize((view*vec4(up,0.)).xyz),snow*.8));
}

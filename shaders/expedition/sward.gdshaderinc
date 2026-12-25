// What the lawn and the blades that stand on it have in common, by place: how it was mown, where it is
// dry, where clover has got in, and how far it is from the walks.
uniform vec3 tint : source_color = vec3(.365,.44,.225);
uniform vec3 straw : source_color = vec3(.52,.49,.31);
// Slow noise in blue.
uniform sampler2D weave : filter_linear_mipmap_anisotropic, repeat_enable;
// From, to; and half as wide as each. None when the widths are 0.
uniform vec4 walks[3];
uniform vec3 halves = vec3(0.);
// Floors laid on it: their corners, and how many there are.
uniform vec4 laid[10];
uniform int floors = 0;

// How far outside the walks and floors, m; negative on one.
float beside(vec2 q){
	float best = 99.;
	for(int i = 0; i<3; i++){
		if(halves[i]<=0.) continue;
		vec2 a = walks[i].xy, b = walks[i].zw-a;
		best = min(best,distance(q,a+b*clamp(dot(q-a,b)/dot(b,b),0.,1.))-halves[i]);
	}
	for(int i = 0; i<floors; i++){
		vec2 d = max(laid[i].xy-q,q-laid[i].zw);
		best = min(best,length(max(d,vec2(0.)))+min(max(d.x,d.y),0.));
	}
	return best;
}

const vec2 LANE = vec2(.9439,.3303);

// Which way the mower went, -1 or 1.
float mown(vec2 q){
	return smoothstep(-.10,.10,sin(dot(q,LANE)*3.1416/3.05+.18*sin(q.y*.21)))*2.-1.;
}

// x how dry, y how much clover, z a slow change of tone; from two coarse looks at the noise.
vec3 patches(float slow, float mid){
	return vec3(smoothstep(.64,.95,slow*.55+mid*.45),smoothstep(.60,.76,(1.-slow)*.55+mid*.45),(slow-.5)*.7+(mid-.5)*.5);
}

vec3 grass(vec3 patch_, float lane, vec3 view){
	// Blades that lean away show their lit backs, those that lean toward the eye their shaded feet.
	float lean = dot(normalize(view.xz+vec2(1e-4)),vec2(-LANE.y,LANE.x))*lane;
	vec3 c = mix(tint,straw,patch_.x*.5);
	return c*(1.+.42*patch_.z)*(1.-.13*lean);
}

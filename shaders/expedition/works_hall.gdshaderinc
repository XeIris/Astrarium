// The light inside the assembly hall. It is taller than the sun's shadows reach, so the sun comes to a point only
// if the way back to it leaves by an opening, whose places here are WorksPark's (HALL, STRIPS, MOUTH). Lamps are
// sums and not lights, which would each cost another look at everything.
const vec3 LO = vec3(-300.,.396,103.), HI = vec3(-142.,158.4,321.);
const float MID_Z = 212., MID_X = -221.;
varying vec3 at_;

// 1 inside a span about `mid`, falling off over `soft`.
float span(float d, float half_, float soft){
	return smoothstep(-soft,soft,half_-abs(d));
}

float way_out(vec3 p, vec3 to){
	vec3 far = mix(LO,HI,step(vec3(0.),to))-p;
	vec3 t = far/(abs(to)+1e-5)*sign(to+vec3(1e-9));
	if(t.y<min(t.x,t.z) || to.y<=0.) return 0.;
	bool end = t.z<t.x;
	float s = min(t.x,t.z);
	vec3 q = p+to*s;
	float y = q.y-LO.y, soft = .12+.0047*s;
	float along = end ? abs(q.x-MID_X) : abs(q.z-MID_Z);
	float tall = span(y-95.,51.,soft);
	float open_ = .72*tall*(end ? max(span(along-34.,2.6,soft),span(along-54.,2.6,soft))
		: max(span(along-38.,2.6,soft),max(span(along-66.,2.6,soft),span(along-94.,2.6,soft))));
	if(end && to.z>0.) open_ = max(open_,max(span(along,23.,soft)*smoothstep(-soft,soft,36.-y),span(along,11.5,soft)*smoothstep(-soft,soft,64.-y)));
	if(!end && to.x>0.) open_ = max(open_,.85*span(along,62.,soft)*span(y-4.9,4.7,soft));
	return open_;
}

// Floodlights on the towers and under the platforms, all toward the stack, and high lamps over the floor.
const vec4 LAMPS[7] = vec4[](vec4(-190.,24.,229.,1.),vec4(-190.,44.,195.,1.),vec4(-190.,78.,229.,1.),vec4(-190.,98.,195.,1.),
	vec4(-240.,62.,212.,.8),vec4(-240.,112.,212.,.9),vec4(-221.,7.5,206.,.32));

vec3 lamps(vec3 p, vec3 n){
	float e = 0.;
	for(int i = 0; i<7; i++){
		vec3 d = LAMPS[i].xyz-p;
		float r = dot(d,d);
		e += LAMPS[i].w*max(dot(n,d)/sqrt(r)*.8+.2,0.)*420./(r+160.);
	}
	float h = p.y-LO.y;
	e += (.30+.34*max(n.y,0.))*exp(-h/60.);
	return vec3(1.,.87,.70)*e*.42;
}

// How much of the light that has no direction gets there: the roof is far from every window.
float gloom(vec3 p){
	return mix(.30,.92,exp(-(p.y-LO.y)/44.));
}

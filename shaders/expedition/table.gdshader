shader_type spatial;
render_mode unshaded;
// The planning table: the Solar System on the stage, seen from north of the ecliptic.
// `world` is each planet's place in AU and `tint` its colour.
const int WORLDS = 8;
uniform vec2 size = vec2(2.5,1.12);
uniform vec3 world[WORLDS];
uniform vec3 tint[WORLDS] : source_color;
uniform int count = 0;
uniform float power = 1.;

// Distances from the Sun are drawn to the power .42, or Neptune would push Earth into it.
float reach(float au){ return .081*pow(au/.387,.42); }

float ring(float d, float w){
	float aa = fwidth(d);
	return smoothstep(w+aa,w,abs(d))*min(1.,2.*w/aa);
}

void fragment(){
	vec2 q = (UV-.5)*size;
	float r = length(q);
	vec3 glow = vec3(.006,.020,.034);
	vec2 grid = abs(fract(q*8.)-.5)/8.;
	glow += vec3(.010,.032,.046)*max(ring(grid.x,.0006),ring(grid.y,.0006));
	glow += vec3(2.6,1.7,.75)*exp(-r*r/.00016)+vec3(.35,.20,.08)*exp(-r/.03);
	for(int i=0;i<count;i++){
		vec2 at = world[i].xy;
		float au = length(at);
		if(au<=0.) continue;
		float orbit = reach(au);
		vec2 seat = at/au*orbit;
		// The trail brightens toward the planet.
		float turn = atan(q.y,q.x)-atan(seat.y,seat.x);
		float behind = fract(-turn/6.2831853);
		glow += vec3(.10,.36,.50)*ring(r-orbit,.0011)*(.30+1.2*pow(1.-behind,3.));
		float d = length(q-seat);
		glow += tint[i]*(2.*smoothstep(world[i].z+fwidth(d),world[i].z,d)+.35*exp(-d/.012));
	}
	vec2 edge = size*.5-abs(q);
	glow += vec3(.12,.40,.52)*ring(min(edge.x,edge.y)-.022,.0012);
	ALBEDO = glow*power;
}

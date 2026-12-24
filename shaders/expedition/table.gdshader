shader_type spatial;
// The planning table: the Solar System on the stage, seen from north of the ecliptic, under a sheet of glass.
// `world` is each planet's place in AU and `tint` its colour. The names come from room.py's printed sheet.
const int WORLDS = 8;
uniform vec2 size = vec2(2.5,1.12);
uniform vec3 world[WORLDS];
uniform vec3 tint[WORLDS] : source_color;
uniform int count = 0;
uniform float power = 1.5;
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float gloss = .09;

// Distances from the Sun are drawn to the power .42, or Neptune would push Earth into it.
float reach(float au){ return .081*pow(au/.387,.42); }

float ring(float d, float w){
	float aa = fwidth(d);
	return smoothstep(w+aa,w,abs(d))*min(1.,2.*w/aa);
}

// Marks every `every` along x, `wide` thick.
float ticks(float x, float every, float wide){
	return ring((abs(fract(x/every)-.5)-.5)*every,wide);
}

void fragment(){
	vec2 q = (UV-.5)*size;
	float r = length(q);
	vec2 edge = size*.5-abs(q);
	float inset = min(edge.x,edge.y);
	float inside = step(.034,inset);
	vec3 glow = vec3(.004,.014,.024)+vec3(.004,.012,.018)*exp(-r*r*5.);
	glow += vec3(.004,.014,.020)*inside*max(ticks(q.x,.025,.0003),ticks(q.y,.025,.0003));
	glow += vec3(.010,.034,.048)*inside*max(ticks(q.x,.125,.0005),ticks(q.y,.125,.0005));
	glow += vec3(2.6,1.7,.75)*exp(-r*r/.00016)+vec3(.35,.20,.08)*exp(-r/.03);
	// Longitude round the outermost orbit.
	float around = atan(q.y,q.x)*57.29578;
	float dial = r-.534;
	glow += vec3(.10,.34,.46)*(ring(dial,.0005)
		+step(abs(dial-.004),.004)*ticks(around*r/57.29578,r*5./57.29578,.0006)
		+step(abs(dial-.008),.008)*ticks(around*r/57.29578,r*30./57.29578,.0009));
	for(int i=0;i<count;i++){
		vec2 at = world[i].xy;
		float au = length(at);
		if(au<=0.) continue;
		float orbit = reach(au);
		vec2 seat = at/au*orbit;
		// The trail brightens toward the planet.
		float turn = atan(q.y,q.x)-atan(seat.y,seat.x);
		float behind = fract(-turn/6.2831853);
		glow += vec3(.10,.36,.50)*ring(r-orbit,.0010)*(.30+1.2*pow(1.-behind,3.));
		float d = length(q-seat);
		glow += tint[i]*(2.*smoothstep(world[i].z+fwidth(d),world[i].z,d)+.35*exp(-d/.012));
		glow += tint[i]*.5*ring(d-world[i].z-.006,.0004);
		// Its name beside it, 97 by 48 pixels of the sheet, smaller inside the belt.
		float big = i<4 ? .068 : .086;
		vec2 name = (q-seat-vec2(world[i].z+.010,-.004))/big;
		if(name.x>0. && name.x<1. && abs(name.y)<.18){
			vec2 texel = vec2(97./2048./big);
			glow += vec3(.50,.72,.80)*textureGrad(skin,vec2((1.+97.*(float(i)+name.x))/2048.,(2017.+97.*name.y)/2048.),dFdx(q)*texel,dFdy(q)*texel).r;
		}
	}
	// The frame, its scale, and brackets at the corners.
	glow += vec3(.12,.40,.52)*(.7*ring(inset-.034,.0006)
		+step(abs(edge.y-.029),.0045)*step(.034,edge.x)*ticks(q.x,.0125,.0004)*.6
		+step(abs(edge.x-.029),.0045)*step(.034,edge.y)*ticks(q.y,.0125,.0004)*.6
		+step(abs(inset-.021),.0012)*step(max(edge.x,edge.y),.085));
	ALBEDO = vec3(.010);
	EMISSION = glow*step(.012,inset)*power;
	ROUGHNESS = gloss;
	SPECULAR = .4;
}

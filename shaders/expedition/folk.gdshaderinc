// Somebody passing by (sim/expedition/people/): the joints of a whole crowd are read from one picture of what people
// do, so that nothing is worked out for each of them but which rows they are at.
uniform sampler2D moves : filter_linear, repeat_disable;
uniform vec2 moves_size = vec2(120.,1900.);
// The row they are at, the one they were doing before, how far from that they have come, and what is in their hand, 4 more while they sit.
instance uniform vec4 act = vec4(.5,.5,1.,0.);
// Which way they look off to a side and down, rad; their own number, 0 to 1; how far their mouth is open.
instance uniform vec4 mind = vec4(0.);
const float HEAD = 5., NECK = 4.;
const vec3 ATLAS = vec3(0.,1.440,-.013);

void joint(float j, float row, out vec4 x, out vec4 y, out vec4 z){
	float v = row/moves_size.y;
	x = textureLod(moves,vec2((j*3.+.5)/moves_size.x,v),0.);
	y = textureLod(moves,vec2((j*3.+1.5)/moves_size.x,v),0.);
	z = textureLod(moves,vec2((j*3.+2.5)/moves_size.x,v),0.);
}

// Where a point of the model is now. `held` is what it belongs to in a hand, 0 for nothing, or a bag they put down beside
// them when they sit, -1, and its straps, -2.
void pose(vec4 joints, vec4 shares, float held, inout vec3 p, inout vec3 n){
	bool sits = act.w>3.5;
	if(held>.5 && abs(held-mod(act.w,4.))>.25 || sits && held<-1.5){
		p = vec3(0.);
		return;
	}
	if(sits && held<-.5){
		p = vec3(.37-p.x,p.y-1.,-.32-p.z);
		n = vec3(-n.x,n.y,-n.z);
		return;
	}
	vec4 id = floor(joints*255.+.5);
	vec4 w = shares/max(dot(shares,vec4(1.)),1e-4);
	float turns = dot(w,step(abs(id-HEAD),vec4(.5)))+.45*dot(w,step(abs(id-NECK),vec4(.5)));
	if(turns>0.){
		float a = mind.x*turns, b = mind.y*turns;
		mat3 r = mat3(vec3(cos(a),0.,-sin(a)),vec3(0.,1.,0.),vec3(sin(a),0.,cos(a)))*mat3(vec3(1.,0.,0.),vec3(0.,cos(b),sin(b)),vec3(0.,-sin(b),cos(b)));
		p = ATLAS+r*(p-ATLAS);
		n = r*n;
	}
	vec4 x = vec4(0.), y = vec4(0.), z = vec4(0.);
	for(int k = 0; k<4; k++){
		if(w[k]<=0.) continue;
		vec4 a, b, c;
		joint(id[k],act.x,a,b,c);
		if(act.z<1.){
			vec4 d, e, f;
			joint(id[k],act.y,d,e,f);
			a = mix(d,a,act.z);
			b = mix(e,b,act.z);
			c = mix(f,c,act.z);
		}
		x += w[k]*a;
		y += w[k]*b;
		z += w[k]*c;
	}
	p = vec3(dot(x,vec4(p,1.)),dot(y,vec4(p,1.)),dot(z,vec4(p,1.)));
	n = normalize(vec3(dot(x.xyz,n),dot(y.xyz,n),dot(z.xyz,n)));
}

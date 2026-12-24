shader_type spatial;
// Paving in the place's own metres. `slab` is a slab's width and length.
uniform vec3 base : source_color = vec3(.62,.60,.60);
uniform vec2 slab = vec2(1.2,1.2);
uniform float joint = .006;
uniform float grain = .06;
uniform float gloss = .55;
// The painted way across the apron to the shuttle, off when its width is zero.
uniform vec4 lane = vec4(0.);
varying vec3 p;
varying vec3 up;

float cell(vec2 q){
	vec3 a = fract(q.xyx*vec3(.1031,.103,.0973));
	a += dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}

float mist(vec2 q){
	vec2 i = floor(q), f = fract(q);
	f = f*f*(3.-2.*f);
	return mix(mix(cell(i),cell(i+vec2(1.,0.)),f.x),mix(cell(i+vec2(0.,1.)),cell(i+1.),f.x),f.y);
}

void vertex(){
	p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	up = mat3(MODEL_MATRIX)*NORMAL;
}

void fragment(){
	vec2 q = abs(up.y)>.5 ? p.xz : (abs(up.x)>.5 ? p.zy : p.xy);
	vec2 at = q/slab;
	at.x += .5*mod(floor(at.y),2.);
	vec2 gap = (.5-abs(fract(at)-.5))*slab;
	vec2 aa = max(fwidth(q)*.8,vec2(.0005));
	// A joint thinner than a pixel fades to what it covers.
	vec2 line = (1.-smoothstep(vec2(joint),vec2(joint)+aa,gap))*min(vec2(1.),2.*joint/aa);
	float cut = max(line.x,line.y);
	float tone = cell(floor(at))-.5;
	float worn = mist(q*1.7)*.6+mist(q*7.3)*.4-.5;
	vec3 stone = base*(1.+grain*(.9*tone+1.1*worn));
	stone *= 1.-.42*cut;
	if(lane.w>0. && abs(up.y)>.5){
		float along = step(lane.x,p.x)*step(p.x,lane.y);
		float across = abs(p.z-lane.z);
		float edge = smoothstep(lane.w+.07,lane.w+.06,across)*smoothstep(lane.w-.07,lane.w-.06,across);
		stone = mix(stone,vec3(.80,.27,.05),edge*along*(.86+.2*worn));
	}
	ALBEDO = stone;
	ROUGHNESS = gloss+.12*worn;
	SPECULAR = .4;
}

shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled;
// A pane lays what it reflects over what is behind it and hides almost none of it, so its reflection is
// not scaled by its opacity as blending by alpha would. Only the sun is worth lighting it by.
uniform float hold = .10;
uniform float spec = .72;
uniform vec3 body : source_color = vec3(.16,.21,.20);
// Panes are never quite in line with one another, nor quite flat.
uniform float tilt = .012;
uniform float wave = .0025;
// Two rows of printed dots that keep people from walking into it: their heights over `ground`.
uniform vec2 dots = vec2(0.);
uniform float ground = .396;
varying vec3 p;
varying float along;

void vertex(){
	p = VERTEX;
	along = abs(NORMAL.x)>.5 ? VERTEX.z : VERTEX.x;
}

float row(float y, vec2 aa){
	// Five to a column, the outer ones smaller.
	const float PITCH = .024;
	vec2 q = vec2(along,p.y-ground-y)/PITCH;
	float k = floor(q.y+.5);
	if(abs(k)>2.) return 0.;
	float r = .36-.075*abs(k);
	vec2 d = vec2(fract(q.x)-.5,q.y-k);
	float soft = max(aa.x,aa.y)/PITCH;
	float dot_ = smoothstep(r+soft*.5,r-soft*.5,length(d));
	// Dots finer than a pixel are the tone they add up to.
	return mix(dot_,3.14*r*r,smoothstep(.5,1.1,soft));
}

void fragment(){
	float mine = COLOR.b;
	vec2 lean = (vec2(mine,fract(mine*57.3))-.5)*tilt+wave*vec2(sin(along*3.1+p.y*1.7+mine*40.),cos(p.y*2.7-along*1.3+mine*25.));
	NORMAL = normalize(NORMAL+vec3(lean,0.));
	float print = 0.;
	if(dots.x>0.){
		vec2 aa = vec2(fwidth(along),fwidth(p.y));
		print = (row(dots.x,aa)+row(dots.y,aa))*.40;
	}
	float edge = 1.-abs(dot(NORMAL,VIEW));
	float shut = hold+.22*edge*edge*edge;
	ALBEDO = mix(body*shut,vec3(.66,.67,.65),print);
	ALPHA = mix(shut,1.,print);
	ROUGHNESS = mix(.03,.6,print);
	SPECULAR = mix(spec,.3,print);
}

void light(){
	DIFFUSE_LIGHT += LIGHT_COLOR*ATTENUATION*(.25+.5*abs(dot(NORMAL,LIGHT)))/PI;
	// By the sine and not a high power of the cosine: lights may come in half precision, where that overflows.
	vec3 h = normalize(LIGHT+VIEW), c = cross(NORMAL,h);
	float off = dot(c,c);
	SPECULAR_LIGHT += LIGHT_COLOR*ATTENUATION*(1.6*exp(-off*5200.)+.10*exp(-off*260.))*step(ROUGHNESS,.1)*step(0.,dot(NORMAL,h));
}

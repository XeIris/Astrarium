shader_type spatial;
// Laid over a rocket as the flights have it: the seams between its rings of plate, and what the weather has
// left on it, as a multiple of what is under them.
render_mode unshaded, blend_mul, depth_draw_never, fog_disabled, shadows_disabled;
uniform sampler2D weave : filter_linear_mipmap_anisotropic, repeat_enable;
// Height of a ring, and how many plates go round it.
uniform float tall = 2.4;
uniform float plates = 12.;
uniform float seam = .22;
uniform float runs = .34;
varying vec3 p;
varying vec3 out_;

void vertex(){
	p = VERTEX;
	out_ = NORMAL;
	vec4 v = MODELVIEW_MATRIX*vec4(VERTEX,1.);
	POSITION = PROJECTION_MATRIX*vec4(v.xyz*(1.-6e-5),1.);
}

void fragment(){
	float r = length(p.xz);
	float a = atan(p.z,p.x)/6.2831853;
	// The angle jumps once round, where its own slope is no guide.
	float px = max(length(fwidth(p)),1e-4);
	float side = 1.-smoothstep(.5,.9,abs(out_.y));
	float keep = 1.;
	float row = floor(p.y/tall);
	vec2 d = vec2(abs(fract(a*plates+.37*row)-.5)/plates*6.2831853*r,abs(fract(p.y/tall)-.5)*tall);
	d = vec2(.5/plates*6.2831853*r,.5*tall)-d;
	vec2 line = (1.-smoothstep(vec2(.012),vec2(.012+px),d))*min(1.,.024/px);
	keep -= seam*max(line.x*step(1.2,r),line.y)*side;
	float plate = fract(sin(dot(vec2(floor(a*plates+.37*row),row),vec2(12.99,78.23)))*4375.85);
	keep *= 1.-.07*plate*step(1.2,r);
	float n = a*plates*1.3;
	float broad = textureLod(weave,vec2(n*.21,p.y*.011),2.).b, thin = textureLod(weave,vec2(n*1.0+.4,p.y*.03),1.).b;
	keep *= 1.-runs*smoothstep(.47,.66,broad*.6+thin*.4)*side;
	ALBEDO = vec3(keep,mix(1.,keep,.99),mix(1.,keep,1.04));
}

shader_type spatial;
render_mode unshaded;
// A world turning on a display `size` metres about its model's middle: its map wrapped round it, lit from one side,
// and rings where the `spots` are (longitude and latitude, degrees).
uniform sampler2D skin : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weave : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 1.;
uniform vec2 size = vec2(4.,4.);
uniform float turn = .045;
uniform float glow = 1.;
uniform vec2 spots[6];
uniform int count = 0;
varying vec2 at;

void vertex(){
	at = VERTEX.xy/size.y*2.;
}

void fragment(){
	vec2 q = at/.86;
	float r = length(q), px = fwidth(q.x);
	vec3 c = vec3(.006,.008,.012);
	vec2 id = floor(at*90.);
	float star = fract(sin(dot(id,vec2(12.9898,78.233)))*4375.85);
	c += step(.992,star)*vec3(.35,.36,.40)*fract(star*517.)*step(length(fract(at*90.)-.5),.32);
	if(r<1.){
		vec3 n = vec3(q,sqrt(1.-r*r));
		float lon = atan(n.x,n.z)+TIME*turn, lat = asin(clamp(n.y,-1.,1.));
		vec2 uv = vec2(fract(lon/TAU+.5),.5-lat/PI);
		// The map's edge would else be drawn from its smallest copy.
		vec2 dx = dFdx(uv), dy = dFdy(uv);
		dx.x -= round(dx.x);
		dy.x -= round(dy.x);
		vec3 ground = pow(textureGrad(skin,uv,dx,dy).rgb,vec3(2.2))*1.3;
		float day = clamp(dot(n,normalize(vec3(-.62,.30,.72))),0.,1.);
		vec3 lit = ground*pow(day,.8)+ground*.025;
		for(int i = 0; i<count; i++){
			vec2 s = radians(spots[i]);
			vec3 way = vec3(cos(s.y)*sin(s.x-TIME*turn),sin(s.y),cos(s.y)*cos(s.x-TIME*turn));
			if(way.z<.06) continue;
			float d = length(q-way.xy);
			lit = mix(lit,vec3(1.,.50,.14),smoothstep(.010+px,.010,abs(d-.034))+smoothstep(.011+px,.011,d));
		}
		c = mix(c,lit,smoothstep(1.,1.-2.*px,r));
	}
	ALBEDO = c*glow;
}

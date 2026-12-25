shader_type spatial;
// A screen, a clock's face or a board that sim/expedition/screens.gd draws while it is looked at. What it
// shows has no smaller copies of itself for far off, so a pixel averages what it covers.
uniform sampler2D sheet : source_color, filter_linear, repeat_disable;
// Where on the model, left, bottom, width and height in metres.
uniform vec4 on = vec4(-.5,-.5,1.,1.);
uniform vec2 px = vec2(512.,256.);
uniform float gloss = .14;
// How much of its own light it gives, and how much the room's light shows of it.
uniform float glow = 1.;
uniform float paper = 0.;
varying vec2 q;

void vertex(){
	q = (VERTEX.xy-on.xy)/on.zw;
	q = vec2(NORMAL.z<0. ? 1.-q.x : q.x,1.-q.y);
}

void fragment(){
	vec2 dx = dFdx(q), dy = dFdy(q);
	float wide = max(length(dx*px),length(dy*px));
	vec3 c;
	if(wide<1.3) c = texture(sheet,clamp(q,vec2(0.),vec2(1.))).rgb;
	else {
		c = vec3(0.);
		for(int j = 0; j<4; j++) for(int i = 0; i<4; i++){
			vec2 o = (vec2(ivec2(i,j))+.5)/4.-.5;
			c += texture(sheet,clamp(q+dx*o.x+dy*o.y,vec2(0.),vec2(1.))).rgb/16.;
		}
	}
	ALBEDO = mix(vec3(.012),c,paper);
	EMISSION = c*glow;
	ROUGHNESS = gloss;
	SPECULAR = .5;
}

shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform vec2 stride;
uniform float divider;
uniform float sole_shift;
uniform vec2 forward_dir;

// Project each sole independently. A shared tilted floor would make one
// boot lose contact at eye level when the figure turns sideways.
float boot(vec2 point, float side){
	vec2 q = point-stride*side;
	vec2 along = forward_dir*.149;
	vec2 across = (stride/.122+forward_dir*(.11*side))*.067;
	vec2 x = vec2(along.x,across.x);
	vec2 y = vec2(along.y,across.y);
	float width = dot(x,x);
	float skew = dot(x,y)/width;
	float depth = max(0.,dot(y,y)-skew*skew*width);
	float height = q.y-skew*q.x;
	return exp(-q.x*q.x/width-height*height/(depth+.00012));
}

void fragment(){
	vec2 q = (UV-.5)*vec2(1.4,-.85);
	if(SCREEN_UV.x<divider) q.y-=sole_shift;
	float pool = exp(-q.x*q.x*12.-q.y*q.y*770.);
	float contact = max(boot(q,-1.),boot(q,1.));
	ALBEDO = vec3(.042,.025,.046);
	ALPHA = .23*pool+.71*contact;
}

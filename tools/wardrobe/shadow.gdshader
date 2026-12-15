shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform vec2 stride;
uniform bool walking;
uniform vec3 view;
uniform vec2 path;
uniform vec3 left;
uniform vec3 right;
uniform float divider;
uniform float sole_shift;
uniform vec2 forward_dir;

// Project each sole independently. A shared tilted floor would make one
// boot lose contact at eye level when the figure turns sideways.
float boot(vec2 point, float side){
	vec3 foot = side>0. ? left : right;
	vec2 q = point-(walking ? foot.xy : stride*side);
	vec2 along = forward_dir*.149;
	vec2 across = (stride/.122+forward_dir*(.11*side))*.067;
	vec2 x = vec2(along.x,across.x);
	vec2 y = vec2(along.y,across.y);
	float width = dot(x,x);
	float skew = dot(x,y)/width;
	float depth = max(0.,dot(y,y)-skew*skew*width);
	float height = q.y-skew*q.x;
	float lift = walking ? smoothstep(.0,.09,foot.z) : 0.;
	return (1.-.81*lift)*exp(-q.x*q.x/width-height*height/(depth+.00012+.0004*lift));
}

void fragment(){
	vec2 q = (UV-.5)*vec2(8.,-2.);
	if(SCREEN_UV.x<divider) q.y-=sole_shift;
	float pool = exp(-q.x*q.x*12.-q.y*q.y*770.);
	float contact = max(boot(q,-1.),boot(q,1.));
	ALBEDO = vec3(.042,.025,.046);
	// Orthographic tracking floor. The grid moves past at the same rate
	// as the planted foot, including through changes of heading.
	float grid = 0.;
	if(walking && view.z>.01){
		vec2 plane = vec2(q.x,-q.y/view.z);
		vec2 world = mat2(vec2(view.x,view.y),vec2(-view.y,view.x))*plane + path;
		vec2 interval = world/.56+.5;
		vec2 delta = abs(fract(interval+.5)-.5)/max(fwidth(interval),vec2(.0001));
		float line = 1.-smoothstep(.22,1.08,min(delta.x,delta.y));
		float fade = exp(-.21*dot(plane,plane))*smoothstep(.01,.12,view.z);
		grid = (.067+.193*line)*fade;
	}
	ALPHA = min(.94,grid+.23*pool+.71*contact);
}

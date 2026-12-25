shader_type spatial;
render_mode unshaded;
// A looking-glass: what looking_glass.gd's camera behind it sees through it, so left and right change places.
uniform sampler2D seen : filter_linear, repeat_disable;
uniform vec3 tint = vec3(.90,.925,.92);

void fragment(){
	vec2 q = vec2(1.-UV.x,UV.y);
	// The glass is silvered to a hand's breadth of its edge, and ground there.
	vec2 e = min(q,1.-q);
	ALBEDO = texture(seen,q).rgb*tint*mix(.82,1.,smoothstep(0.,.012,min(e.x,e.y)));
}

shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Channel glass high in the assembly hall's walls: planks of it that let light through and nothing be seen. From inside
// it is as bright as the sky makes its outer face, whose normal it keeps.
uniform vec3 tint : source_color = vec3(.62,.66,.64);
uniform vec2 plank = vec2(.262,6.8);
varying vec3 p;
varying vec3 out_;

void vertex(){
	p = VERTEX;
	out_ = NORMAL;
}

void fragment(){
	vec2 q = vec2(abs(out_.x)>.5 ? p.z : p.x,p.y);
	vec2 at = q/plank, aa = fwidth(q);
	vec2 gap = (.5-abs(fract(at)-.5))*plank;
	vec2 line = (1.-smoothstep(vec2(.012,.09),vec2(.012,.09)+aa,gap))*min(vec2(1.),vec2(.024,.18)/aa);
	float each = fract(sin(dot(floor(at),vec2(12.99,78.2)))*4375.8);
	bool inside = !FRONT_FACING;
	NORMAL = normalize(mat3(VIEW_MATRIX)*out_);
	vec3 c = tint*(.86+.20*each);
	ALBEDO = mix(inside ? c : c*.42,vec3(.05),max(line.x*.7,line.y));
	ROUGHNESS = inside ? 1. : .16;
	SPECULAR = inside ? 0. : .7;
}

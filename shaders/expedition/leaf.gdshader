shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;
// Cards of painted leaves (green_leaves). COLOR.r is how much sky the point sees, g the card's own
// number, b its clump's. The normals are the crown's, so a card is lit as part of a round mass.
uniform sampler2D skin : filter_linear_mipmap, repeat_disable;
uniform sampler2D weave : filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(.30,.38,.19);
// The colour of light that has come through a leaf.
uniform vec3 through : source_color = vec3(.45,.55,.12);
uniform float sway = .02;
// A card seen from its edge is a streak, so it goes before it gets there: at this much of facing.
uniform float edge_on = .34;
#include "rain.gdshaderinc"
#include "wind.gdshaderinc"
varying vec3 lot;

void vertex(){
	lot = COLOR.rgb;
	vec3 root = MODEL_MATRIX[3].xyz;
	float t = TIME*1.1+COLOR.g*6.;
	// The tip of a card moves, its foot is on the branch.
	VERTEX += vec3(sin(t+root.x),.5*sin(t*1.7),cos(t*.9+root.z))*sway*(1.+UV.x)*min(crescent_air.w,5.);
	VERTEX += inverse(mat3(MODEL_MATRIX))*lean(root,max((MODEL_MATRIX*vec4(VERTEX,1.)).y-root.y,0.));
}

void fragment(){
	// A finer mipmap than is asked for, or the gaps between the leaves close up.
	vec4 c = texture(skin,UV,-1.);
	vec3 flat_ = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	float facing = IN_SHADOW_PASS ? 1. : abs(dot(flat_,VIEW));
	ALPHA = c.a*smoothstep(edge_on*.3,edge_on,facing);
	ALPHA_SCISSOR_THRESHOLD = .5;
	ALPHA_ANTIALIASING_EDGE = .35;
	ALPHA_TEXTURE_COORDINATE = UV*vec2(textureSize(skin,0));
	vec3 k = texture(weave,UV).rgb;
	float open = lot.r;
	ALBEDO = tint*c.rgb*2.*mix(.42,1.08,open)*vec3(.88+.26*lot.b,.94+.12*lot.b,1.05-.22*lot.b);
	// Both faces are lit as the crown is there; the engine has turned the back one round.
	vec3 crown = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = normalize(crown+(TANGENT*(k.r*2.-1.)-BINORMAL*(k.g*2.-1.))*.8);
	ROUGHNESS = mix(.62,.34,crescent_rain.x);
	ALBEDO *= 1.-.22*crescent_rain.x;
	ALBEDO = mix(ALBEDO,vec3(.78,.81,.86),crescent_rain.w*smoothstep(.15,.75,(INV_VIEW_MATRIX*vec4(crown,0.)).y)*open*.85);
	// More, and the low sun behind a crown whitens its edge.
	SPECULAR = .10*open;
	BACKLIGHT = through*k.b*open;
	AO = mix(.5,1.,open);
	AO_LIGHT_AFFECT = .25;
}

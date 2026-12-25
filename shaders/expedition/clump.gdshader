shader_type spatial;
render_mode cull_disabled;
// Leaves that are real triangles: tussocks and shrubs in the forecourt's beds. COLOR.r is how open a
// leaf is to the sky; each plant is greener or yellower by its place.
#include "wind.gdshaderinc"
uniform vec3 low : source_color = vec3(.10,.16,.07);
uniform vec3 high : source_color = vec3(.42,.46,.22);
uniform float tall = .6;
uniform float sway = .03;
global uniform vec4 crescent_rain;
varying float up;
varying float mood;

void vertex(){
	vec3 root = MODEL_MATRIX[3].xyz;
	mood = fract(sin(dot(root.xz,vec2(12.9898,78.233)))*43758.5);
	up = clamp(VERTEX.y/tall,0.,1.);
	float gust = sin(TIME*1.5+root.x*1.1+root.z*.6)+.5*sin(TIME*3.4+root.x*2.7+VERTEX.x*9.);
	VERTEX.xz += vec2(1.,.6)*gust*sway*up*up*min(crescent_air.w,4.);
	VERTEX += inverse(mat3(MODEL_MATRIX))*lean(root,VERTEX.y)*18.*up;
	// Lit as a mass, not as so many flakes.
	NORMAL = normalize(mix(NORMAL,normalize(vec3(VERTEX.x,.35+VERTEX.y,VERTEX.z)),.75));
}

void fragment(){
	ALBEDO = mix(low,high,up*.8+.2*COLOR.r)*(.78+.44*mood)*mix(.45,1.,COLOR.r);
	ROUGHNESS = .82;
	SPECULAR = .18;
	ALBEDO = mix(ALBEDO*(1.-.22*crescent_rain.x),vec3(.78,.81,.86),crescent_rain.w*smoothstep(.45,.95,up*.8+.3*mood)*.8);
	ROUGHNESS = mix(ROUGHNESS,.42,crescent_rain.x);
	BACKLIGHT = high*.35*up;
	NORMAL = FRONT_FACING ? NORMAL : normalize(NORMAL+vec3(0.,0.,.2));
}

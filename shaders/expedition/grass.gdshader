shader_type spatial;
// Nothing shades the beds but the grass itself, which `tall` does more cheaply than the sun's shadow map.
render_mode cull_disabled, shadows_disabled, specular_disabled;
// What grows in the terrace's planters. COLOR.r is a die roll for each blade; COLOR.g its kind: 0 grass,
// .5 lavender, whose heads flower, 1 a low leaf.
#include "wind.gdshaderinc"
varying float tall;
varying vec2 die;

void vertex(){
	vec3 root = MODEL_MATRIX[3].xyz;
	tall = UV.y;
	die = vec2(fract(sin(dot(root.xz,vec2(12.9898,78.233)))*43758.5),COLOR.r);
	float gust = sin(TIME*1.6+root.x*1.3+root.z*.7)+.5*sin(TIME*3.7+root.x*3.1+die.y*6.);
	float give = tall*tall*(COLOR.g>.75 ? .25 : 1.)*min(crescent_air.w,4.);
	VERTEX.x += gust*.020*give;
	VERTEX.z += gust*.012*give;
}

void fragment(){
	vec3 low = vec3(.030,.055,.028), high = vec3(.200,.225,.090);
	if(COLOR.g>.75){
		low = vec3(.018,.040,.020);
		high = vec3(.070,.120,.045);
	}else if(COLOR.g>.25){
		low = vec3(.045,.070,.045);
		// The flowers sit in whorls up the head, and some have opened paler than others.
		vec3 bloom = mix(vec3(.105,.070,.200),vec3(.200,.150,.310),die.y)*(.72+.28*sin(tall*95.));
		high = mix(vec3(.120,.150,.095),bloom,smoothstep(.58,.66,tall));
	}
	// Some blades have dried.
	vec3 leaf = mix(mix(low,high,tall),vec3(.27,.21,.11)*(.4+.6*tall),step(.86,die.y)*step(COLOR.g,.25)*.7);
	ALBEDO = leaf*(.75+.3*die.x+.25*die.y);
	ROUGHNESS = .8;
	AO = .35+.65*tall;
	AO_LIGHT_AFFECT = .6;
	BACKLIGHT = high*.7*tall;
	if(!FRONT_FACING) NORMAL = -NORMAL;
}

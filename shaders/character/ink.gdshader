shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

// Ink line: the back faces of a slightly larger copy, drawn as a next pass.
// The width is set in metres and capped in pixels, so it cannot swell in a
// close-up. Cloth keeps half a pixel at a distance. Hair does not: a lock is
// thinner than that, and the line would turn it into a rope.
uniform vec3 ink = vec3(.16,.09,.12);
uniform float width = .0012;
uniform vec3 sway;
uniform bool hair;
uniform bool face;
// The swing of the loose cloth this line belongs to.
uniform bool cloth;
#include "res://shaders/character/swing.gdshaderinc"
#include "res://shaders/character/grade.gdshaderinc"
// Split comparison: -1 keeps the left of the divider, 1 the right.
uniform float divider;
uniform float keep;

void vertex(){
	vec3 p = VERTEX*vec3(1.,-1.,1.)/.00076;
	if(hair) VERTEX += sway*smoothstep(12.,135.,p.y)*.00076;
	if(cloth) VERTEX += swing(CUSTOM0.zw)+press(CUSTOM0.zw,COLOR.rgb,NORMAL);
	vec4 at = MODELVIEW_MATRIX*vec4(VERTEX,1.);
	vec3 n = normalize(MODELVIEW_NORMAL_MATRIX*NORMAL);
	float depth = PROJECTION_MATRIX[3][3]>.5 ? 1. : -at.z;
	// The projection flips y, so this term is negative here.
	float pixel = 2.*depth/(abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y);
	float w = clamp(width,hair ? 0. : .7*pixel,2.4*pixel);
	// The fold under the nose would show the shell as a pair of nostrils.
	if(face) w *= 1.-exp(-pow(p.x/15.,2.)-pow((p.y-45.)/8.,2.));
	at.xy += n.xy*w;
	// Sit behind the surface by more than a collar or a pocket flap is thick,
	// or the line of its far side shows through the near one.
	at.z -= hair ? .0012 : .0028+(face ? .004*exp(-pow(p.x/15.,2.)-pow((p.y-45.)/8.,2.)) : 0.);
	POSITION = PROJECTION_MATRIX*at;
}

void fragment(){
	if(divider>0. && (SCREEN_UV.x-divider)*keep<0.) discard;
	ALBEDO = shown(ink);
}

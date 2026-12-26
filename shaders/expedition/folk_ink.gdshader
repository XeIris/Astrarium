shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

// The line round a passer-by, as hers is drawn (shaders/character/ink.gdshader).
#include "res://shaders/expedition/folk.gdshaderinc"
// How much light there is to see the line by.
uniform float tone = 1.;
uniform float width = .0013;
varying vec3 ink;

void vertex(){
	ink = COLOR.rgb*COLOR.rgb;
	float kind = floor(COLOR.a*255.+.5);
	pose(CUSTOM0,CUSTOM1,UV2.y,VERTEX,NORMAL);
	vec4 at = MODELVIEW_MATRIX*vec4(VERTEX,1.);
	vec3 n = normalize(MODELVIEW_NORMAL_MATRIX*NORMAL);
	float pixel = -2.*at.z/(abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y);
	float w = clamp(width,.55*pixel,1.6*pixel);
	// A line in the middle of a face would draw the nose twice.
	if(kind==2.) w *= 1.-exp(-pow(UV.x/.016,2.)-pow((UV.y+.045)/.014,2.));
	at.xy += n.xy*w;
	at.z -= .0026;
	POSITION = PROJECTION_MATRIX*at;
}

void fragment(){
	ALBEDO = (ink*.16+vec3(.012,.007,.010))*tone;
}

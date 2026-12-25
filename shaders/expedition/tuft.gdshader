shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
// Blades and flowers round the eye. One square of them is laid over the lawn again and again, so that
// the camera is always in it and each stands still on the ground. A mesh here has its x and z in UV and
// its height, 0 to 1, in UV2.x; COLOR is a blade's tone, or with a at 0 a flower's own colour.
#include "sward.gdshaderinc"
#include "wind.gdshaderinc"
uniform float side = 13.;
uniform vec4 lawn = vec4(0.);
uniform vec4 plinth = vec4(0.);
// Height of the ground, m.
uniform float level = 0.;
uniform float tall = .06;
varying vec3 tone;

void vertex(){
	vec4 lot = INSTANCE_CUSTOM;
	vec2 eye = CAMERA_POSITION_WORLD.xz;
	vec2 ahead = -normalize(vec2(VIEW_MATRIX[0].z,VIEW_MATRIX[2].z)+vec2(1e-5));
	vec2 mid = eye+ahead*side*.40;
	vec2 root = mid+mod(lot.xy*side-mid,side)-side*.5;
	float far = distance(vec3(root.x,level,root.y),CAMERA_POSITION_WORLD);
	float slow = textureLod(weave,root*.0131,0.).b, some = textureLod(weave,root.yx*.071+.3,0.).b;
	vec3 spot = patches(slow,some);
	float edge = beside(root);
	bool flower = COLOR.a<.5;
	float show = smoothstep(side*.86,side*.42,far+lot.z*3.);
	// Uncut along the kerb, where the mower does not reach.
	float high = tall*(.55+.8*lot.w)*(1.+1.5*smoothstep(.34,.13,edge));
	// It is laid in the terrace's metres, so only there.
	if(length(MODEL_MATRIX[3].xyz)>.1 || edge<.13 || any(lessThan(root,lawn.xy)) || any(greaterThan(root,lawn.zw)) || all(lessThan(abs(root-plinth.xy),plinth.zw))) show = 0.;
	if(flower) show *= step(.55+.35*lot.w,spot.y+.8*smoothstep(.62,.74,some))*step(.05,show);
	else show *= 1.-.75*spot.y;
	float a = lot.z*6.2832;
	vec3 p = vec3(UV.x,UV2.x,UV.y);
	p.xz = mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*p.xz;
	float up = flower ? p.y*tall : p.y*high;
	vec2 stir = .22*min(crescent_air.w,3.5)*vec2(sin(TIME*1.3+root.x*2.+lot.w*3.),cos(TIME*1.1+root.y*2.));
	stir += normalize(crescent_air.xy+1e-5)*.12*max(crescent_air.w-1.,0.)*(.7+.3*sin(crescent_air.z*2.+dot(root,vec2(.7,.5))));
	p.xz += p.y*p.y*(vec2(-LANE.y,LANE.x)*mown(root)*.35+stir)*high;
	VERTEX = vec3(root.x+p.x*min(show*2.,1.),level+up*show,root.y+p.z*min(show*2.,1.));
	NORMAL = normalize(vec3(p.x*6.,1.,p.z*6.));
	vec3 c = grass(spot,mown(root),CAMERA_POSITION_WORLD-VERTEX);
	tone = flower ? COLOR.rgb : c*COLOR.rgb*mix(.80,1.36,p.y)*(.80+.40*lot.w);
}

void fragment(){
	ALBEDO = tone;
	ROUGHNESS = .7;
	SPECULAR = .25;
	BACKLIGHT = tone*vec3(1.3,1.1,.5)*.55;
	if(!FRONT_FACING) NORMAL = -NORMAL;
}

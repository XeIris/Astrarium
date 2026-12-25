shader_type spatial;
render_mode cull_disabled;
#include "finish.gdshaderinc"
#include "rain.gdshaderinc"
#include "wind.gdshaderinc"
// Canvas over a table or a stall, which light comes through: `cream` and one of up to four colours by where it
// stands, in stripes `band` metres wide across v, or all of the colour with no band.
uniform vec3 tint_b : source_color = vec3(.7);
uniform vec3 tint_c : source_color = vec3(.7);
uniform vec3 tint_d : source_color = vec3(.7);
uniform vec3 cream : source_color = vec3(.75,.72,.65);
uniform int hues = 1;
uniform float band = 0.;
varying flat vec3 mine;

void vertex(){
	vec3 at = MODEL_MATRIX[3].xyz;
	turn = NORMAL;
	vec3 w = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	// The cloth between its ribs fills and falls, and its edges shiver.
	float blow = length(crescent_air.xy)*(1.+crescent_air.w*.6*.4);
	VERTEX += NORMAL*min(blow*.0022,.03)*sin(TIME*(2.1+blow*.22)+w.x*2.3+w.z*1.7+w.y*4.)*(1.-.5*COLOR.r+.5*abs(sin(TIME*.7+at.x)));
	int k = int(fract(sin(dot(floor(at.xz*2.+.5),vec2(12.9898,78.233)))*4375.85)*float(hues)*.9999);
	mine = (k==0 ? tint : k==1 ? tint_b : k==2 ? tint_c : tint_d)/max(tint,vec3(.001));
}

void fragment(){
	vec3 albedo, normal;
	float rough, slow;
	lay(UV,NORMAL,normalize(TANGENT),normalize(BINORMAL),COLOR,albedo,rough,normal,slow);
	vec3 weave_ = albedo/max(tint,vec3(.001));
	albedo *= mine;
	if(band>0.){
		float s = abs(fract(UV.y/band*.5)-.5)*2.-.5, w = max(fwidth(UV.y)/band,.02);
		albedo = mix(weave_*cream,albedo,smoothstep(-w,w,s));
	}
	if(crescent_rain.x+crescent_rain.w>.001) soak((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz),.9,.55,VIEW_MATRIX,albedo,rough,normal);
	ALBEDO = albedo;
	ROUGHNESS = clamp(rough,.03,1.);
	SPECULAR = spec;
	NORMAL = normal;
	BACKLIGHT = albedo*.55;
	AO = mix(COLOR.r,1.,.4);
}

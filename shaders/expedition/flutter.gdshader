shader_type spatial;
render_mode cull_disabled;
#include "finish.gdshaderinc"
#include "rain.gdshaderinc"
#include "wind.gdshaderinc"
// Cloth that the wind moves (sim/expedition/skies.gd). A flag's model begins at x = 0 and reaches toward +x: it
// streams away from the wind and droops without any. With `hang` it hangs from y = 0 downward and swings.
uniform bool hang = false;
// How hard it is to move.
uniform float stiff = 1.;

void vertex(){
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 wind = inverse(mat3(MODEL_MATRIX))*vec3(crescent_air.x,0.,crescent_air.y);
	wind.y = 0.;
	float s = length(wind);
	float t = crescent_air.z*2.2+at.x*1.7+at.z*2.3;
	vec3 way = s>.05 ? wind/s : vec3(1.,0.,0.);
	if(hang){
		float d = max(-VERTEX.y,0.);
		float push = (.012*s+.0011*s*s)*(.75+.25*sin(t*.7))/stiff;
		VERTEX += (way*push+way*sin(t*2.1+VERTEX.x*3.+VERTEX.z*3.)*.006*s/stiff)*d*(1.+d);
		VERTEX.y += .5*push*push*d;
	} else {
		float d = VERTEX.x, off = VERTEX.z;
		vec3 side = vec3(-way.z,0.,way.x);
		float drop = mix(1.32,.10,smoothstep(.6,8.,s))/sqrt(stiff);
		float wave = sin(d*4.4-t*1.9)*.5+sin(d*7.1+VERTEX.y*2.-t*2.7)*.22;
		VERTEX = vec3(0.,VERTEX.y,0.)+way*d*cos(drop)-vec3(0.,1.,0.)*d*sin(drop)+side*(off+wave*(.05+.09*smoothstep(1.,9.,s))*smoothstep(0.,.5,d));
		NORMAL = normalize(side*sign(NORMAL.z+1e-4)-way*cos(d*4.4-t*1.9)*.22*smoothstep(0.,.5,d));
	}
	turn = NORMAL;
}

void fragment(){
	vec3 albedo, normal;
	float rough, slow;
	lay(UV,NORMAL,normalize(TANGENT),normalize(BINORMAL),COLOR,albedo,rough,normal,slow);
	if(crescent_rain.x+crescent_rain.w>.001){
		vec3 w = (INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
		soak(w,normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz),.5,.8,VIEW_MATRIX,albedo,rough,normal);
	}
	ALBEDO = albedo;
	ROUGHNESS = clamp(rough,.03,1.);
	SPECULAR = spec;
	NORMAL = normal;
	BACKLIGHT = albedo*.35;
}

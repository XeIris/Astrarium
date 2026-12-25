// How the wind moves what grows (sim/expedition/skies.gd): x and y the wind itself along x and z, m/s; z how far its
// phase has run; w its strength against the light air the plants were made to sway in, which is 1.
global uniform vec4 crescent_air;

// How far the wind pushes a point `high` metres up a plant that stands at `root`.
vec3 lean(vec3 root, float high){
	float k = max(crescent_air.w-1.,0.);
	if(k<=0.) return vec3(0.);
	vec2 way = normalize(crescent_air.xy+vec2(1e-5));
	float gust = .75+.35*sin(crescent_air.z*.8+dot(root.xz,way)*-.35)+.18*sin(crescent_air.z*2.1+root.x*1.3+root.z*.7);
	float push = .0010*k*high*high*gust;
	return vec3(way.x*push,-.25*push*push/max(high,.3),way.y*push);
}

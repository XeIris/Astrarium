// She is painted in display colours. The studios show them as they are. The game
// tone-maps its frame (shaders/post/composite.glsl), so there the paint goes through
// that curve backwards and comes out as it was mixed.
uniform bool graded;
// Light on her, relative to the light she was painted under.
uniform float level = 1.;

vec3 uncurve(vec3 y){
	const mat3 from_out = mat3(vec3(.64304,.05927,.00596),vec3(.31119,.93144,.06393),vec3(.04578,.00929,.93012));
	const mat3 from_in = mat3(vec3(1.76474,-.14703,-.03634),vec3(-.67578,1.16025,-.16244),vec3(-.08896,-.01322,1.19877));
	y = clamp(from_out*y,vec3(0.),vec3(.88));
	vec3 a = 1.-.983729*y, b = .0245786-.432951*y, c = .000090537+.238081*y;
	return max(vec3(0.),from_in*((sqrt(b*b+4.*a*c)-b)/(2.*a)));
}

vec3 shown(vec3 paint){
	vec3 light = pow(clamp(paint,vec3(.001),vec3(1.)),vec3(2.2));
	return graded ? uncurve(light*level) : light;
}

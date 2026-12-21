// The satellites are specified in the host's local kpc frame.
uniform bool uSatellites = false;
uniform vec4 uCentres[2];
uniform vec4 uAxes[2];

// Project a prolate Plummer profile. The projected major variance is b²
// plus the squared length of the projected focal vector.
float companion_light(vec3 o, vec3 d, vec4 centre, vec4 axis) {
	vec3 p = centre.xyz - o;
	float t = dot(p, d);
	if (t <= 0.0) return 0.0;
	vec3 delta = p - d * t;
	vec3 focus = axis.xyz - dot(axis.xyz, d) * d;
	float b2 = axis.w + 0.25 * t * t * uPix * uPix;
	float a2 = b2 + dot(focus, focus);
	float along = dot(delta, focus);
	float r2 = max(dot(delta, delta) - along * along / a2, 0.0) / b2;
	return centre.w / (sqrt(a2 * b2) * (1.0 + r2) * (1.0 + r2));
}

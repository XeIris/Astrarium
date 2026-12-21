// The satellites and jet are specified in the host's local kpc frame.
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

// Closest approach of the viewing ray to the approaching jet. Its opening and
// knots are in kpc, and the projected length in the portrait is 1.5 kpc.
float optical_jet(vec3 o, vec3 d) {
	vec3 axis = normalize(vec3(0.274, 0.443, 0.854));
	float a = dot(axis, d);
	float t = (a * dot(o, d) - dot(o, axis)) / -max(1.0 - a * a, 1e-6);
	float s = t * a - dot(o, d);
	if (t < 0.0 || t > 5.3 || s < 0.0) return 0.0;
	// Displace the axis in its normal plane and find the closest point
	// again. The bend is fixed in space as the observer moves around the jet.
	vec3 side = normalize(cross(axis, vec3(0.85, 0.26, -0.41)));
	float bend = 0.58 * sin(t * 6.0) + 0.38 * sin(t * 18.0) - 2.9 * smoothstep(4.05, 5.3, t);
	vec3 shifted = o + side * (0.0035 + t * 0.00425) * bend;
	t = (dot(shifted, axis) - a * dot(shifted, d)) / max(1.0 - a * a, 1e-6);
	s = t * a - dot(shifted, d);
	if (t < 0.0 || t > 5.3 || s < 0.0) return 0.0;
	vec3 delta = shifted + s * d - t * axis;
	float width = 0.0035 + t * 0.00425;
	float resolved = width / max(s * uPix, 1e-6);
	float r2 = width * width + 0.25 * s * s * uPix * uPix;
	vec4 q = (vec4(t) - vec4(0.25, 0.9, 1.7, 2.4)) / vec4(0.08, 0.2, 0.23, 0.18);
	vec3 p = (vec3(t) - vec3(3.5, 4.1, 4.96)) / vec3(0.2, 0.25, 0.19);
	float knots = dot(exp(-q*q), vec4(2.0, 1.5, 0.6, 1.2)) + dot(exp(-p*p), vec3(6.5, 1.65, 0.18));
	float ripple = 0.57 * sin(t * 31.0 + 1.6 * sin(12.0 * t)) + 0.42 * sin(49.0 * t + 0.9);
	knots *= 1.0 + ripple * smoothstep(0.7, 2.5, resolved);
	return (0.12 + knots) * exp(-0.5 * dot(delta, delta) / r2) * width * width / r2 * (1.0 - smoothstep(4.15, 5.3, t));
}

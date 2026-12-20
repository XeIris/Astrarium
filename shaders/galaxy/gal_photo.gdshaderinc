// Visible-light imaging only. The telescope fields encode azimuthal contrasts and
// colour indices in the disc frame, never a sky image or an absolute flux.
uniform float uPhoto = 0.0;
uniform sampler2D uSurvey : filter_linear_mipmap, repeat_disable;
uniform float uSurveyHalf = 0.0;
uniform vec4 uResponse = vec4(1.0);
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

// The thin star-forming layer, sampled at the plane crossing like the turbulent
// medium. Fade at grazing incidence where a projected column is no longer local.
vec4 survey(vec3 o, vec3 d) {
	if (uSurveyHalf == 0.0 || o.y * d.y >= 0.0) return vec4(1.0, 1.0, 1.0, 0.0);
	float t = -o.y / d.y;
	vec2 p = (o + d * t).xz;
	if (dot(p, p) > uSurveyHalf * uSurveyHalf) return vec4(1.0, 1.0, 1.0, 0.0);
	vec2 uv = p / (2.0 * uSurveyHalf) + 0.5;
	float scale = float(textureSize(uSurvey, 0).x) / (2.0 * uSurveyHalf);
	float lod = log2(max(1.0, t * uPix * scale * inversesqrt(abs(d.y))));
	vec4 f = textureLod(uSurvey, uv, lod);
	float w = f.a * smoothstep(0.035, 0.18, abs(d.y)) * smoothstep(0.25, 1.4, abs(o.y));
	float light = exp2((f.r - 0.5) * 5.0 * uResponse.x);
	float blue = (f.g - 0.5) * 3.0;
	vec3 rgb = exp2(vec3(-blue, 0.0, blue) * 1.05);
	rgb += vec3(4.2, 0.18, 0.86) * f.b;
	return vec4(light * rgb, w);
}

// Closest approach of the viewing ray to the approaching jet. Its opening and
// knots are in kpc, and the projected length in the portrait is 1.5 kpc.
float optical_jet(vec3 o, vec3 d) {
	vec3 axis = normalize(vec3(0.274, 0.443, 0.854));
	float a = dot(axis, d);
	float t = (a * dot(o, d) - dot(o, axis)) / -max(1.0 - a * a, 1e-6);
	float s = t * a - dot(o, d);
	if (t < 0.0 || t > 5.3 || s < 0.0) return 0.0;
	vec3 delta = o + s * d - t * axis;
	float width = 0.0035 + t * 0.00425;
	// The optical ridge meanders within the opening cone.
	float resolved = width / max(s * uPix, 1e-6);
	float bend = 0.72 * sin(t * 6.0) + 3.1 * smoothstep(4.05, 5.3, t);
	delta += vec3(-0.34, 0.87, -0.35) * width * bend * smoothstep(0.3, 1.5, resolved);
	float r2 = width * width + 0.25 * s * s * uPix * uPix;
	vec4 q = (vec4(t) - vec4(0.25, 0.9, 1.7, 2.4)) / vec4(0.08, 0.2, 0.23, 0.18);
	vec3 p = (vec3(t) - vec3(3.5, 4.1, 4.96)) / vec3(0.2, 0.25, 0.19);
	float knots = dot(exp(-q*q), vec4(2.0, 1.5, 0.6, 1.2)) + dot(exp(-p*p), vec3(5.5, 1.2, 0.3));
	float ripple = 0.45 * sin(t * 31.0 + 1.6 * sin(12.0 * t)) + 0.36 * sin(49.0 * t + 0.9);
	knots *= 1.0 + ripple * smoothstep(0.7, 2.5, resolved);
	return (0.12 + knots) * exp(-0.5 * dot(delta, delta) / r2) * width * width / r2 * (1.0 - smoothstep(4.15, 5.3, t));
}

#ifndef NO_ISM
// The external Milky Way has no reference photograph. Break up the maser ridges
// with the same turbulent field, on larger scales that corotate with the arms.
vec3 milky_way(vec3 p, vec2 medium, vec3 disc) {
	vec2 q = vec2(dot(p.xz, uArmRot), dot(p.zx, uArmRot * vec2(1.0, -1.0)));
	vec2 flow = textureLod(uISM, q / 65.0, 0.0).rg;
	vec2 knots = textureLod(uISM, q / 23.0, 0.0).rg;
	float r = length(q);
	vec2 across = (flow * 0.28 + knots * 0.10) * smoothstep(2.0, 7.0, r);
	float arm = gal_arm_map3(p + vec3(across.x, 0.0, across.y)).r;
	float strength = smoothstep(3.0, 5.5, r) * (1.0 - smoothstep(10.0, 17.5, r));
	float young = (0.09 + smoothstep(0.0, 1.5, arm)) * strength;
	float clouds = clamp(medium.y * medium.y * exp(0.32 * flow.x + 0.25 * knots.y), 0.1, 6.0);
	vec3 blue = vec3(1.35, 2.15, 4.0) * clouds * young;
	vec3 pink = vec3(12.0, 0.3, 0.6) * smoothstep(2.2, 5.0, clouds) * young;
	float shadow = exp(-0.28 * min(medium.x, 5.0) * strength);
	vec2 bar = vec2(dot(p.xz, uBar.xy), dot(p.zx, uBar.xy * vec2(1.0, -1.0))) / vec2(4.6, 1.4);
	float old = exp(-dot(bar, bar)) * 6.0;
	return disc * (vec3(0.63, 0.78, 1.24) + vec3(1.0, 0.78, 0.5) * old + blue + pink) * shadow;
}
#endif

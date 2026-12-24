// Stellar light and V extinction at a point along a ray, in galaxy-local kpc.
// The same field attenuates the diffuse emission and individual H II regions.
uniform sampler3D uClouds : filter_linear, repeat_enable;
uniform sampler3D uSurveyDust : filter_linear, repeat_disable;
uniform float uAssociations = 0.0;
uniform float uSurveyRadius = 0.0;
uniform float uPhoto = 0.0;
uniform int uMedium = 0;
uniform vec2 uBarAxis = vec2(1.0, 0.0);
const int MW = 1;
const int WHIRLPOOL = 2;
const int ANDROMEDA = 3;
const int TRIANGULUM = 4;
const int LMC = 5;
const int SMC = 6;
const int COMPANION = 7;
const int SOMBRERO = 8;

float gaussian(float x) {
	return exp(-0.5 * x * x);
}

vec3 pattern_coordinates(vec3 p) {
	return vec3(dot(p.xz, uArmRot), p.y, dot(p.zx, uArmRot * vec2(1.0, -1.0)));
}

// Each octave uses a different orientation. Attenuate unresolved features over
// the pixel cone and the length of the integration segment, including edge-on.
vec4 cloud_octave(vec3 q, float spacing, float footprint) {
	float w = 1.0 - smoothstep(0.45 * spacing, 2.0 * spacing, footprint);
	if (w <= 0.0) return vec4(0.0);
	return (textureLod(uClouds, q / (float(textureSize(uClouds, 0).x) * spacing), 0.0) - 0.5) * (w * 5.6);
}

vec4 turbulence(vec3 p, float footprint) {
	vec3 q = pattern_coordinates(p) + vec3(7.17, 3.21, -8.34) * float(uMedium);
	vec4 a = cloud_octave(q, 0.68, footprint);
	vec3 f = q + vec3(a.z, a.w, a.y) * 0.11;
	vec4 b = cloud_octave(f.yzx, 0.226, footprint);
	f += vec3(b.w, b.z, b.x) * 0.05;
	vec4 c = cloud_octave(f.zxy, 0.079, footprint);
	vec4 e = cloud_octave(f, 0.028, footprint);
	vec4 h = cloud_octave(f.yxz, 0.011, footprint);
	return 0.45 * a + 0.55 * b + 0.60 * c + 0.60 * e + 0.56 * h;
}

// Lognormal clumps and thin folds in a continuous three-dimensional medium.
float clump_density(vec4 n) {
	float fold = gaussian((n.y + 0.23 * n.z) * 5.0);
	return clamp(exp(0.94 * n.x - 0.48) * (0.48 + 2.6 * fold), 0.04, 13.0);
}

// The infrared fit gives the large-scale distribution. Turbulence supplies
// the unresolved folds. The stored square root preserves faint outer clouds.
float survey_opacity(vec3 p, float model, vec4 n, float weight) {
	if (uSurveyRadius <= 0.0) return model;
	float height = uMedium == LMC || uMedium == SMC ? 8.0 : 1.0;
	if (uMedium == SOMBRERO) height = 0.12;
	vec3 uvw = p.xzy / vec3(vec2(2.0 * uSurveyRadius), height) + 0.5;
	float observed = 0.0;
	if (all(lessThan(abs(uvw - 0.5), vec3(0.5)))) {
		float s = textureLod(uSurveyDust, uvw, 0.0).r;
		observed = 16.0 * s * s * (0.46 + 0.54 * clump_density(n));
	}
	return mix(model, observed, weight);
}

float whirlpool_dust(float base, vec3 p, vec4 n) {
	float r = length(p.xz);
	float lanes = min(base, 10.0) * (1.0 - 0.94 * smoothstep(5.0, 8.5, r));
	// Even the inter-arm gas obscures embedded sources along a grazing ray.
	float thin = gaussian((p.y + 0.018 * n.y) / 0.055) * (1.0 - smoothstep(6.0, 9.0, r));
	return survey_opacity(p, (lanes + 0.46 * thin) * clump_density(n), n, 0.56);
}

#ifndef HII_ONLY
// Relative passband response for the associations and the ionised gas around
// them. The youngest concentrations are embedded in the same clouds as the dust.
vec3 young_light(float j, vec4 n) {
	float sites = 0.72 * n.z + 0.55 * n.x + 0.28 * n.w;
	float hot = clamp(exp(1.42 * sites - 0.86), 0.06, 18.0);
	float line = smoothstep(2.0, 2.95, sites) * hot;
	if (uMedium == MW) line = 1.8 * smoothstep(1.56, 2.85, sites) * hot;
	float knots = smoothstep(1.15, 2.1, n.w + 0.48 * n.z);
	hot *= 0.84 + 2.4 * knots;
	line *= 0.66 + 3.2 * knots;
	return j * (vec3(0.72, 1.03, 1.63) * hot + vec3(7.9, 0.14, 0.55) * line);
}

vec3 medium_light(vec3 p, float r, vec3 arm, float jd, float jy, float footprint,
		vec3 old, vec3 young, inout float opacity) {
	vec4 n = turbulence(p, footprint);
	float dust = clump_density(n);
	float h = p.y + 0.038 * n.w;
	float gas = gaussian(h / 0.097);
	float variation = clamp(1.0 + 0.14 * n.z, 0.3, 1.8);
	vec3 stars = old * variation;
	float birth = 0.0;
	if (uMedium == WHIRLPOOL) {
		opacity = whirlpool_dust(opacity, p, n);
		float core = 1.0 - smoothstep(0.0, 4.0, r);
		// A narrower ridge inside the break of the two broad stellar arms.
		float phase = atan(p.z, p.x + 1e-7) - 2.13 - 2.35 * log(max(r, 0.1) / 4.9);
		float arm_light = cos(2.0 * phase + 0.24 * n.y) * smoothstep(1.0, 2.6, r)
			* (1.0 - smoothstep(5.4, 6.7, r));
		float taper = exp(-0.87 * max(r - 5.45, 0.0));
		stars *= mix(vec3(0.66, 0.75, 0.85), vec3(1.45, 1.20, 1.05), core) * taper * (1.05 + 0.54 * arm_light);
		birth = (jy * 0.85 + jd * gas * max(arm_light, 0.0)) * taper;
		// The outer arm continues through the footprint of NGC 5195.
		float bridge = gaussian((p.x + 7.85) / 1.43) * gaussian((p.z + 0.39 * p.x - 0.27 + n.y * 0.15) / 0.72);
		stars += vec3(0.90, 1.05, 1.34) * 3.7e8 * bridge * gaussian(h / 0.22) * variation;
	} else if (uMedium == MW) {
		vec2 bar = vec2(dot(p.xz, uBar.xy), dot(p.zx, uBar.xy * vec2(1.0, -1.0))) / vec2(6.88, 1.18);
		float ridge = smoothstep(0.0, 1.5, arm.r);
		float band = smoothstep(3.0, 5.5, r) * (1.0 - smoothstep(10.0, 17.5, r));
		stars *= vec3(0.44, 0.64, 1.11) + vec3(11.4, 10.68, 6.7) * exp(-dot(bar, bar));
		// The old stellar spiral has two strong arms. Young associations
		// also follow the weaker, independently measured maser ridges.
		float major = clamp(0.5 + 0.5 * arm.b * exp((r - uSpiral.y) / uSpiral.z), 0.0, 1.0);
		float disc = gaussian((r - 16.0) / 4.35) * smoothstep(3.0, 6.5, r);
		stars *= 1.0 - 0.86 * gaussian((r - 4.88) / 1.42);
		float crest = smoothstep(0.835, 1.0, major + 0.038 * n.y);
		major = smoothstep(0.12, 1.0, major + 0.040 * n.y);
		stars += jd * vec3(0.78, 1.03, 1.77) * (2.7 + 4.3 * major * major + 3.45 * crest + 1.80 * ridge) * disc * variation;
		stars *= 1.0 - 0.81 * smoothstep(20.0, 26.0, r);
		stars *= vec3(0.89, 0.99, 1.20);
		stars += vec3(1.12, 0.97, 0.52) * 4.8e8 * exp(-dot(bar, bar)) * gaussian(h / 0.22);
		float spur = crest * crest * disc * (1.0 - smoothstep(18.5, 23.0, r));
		opacity *= 1.0 + 0.75 * crest;
		opacity += 5.0 * spur * gaussian(h / 0.045);
		birth = jd * 50.0 * spur * gas + (0.14 + 1.32 * major) * jy + jd * (0.10 + ridge) * band * (3.8 + 22.0 * major) * gas;
		opacity = opacity * dust + 1.8 * survey_opacity(pattern_coordinates(p), 0.0, n, uAssociations);
	} else if (uMedium == ANDROMEDA) {
		// The broad HELGA rings split into dusty ridges across the inclined disc.
		float radius = length(p.xz + vec2(1.1, 0.45)) + n.w * 0.23;
		float wave = sin(2.0 * atan(p.z, p.x + 1e-7) + 7.5 * log(r + 0.5));
		float rings = gaussian((radius - 10.5 - 0.87 * wave) / 1.15)
			+ 0.6 * gaussian((r - 15.5 - 0.94 * wave) / 1.0) + 0.17 * gaussian((r - 5.4) / 0.7);
		float lanes = gaussian((radius - 10.02 - 0.85 * wave) / 0.28)
			+ 0.67 * gaussian((r - 14.8 - wave) / 0.31);
		float fade = exp(-0.235 * max(r - 11.0, 0.0));
		opacity = (0.36 + 2.9 * rings + 6.2 * lanes) * gas * (0.52 + 0.70 * dust) * fade;
		opacity = survey_opacity(p, opacity, n, 0.72);
		stars *= vec3(0.29, 0.47, 0.70) * (1.0 + 0.74 * rings) * fade;
		birth = jd * gas * (0.04 + 1.95 * rings) * fade;
	} else if (uMedium == TRIANGULUM) {
		float ridge = 0.5 + 0.5 * cos(2.0 * atan(p.z, p.x + 1e-7) + 4.5 * log(r + 0.2) + 0.65 * n.y);
		float outer = smoothstep(2.4, 3.9, r) * ridge * ridge;
		opacity = (0.44 + 1.35 * outer) * gas * dust * gaussian(r / 4.2);
		opacity = survey_opacity(p, opacity, n, 0.72);
		float fade = exp(-0.37 * max(r - 4.0, 0.0));
		float asymmetry = dot(p.xz, vec2(-0.85, 0.53)) / (r + 0.3);
		fade *= 1.0 + 0.28 * asymmetry * smoothstep(3.1, 5.4, r);
		stars *= mix(vec3(1.09, 0.99, 0.92), vec3(0.67, 0.75, 1.04), smoothstep(1.5, 5.0, r)) * fade;
		birth = (jy * 0.76 + jd * (0.09 + 0.93 * outer) * gas) * fade;
	} else if (uMedium == LMC) {
		// Use the measured line of nodes and offset the bar from the outer disc.
		vec2 q = p.xz - vec2(-0.44, 0.62);
		vec2 axis = uBarAxis;
		float major = dot(q, axis);
		float minor = dot(q.yx, axis * vec2(1.0, -1.0));
		float bar = gaussian(major / 1.27) * gaussian((minor + 0.10 * n.y) / 0.37);
		float spur = gaussian((length(q) - 2.15 - 0.24 * n.y) / 0.47);
		float dor = gaussian(length(p.xz - vec2(-1.4, 1.1)) / 0.38);
		float outer = 1.0 - smoothstep(2.5, 5.3, r);
		opacity = survey_opacity(p, (0.4 + 0.68 * spur) * dust * gas * outer, n, 0.96);
		stars *= vec3(0.80, 0.96, 1.18) * clamp(0.70 + n.x * 0.28, 0.1, 2.6);
		bar *= clamp(1.0 + 0.4 * n.z, 0.22, 2.0);
		stars = stars * (0.20 + 0.72 * smoothstep(1.2, 3.6, r) * outer) + vec3(1.22, 0.99, 0.80) * 1.61e8 * bar * gaussian(h / 0.36);
		birth = jd * (0.05 + 0.41 * spur + 6.0 * dor) * gaussian(h / 0.16) * outer;
	} else if (uMedium == SMC) {
		// A tilted bar with an asymmetric wing at a different depth.
		vec2 bar = vec2(dot(p.xz, vec2(0.66, -0.75)), dot(p.xz, vec2(0.75, 0.66)));
		float ridge = gaussian(bar.x / 0.84) * gaussian((bar.y + 0.11 * n.x) / 0.42);
		float wing = gaussian(length(p.xz + vec2(1.38, 0.17)) / 0.50);
		float gas3 = (ridge + 0.26 * wing) * gaussian((h - 0.29 * bar.x) / 0.47);
		opacity = survey_opacity(p, 0.38 * dust * gas3, n, 0.91);
		stars = vec3(1.06, 1.01, 0.96) * 2.0e7 * variation * ridge * gaussian((h - 0.35 * bar.x) / 0.68);
		birth = 1.95e7 * gas3;
	} else if (uMedium == COMPANION) {
		float lane = p.x + 0.35 * p.z - 1.24 + 0.19 * n.x;
		float bar = gaussian((p.x + 0.3 * p.z) / 0.76) * gaussian(p.z / 1.85);
		opacity = (0.68 + 11.0 * gaussian(lane / 0.23)) * dust * gas * gaussian(r / 2.35);
		stars = vec3(1.35, 1.05, 0.78) * 3.4e8 * bar * variation * gaussian(h / 0.36);
		birth = 6.0e7 * gaussian(lane / 0.18) * gas * gaussian(r / 2.3);
	} else if (uMedium == SOMBRERO) {
		// The IR residual modulates the narrow rings, retaining their vertical scale.
		float ir = survey_opacity(p, 0.0, n, 1.0);
		float haze = gaussian((r - 7.23) / 0.89) * gaussian((p.y + 0.011 * n.y) / 0.018);
		opacity = opacity * (0.24 + 1.42 * dust + 0.12 * ir) + 0.55 * ir + 6.1 * haze * dust;
		opacity *= (0.29 + 0.69 * smoothstep(5.2, 6.0, r) + 1.55 * gaussian((r - 6.86) / 0.70))
			* (1.0 - 0.62 * smoothstep(8.15, 9.6, r));
		// Blue-white stellar layer visible just inside the dark ring.
		float inner = gaussian((r - 5.6) / 1.1) * gaussian(h / 0.10);
		vec3 lane = vec3(0.91, 1.0, 1.13) * 1.65e8 * inner * variation;
		return (old + young + lane) * (1.0 - 0.86 * smoothstep(7.8, 11.5, r));
	}
	return stars + young_light(birth, n);
}
#endif

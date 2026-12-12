// Shared UBO layout, ray reconstruction, Schwarzschild Binet outgoing quadrature,
// and volumetric Page–Thorne disc shading for shaders/lens/*.glsl.

#define MAX_HOLES 2
#define LENS_PI 3.141592653589793
#define LENS_CRIT_INVB2 (4.0 / 27.0)
// Reference radius of the flaring law, in r_s (the Schwarzschild ISCO).
#define R_FLARE 3.0

layout(set = 0, binding = 2, std140) uniform Params {
	vec4 holePosRs[MAX_HOLES];   // xyz position (camera-relative scene units), w = r_s
	vec4 holeSpin[MAX_HOLES];    // a* (prograde with the disc), ISCO in r_s, 1/peak Page–Thorne flux, √(r_isco/M)
	vec4 holeRoot[MAX_HOLES];    // xyz roots of x³ − 3x + 2a*, w = r_+ (scene units)
	vec4 holeCoef[MAX_HOLES];    // xyz Page–Thorne log coefficients, w = maxDiscH (scene units)
	vec4 camRight;               // xyz camera right, w = tan(fov/2)
	vec4 camUp;                  // xyz camera up, w = rsMax
	vec4 camBack;                // xyz camera back, w = far escape radius
	vec4 camPosFov;              // xyz camera position (0 under the floating origin), w unused
	vec4 misc0;                  // aspect, time, discIntensity, discTemp
	vec4 misc1;                  // discTpeakPhys, discOuter, holeCount, maxSteps
} P;

#define camPos P.camPosFov.xyz
#define aspect P.misc0.x
#define time P.misc0.y
#define discIntensity P.misc0.z
#define discTemp P.misc0.w
// The disc's true peak temperature (K) from the hole's mass, for the imaging bands.
#define discTpeakPhys P.misc1.x
// Outer edge of the disc, in r_s.
#define discOuter P.misc1.y

vec3 lens_ray_dir(ivec2 px, ivec2 sz) {
	// Image row zero and SCREEN_UV are top-down; NDC points up.
	vec2 vUv = vec2((float(px.x) + 0.5) / float(sz.x), 1.0 - (float(px.y) + 0.5) / float(sz.y));
	vec2 ndc = vUv * 2.0 - 1.0;
	ndc.x *= aspect;
	float f = P.camRight.w;
	vec3 rl = normalize(vec3(ndc.x * f, ndc.y * f, -1.0));
	return normalize(P.camRight.xyz * rl.x + P.camUp.xyz * rl.y + P.camBack.xyz * rl.z);
}

// Flaring scale height in r_s units (H/R ≈ 0.05, flaring outward as r^(9/8)).
float scaleHeightRs(float rRs) {
	float x = rRs * (1.0 / R_FLARE);
	return 0.045 * x * sqrt(sqrt(sqrt(x))) + 0.012;
}

float scaleHeight(float r, float rs) {
	return rs * scaleHeightRs(r / rs);
}

// Solves u_t²(1 − u_t) = invB2 for the turning point u_t ∈ (0, 2/3), valid for invB2 < 4/27.
// Near the double root u_t = 2/3, the quadratic branch avoids Newton stagnation.
float schw_solve_ut(float invB2) {
	float ut = invB2 > 0.10
		? (2.0 / 3.0) - sqrt(max(LENS_CRIT_INVB2 - invB2, 0.0))
		: sqrt(max(invB2, 0.0));
	for (int i = 0; i < 4; i++) {
		float fv = ut * ut * (1.0 - ut) - invB2;
		float df = ut * (2.0 - 3.0 * ut);
		ut -= fv / max(df, 1e-12);
	}
	return clamp(ut, 0.0, 0.6666666);
}

// 6-point Gauss–Legendre nodes and weights on [0, 1].
const float LENS_GL6_T[6] = float[6](
	0.03376524, 0.16939531, 0.38069041, 0.61930959, 0.83060469, 0.96623476
);
const float LENS_GL6_W[6] = float[6](
	0.08566225, 0.18038079, 0.23395697, 0.23395697, 0.18038079, 0.08566225
);

// Exact ∫₀^u₀ dw / √(invB2 − w²(1 − w)) for sub-critical invB2 < 4/27 via w = u_t sin θ,
// cancelling the turning-point singularity identically (< 1e-5 rad for u_t <= 0.60).
float schw_out_dphi_sub(float u0, float ut) {
	float th0 = asin(clamp(u0 / max(ut, 1e-20), 0.0, 1.0));
	float acc = 0.0;
	for (int i = 0; i < 6; i++) {
		float s = sin(th0 * LENS_GL6_T[i]);
		float q = ut * (1.0 + s + s * s) / (1.0 + s);
		float sq = sqrt(max(1.0 - q, 1e-12));
		acc += LENS_GL6_W[i] * (q / (sq * (1.0 + sq)));
	}
	return th0 * (1.0 + acc);
}

// Exact ∫₀^u₀ dw / √(invB2 − w²(1 − w)) for super-critical outgoing rays (invB2 >= 4/27),
// where the integrand has no turning point on [0, u₀].
float schw_out_dphi_sup(float u0, float invB2) {
	float acc = 0.0;
	for (int i = 0; i < 6; i++) {
		float w = u0 * LENS_GL6_T[i];
		acc += LENS_GL6_W[i] * inversesqrt(max(invB2 - w * w * (1.0 - w), 1e-12));
	}
	return u0 * acc;
}

// Orthonormal orbital-plane basis (er = camera radial unit vector, et = tangent in ray plane)
// for a single Schwarzschild hole at P.holePosRs[0]. Returns true when sinA < 1e-6 (near-radial).
bool lens_binet_plane(vec3 rd, out vec3 er, out vec3 et, out float R0, out float cosA, out float sinA) {
	vec3 rel0 = camPos - P.holePosRs[0].xyz;
	R0 = length(rel0);
	er = rel0 / max(R0, 1e-20);
	cosA = dot(rd, er);
	vec3 perp = rd - er * cosA;
	sinA = length(perp);
	if (sinA < 1e-6) {
		vec3 refAxis = abs(er.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
		et = normalize(cross(er, refAxis));
		sinA = 1e-6;
		return true;
	}
	et = perp / sinA;
	return false;
}

#ifdef LENS_DISC_SHADING
// Two-octave smoothstep fBm prebaked into tNoise (64^3, period 16 coarse cells):
// fbm2 is a single hardware trilinear fetch, and 4-octave fbm pairs two fetches
// with an irrational scale/offset so the full 1 : 1/2 : 1/4 : 1/8 spectrum is preserved.
float fbm2(vec3 p) {
	return textureLod(tNoise, p * (1.0 / 16.0), 0.0).r;
}

// Stellar.BB_LUT: Planck × CIE 1931 → linear sRGB, peak 1, log T 800–42 000 K.
const vec3 BB_LUT[48] = vec3[48](
	vec3(1.0000, 0.0000, 0.0000), vec3(1.0000, 0.0034, 0.0000), vec3(1.0000, 0.0178, 0.0000), vec3(1.0000, 0.0349, 0.0000),
	vec3(1.0000, 0.0549, 0.0000), vec3(1.0000, 0.0776, 0.0000), vec3(1.0000, 0.1030, 0.0000), vec3(1.0000, 0.1313, 0.0000),
	vec3(1.0000, 0.1622, 0.0000), vec3(1.0000, 0.1960, 0.0000), vec3(1.0000, 0.2324, 0.0000), vec3(1.0000, 0.2713, 0.0096),
	vec3(1.0000, 0.3128, 0.0280), vec3(1.0000, 0.3566, 0.0523), vec3(1.0000, 0.4025, 0.0837), vec3(1.0000, 0.4503, 0.1228),
	vec3(1.0000, 0.4997, 0.1705), vec3(1.0000, 0.5503, 0.2275), vec3(1.0000, 0.6018, 0.2942), vec3(1.0000, 0.6538, 0.3707),
	vec3(1.0000, 0.7058, 0.4571), vec3(1.0000, 0.7574, 0.5527), vec3(1.0000, 0.8081, 0.6570), vec3(1.0000, 0.8574, 0.7689),
	vec3(1.0000, 0.9050, 0.8870), vec3(0.9901, 0.9411, 1.0000), vec3(0.8802, 0.8746, 1.0000), vec3(0.7913, 0.8183, 1.0000),
	vec3(0.7187, 0.7704, 1.0000), vec3(0.6590, 0.7295, 1.0000), vec3(0.6095, 0.6944, 1.0000), vec3(0.5682, 0.6641, 1.0000),
	vec3(0.5335, 0.6379, 1.0000), vec3(0.5041, 0.6152, 1.0000), vec3(0.4792, 0.5955, 1.0000), vec3(0.4579, 0.5782, 1.0000),
	vec3(0.4396, 0.5631, 1.0000), vec3(0.4238, 0.5499, 1.0000), vec3(0.4101, 0.5382, 1.0000), vec3(0.3982, 0.5280, 1.0000),
	vec3(0.3877, 0.5189, 1.0000), vec3(0.3786, 0.5108, 1.0000), vec3(0.3706, 0.5036, 1.0000), vec3(0.3635, 0.4972, 1.0000),
	vec3(0.3572, 0.4915, 1.0000), vec3(0.3516, 0.4864, 1.0000), vec3(0.3466, 0.4819, 1.0000), vec3(0.3422, 0.4778, 1.0000)
);

vec3 blackbody(float T) {
	T = clamp(T, 800.0, 42000.0);
	float u = log(T * (1.0 / 800.0)) * (47.0 / 3.9608131695987696);
	int i = min(int(u), 46);
	return mix(BB_LUT[i], BB_LUT[i + 1], u - float(i));
}

// Page–Thorne effective temperature (F/F_peak)^¼ at x = √(r/M); zero at the ISCO.
float ptTempX(int k, float x) {
	vec4 s = P.holeSpin[k];
	float x0 = s.w, a = s.x;
	if (x <= x0) return 0.0;
	vec3 xr = P.holeRoot[k].xyz, c = P.holeCoef[k].xyz;
	float t = x - x0 - 1.5 * a * log(x / x0)
		- c.x * log((x - xr.x) / (x0 - xr.x))
		- c.y * log((x - xr.y) / (x0 - xr.y))
		- c.z * log((x - xr.z) / (x0 - xr.z));
	float x2 = x * x;
	float F = t / (x2 * x2 * (x2 * x - 3.0 * x + 2.0 * a));
	return sqrt(sqrt(max(F * s.z, 0.0)));
}

// Turbulent density in the co-rotating frame; `p` only supplies azimuth atan(p.z, p.x).
float discDensityRs(vec3 p, float rRs, float y, float rin) {
	float rn = (rRs - rin) / max(discOuter - rin, 1e-3);
	float edge = smoothstep(0.0, 0.10, rn) * (1.0 - smoothstep(0.55, 1.0, rn));
	float vert = exp(-0.5 * y * y);
	float ve9 = vert * edge * 9.0;
	if (ve9 <= 0.0015) return 0.0;

	float lr = log(rRs);
	float phi = atan(p.z, p.x);
	// Keplerian shear freezes the turbulence into the orbiting gas.
	float invSr = inversesqrt(rRs);
	float om = 5.0 * invSr * invSr * invSr;
	float psi = phi + om * time;

	float w = fbm2(vec3(cos(psi) * 0.55, sin(psi) * 0.55, lr * 2.0 + time * 0.03));
	psi += (w - 0.5) * 1.3;

	float arms = 0.72 + 0.28 * sin(2.0 * psi + lr * 4.5);
	float scale = arms * ve9;
	if (scale <= 0.0015) return 0.0;

	float cPsi = cos(psi), sPsi = sin(psi);
	float yv = y * 0.35;
	vec3 q1 = vec3(cPsi * 0.80, sPsi * 0.80 + yv, lr * 11.0 + time * 0.035);
	float q1a = textureLod(tNoise, q1 * (1.0 / 16.0), 0.0).r;
	// Exact upper-bound early-outs (each texture fetch ∈ [0, 1]) skip fine octaves in voids.
	float sMin = sqrt(min(0.0015 / scale, 1.0));
	if ((q1a * 0.525 + 0.54375) * 1.70 - 0.52 <= sMin) return 0.0;
	float f1 = 0.75 * q1a + 0.1875 * textureLod(tNoise, (q1 * 4.27 + 37.1) * (1.0 / 16.0), 0.0).r;
	if ((f1 * 0.70 + 0.4125) * 1.70 - 0.52 <= sMin) return 0.0;
	vec3 q2 = vec3(cPsi * 2.20, sPsi * 2.20 + yv * 2.0, lr * 30.0 - time * 0.080);
	float q2a = textureLod(tNoise, q2 * (1.0 / 16.0), 0.0).r;
	if ((f1 * 0.70 + q2a * 0.33 + 0.0825) * 1.70 - 0.52 <= sMin) return 0.0;
	float f2 = 0.75 * q2a + 0.1875 * textureLod(tNoise, (q2 * 4.27 + 37.1) * (1.0 / 16.0), 0.0).r;

	float strands = f1 * 0.70 + f2 * 0.44;
	strands = pow(clamp(strands * 1.70 - 0.52, 0.0, 1.0), 2.2);
	return strands * scale;
}

// Source function S = j/κ transported to the observer; `g` is ν_obs / ν_emit.
vec3 discSource(int k, float sr, float g, float dens, out float Tphys) {
	float Tn = ptTempX(k, sr);
	float Tpeak = mix(3200.0, 12000.0, discTemp);
	float TnFloor = max(Tn, 0.02);
	vec3 col = blackbody(Tpeak * TnFloor * g);
	Tphys = discTpeakPhys * TnFloor * g;
	float g2 = g * g;
	float emis = pow(Tn, 2.6) * (g2 * g2);
	float heat = 0.40 + 0.85 * min(dens, 1.8);
	return col * (emis * heat * discIntensity * 0.62);
}
#endif

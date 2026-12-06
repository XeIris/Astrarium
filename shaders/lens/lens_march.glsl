#[compute]
#version 450
#extension GL_EXT_shader_explicit_arithmetic_types_float16 : enable
// BLACK HOLE, pass 1: Kerr null geodesics and the volumetric disc, at the lens scale
// (physics: docs/physics/lensing.md). The sky is evaluated on the resulting
// direction field at full resolution by shaders/sky/background.
// 8x4 = 32 threads: one Apple GPU SIMD-group aligned horizontally with the disc.
layout(local_size_x = 8, local_size_y = 4) in;

//   gMarch0   disc emission (rgb), transmittance (a)
//   gMarch1   outgoing direction as a delta from the undeflected ray (rgb),
//             log of the disc's luminance-weighted mean temperature (a)
layout(rgba16f, set = 0, binding = 0) uniform restrict writeonly image2D gMarch0;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D gMarch1;
layout(r8, set = 0, binding = 3) uniform restrict image2D gDiscMask;
layout(set = 0, binding = 4) uniform sampler3D tNoise;
layout(push_constant, std430) uniform Update { vec4 disc; } update;
const float BUILD_MASK = 1.0;
const float REUSE_MASK = 2.0;

#define MAX_HOLES 2
layout(set = 0, binding = 2, std140) uniform Params {
	vec4 holePosRs[MAX_HOLES];   // xyz position (camera-relative scene units), w = r_s
	vec4 holeSpin[MAX_HOLES];    // a* (prograde with the disc), ISCO in r_s, 1/peak Page–Thorne flux, √(r_isco/M)
	vec4 holeRoot[MAX_HOLES];    // xyz roots of x³ − 3x + 2a*, w = r_+ (scene units)
	vec4 holeCoef[MAX_HOLES];    // xyz Page–Thorne log coefficients, w = maxDiscH (scene units)
	vec4 camRight;               // xyz camera right, w = tan(fov/2)
	vec4 camUp;                  // xyz camera up, w = rsMax
	vec4 camBack;                // xyz camera back, w = far escape radius
	vec4 camPosFov;              // xyz camera position (0 under the floating origin), w fov (rad)
	vec4 misc0;                  // aspect, time, discIntensity, discTemp
	vec4 misc1;                  // discTpeakPhys, discOuter, holeCount, maxSteps
} P;

// The common one-hole scene can compile away the second hole's ray and disc paths.
layout(constant_id = 0) const bool SINGLE_HOLE = false;
// A scene without spin can compile away the rotating metric from every step.
layout(constant_id = 1) const bool NON_ROTATING = false;
#define holeCount (SINGLE_HOLE ? 1 : int(P.misc1.z + 0.5))
#define camPos P.camPosFov.xyz
#define fov P.camPosFov.w
#define aspect P.misc0.x
#define time P.misc0.y
#define discIntensity P.misc0.z
#define discTemp P.misc0.w
// The disc's true peak temperature (K) from the hole's mass, for the imaging bands
// (the rendered colour is rescaled for the eye; a 10 M☉ disc is ~10⁷ K).
#define discTpeakPhys P.misc1.x
// Outer edge of the disc, in r_s. Set by where gas is actually supplied, so a
// preset that puts a star on a 6 AU orbit needs a smaller disc.
#define discOuter P.misc1.y

vec3 holePos(int k){ return P.holePosRs[k].xyz; }
float holeRs(int k){ return P.holePosRs[k].w; }
float holeA(int k){ return P.holeSpin[k].x; }
float holeRp(int k){ return P.holeRoot[k].w; }
float holeMaxDiscH(int k){ return P.holeCoef[k].w; }

#define PI 3.141592653589793
// reference radius of the flaring law, in r_s (the Schwarzschild ISCO)
#define R_FLARE 3.0

// Smoothstep trilinear value noise via the 64^3 3D lattice LUT (one hardware TMU fetch).
float16_t vnoise(vec3 p){
	vec3 i = floor(p);
	f16vec3 f = f16vec3(fract(p));
	f = f * f * (float16_t(3.0) - float16_t(2.0) * f);
	return float16_t(textureLod(tNoise, (i + vec3(f) + 0.5) * (1.0 / 64.0), 0.0).r);
}
float fbm(vec3 p){
	float16_t v = float16_t(0.0), a = float16_t(0.5);
	for(int i = 0; i < 4; i++){ v += a * vnoise(p); p = p * 2.13 + 17.3; a *= float16_t(0.5); }
	return float(v);
}
float fbm2(vec3 p){   // cheaper, for the domain warp
	return float(vnoise(p) * float16_t(0.65) + vnoise(p * 2.17 + 5.1) * float16_t(0.35));
}

// Planck locus → linear RGB. Colour comes from a temperature, never from a
// hand-picked gradient, so the disc, the stars and the redshift all agree.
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
vec3 blackbody(float T){
	T = clamp(T, 800.0, 42000.0);
	float u = log(T * (1.0 / 800.0)) * (47.0 / 3.9608131695987696);
	int i = min(int(u), 46);
	return mix(BB_LUT[i], BB_LUT[i + 1], u - float(i));
}

// disc

// Flaring scale height. Thin discs run H/R ≈ 0.05 and flare outward as r^(9/8).
float scaleHeight(float r, float rs){
	float x = r / (R_FLARE * rs);
	float s8 = sqrt(sqrt(sqrt(x)));
	return rs * (0.045 * x * s8 + 0.012);
}

// Page–Thorne effective temperature (F/F_peak)^¼ at x = √(r/M); zero at the ISCO.
float ptTempX(int k, float x){
	vec4 s = P.holeSpin[k];
	float x0 = s.w, a = s.x;
	if(x <= x0) return 0.0;
	vec3 xr = P.holeRoot[k].xyz, c = P.holeCoef[k].xyz;
	float t = x - x0 - 1.5 * a * log(x / x0)
		- c.x * log((x - xr.x) / (x0 - xr.x))
		- c.y * log((x - xr.y) / (x0 - xr.y))
		- c.z * log((x - xr.z) / (x0 - xr.z));
	float x2 = x * x;
	float F = t / (x2 * x2 * (x2 * x - 3.0 * x + 2.0 * a));
	return sqrt(sqrt(max(F * s.z, 0.0)));
}

// Turbulent density in the co-rotating frame — the strands.
float discDensity(vec3 p, float rs, float r, float y, float rin){
	float rRs = r / rs;
	// Taper both edges first so empty/tail samples skip all 10 octaves of 3D noise.
	float rn = (rRs - rin) / max(discOuter - rin, 1e-3);
	float edge = smoothstep(0.0, 0.10, rn) * (1.0 - smoothstep(0.55, 1.0, rn));
	float vert = exp(-0.5 * y * y);
	float ve9 = vert * edge * 9.0;
	if(ve9 <= 0.0015) return 0.0;

	float lr  = log(rRs);
	float phi = atan(p.z, p.x);

	// Keplerian shear. Everything downstream is evaluated at ψ, so the pattern
	// is frozen into the flow: it orbits with the gas rather than sliding over it.
	float invSr = inversesqrt(rRs);
	float om  = 5.0 * invSr * invSr * invSr;
	float psi = phi + om * time;

	// low-frequency warp braids neighbouring strands over one another
	float w = fbm2(vec3(cos(psi) * 0.55, sin(psi) * 0.55, lr * 2.0 + time * 0.03));
	psi += (w - 0.5) * 1.3;

	// a pair of broad spiral density waves, wound by the same shear
	float arms = 0.72 + 0.28 * sin(2.0 * psi + lr * 4.5);
	float scale = arms * ve9;
	if(scale <= 0.0015) return 0.0;

	// Anisotropic noise: small azimuthal radius, large radial multiplier, so features
	// are long and thin. The y term keeps it 3D.
	float cPsi = cos(psi), sPsi = sin(psi);
	float yv = y * 0.35;
	vec3 q1 = vec3(cPsi * 0.80, sPsi * 0.80 + yv, lr * 11.0 + time * 0.035);
	float f1 = fbm(q1);
	// Skip the second 4-octave fBm when even its upper bound (0.9375) cannot clear 0.0015.
	float sMin = sqrt(min(0.0015 / scale, 1.0));
	if((f1 * 0.70 + 0.4125) * 1.70 - 0.52 <= sMin) return 0.0;
	vec3 q2 = vec3(cPsi * 2.20, sPsi * 2.20 + yv * 2.0, lr * 30.0 - time * 0.080);
	float f2 = fbm(q2);

	float strands = f1 * 0.70 + f2 * 0.44;
	// Contrast curve. The disc is optically thick, so structure is only visible
	// where the optical depth swings from ≫1 (opaque filament) to ≪1 (gap).
	strands = pow(clamp(strands * 1.70 - 0.52, 0.0, 1.0), 2.2);

	return strands * scale;
}

// The source function S = j/κ, already transported to the observer. Independent of
// density: an optically thick medium's brightness is set by temperature. `g` is the
// frequency ratio observed/emitted.
vec3 discSource(int k, float sr, float g, float dens, out float Tphys){
	float Tn = ptTempX(k, sr);

	// Peak colour temperature — the "Disc Temp" control, deliberately rescaled so
	// the visible gradient spans the same SHAPE the true profile has.
	float Tpeak = mix(3200.0, 12000.0, discTemp);
	float TnFloor = max(Tn, 0.02);
	float Temit = Tpeak * TnFloor;

	// T_obs = g·T_emit — the approaching limb is genuinely hotter-looking.
	vec3 col = blackbody(Temit * g);

	// The physically true observed temperature, carried alongside the colour.
	Tphys = discTpeakPhys * TnFloor * g;

	// I_obs ∝ g⁴ (Liouville, bolometric), radial falloff softened to T^2.6.
	float g2 = g * g;
	float emis = pow(Tn, 2.6) * (g2 * g2);

	// Turbulent heating concentrated in the dense filaments.
	float heat = 0.40 + 0.85 * min(dens, 1.8);

	return col * (emis * heat * discIntensity * 0.62);
}

// Kerr–Schild Cartesian form, with the spin along +Z (docs/physics/lensing.md):
// g = η + f k⊗k, f = 2r³/(r⁴ + a²Z²) and k = (1, (rX + aY)/(r² + a²), (rY − aX)/(r² + a²), Z/r),
// where r solves (X² + Y²)/(r² + a²) + Z²/r² = 1. Units of M.
void kerrSchild_init(vec3 X, float a, out float r, out float f, out vec3 k){
	if(NON_ROTATING || a == 0.0){
		r = max(length(X), 1e-6);
		float inv_r = 1.0 / r;
		k = X * inv_r;
		f = 2.0 * inv_r;
		return;
	}
	float a2 = a * a, z2 = X.z * X.z;
	float w = dot(X, X) - a2;
	float s = sqrt(0.25 * w * w + a2 * z2);
	float r2 = max(w >= 0.0 ? 0.5 * w + s : a2 * z2 / max(s - 0.5 * w, 1e-30), 1e-12);
	r = sqrt(r2);
	float inv_r = 1.0 / r;
	float inv_q = 1.0 / (r2 * r2 + a2 * z2);
	float inv_s = 1.0 / (r2 + a2);
	f = 2.0 * r * r2 * inv_q;
	k = vec3((r * X.x + a * X.y) * inv_s, (r * X.y - a * X.x) * inv_s, X.z * inv_r);
}

// Kerr–Schild step contribution in KS coordinates: fuses df and dkP along gr so
// fewer registers stay live across the 320-step rotating-hole loop.
void kerrSchild_step(vec3 X, float a, vec3 P, float pt, out float r, out vec3 dv_ks, out vec3 dp_ks){
	float a2 = a * a, z2 = X.z * X.z;
	float w = dot(X, X) - a2;
	float s = sqrt(0.25 * w * w + a2 * z2);
	// The product of the roots avoids cancellation inside the ring radius.
	float r2 = max(w >= 0.0 ? 0.5 * w + s : a2 * z2 / max(s - 0.5 * w, 1e-30), 1e-12);
	float inv_r = inversesqrt(r2);
	r = r2 * inv_r;
	float q = r2 * r2 + a2 * z2;
	float inv_q = 1.0 / q;
	float S = r2 + a2;
	float inv_s = 1.0 / S;
	vec3 gr = vec3(X.xy * r, X.z * S * inv_r) * (r2 * inv_q);
	float two_r3 = 2.0 * r * r2;
	float f = two_r3 * inv_q;
	vec3 k = vec3((r * X.x + a * X.y) * inv_s, (r * X.y - a * X.x) * inv_s, X.z * inv_r);
	float Kp = -pt + dot(k, P);
	float fKp = f * Kp;
	dv_ks = fKp * k;
	// ∂ᵢkₓ = (∂ᵢr·(X − 2r kₓ) + rδᵢₓ + aδᵢᵧ)/S, ∂ᵢkᵧ alike, ∂ᵢk_z = δᵢ_z/r − Z∂ᵢr/r².
	float c = (dot(X.xy, P.xy) - 2.0 * r * dot(k.xy, P.xy)) * inv_s - X.z * P.z * (inv_r * inv_r);
	float gr_coef = 0.5 * Kp * ((6.0 * r2 - 2.0 * two_r3 * f) * inv_q) + f * c;
	dp_ks = Kp * (gr * gr_coef + f * vec3((r * P.x - a * P.y) * inv_s, (a * P.x + r * P.y) * inv_s, P.z * inv_r - Kp * a2 * X.z * inv_q));
}

// Scene → Kerr–Schild axes: the spin (KS +Z) points along scene −y, the disc's
// angular momentum (it orbits +x → +z). A proper rotation, so covectors map alike.
vec3 toKS(vec3 v){ return vec3(v.x, v.z, -v.y); }
vec3 fromKS(vec3 v){ return vec3(v.x, -v.z, v.y); }

// Rays are traced forwards in the time reverse of the scene, which is Kerr with −a:
// ingoing Kerr–Schild coordinates are regular on that future horizon. H = ½gᵘᵛpᵤpᵥ with
// gᵘᵛ = η − Σ fₖ Kₖ⊗Kₖ (exact for one hole; the two-hole sum is illustrative). Returns
// dx/dλ, dp/dλ and each hole's Boyer–Lindquist-like r in scene units.
void geodesic(vec3 pos, vec3 p, float pt, out vec3 v, out vec3 dp, out float rh[MAX_HOLES]){
	v = p; dp = vec3(0.0);
	for(int k = 0; k < MAX_HOLES; k++){
		rh[k] = uintBitsToFloat(0x7f7fffffu);
		if(k >= holeCount) break;
		float rs = holeRs(k);
		float M = 0.5 * rs;
		vec3 rel = pos - holePos(k);
		float a = holeA(k);
		float rel2 = dot(rel, rel);
		if(NON_ROTATING || a == 0.0){
			// Schwarzschild is spherically symmetric, so toKS/fromKS and M-scaling cancel.
			float r_sc = max(sqrt(rel2), 1e-6 * M);
			float inv_r = 1.0 / r_sc;
			vec3 ks = rel * inv_r;
			float f = rs * inv_r;
			float kdotp = dot(ks, p);
			float Kp = -pt + kdotp;
			float fKp = f * Kp;
			v -= fKp * ks;
			dp += (fKp * inv_r) * (p - ks * (kdotp + 0.5 * Kp));
			rh[k] = r_sc;
		} else if(rel2 > 576.0 * M * M){
			// Beyond 24 M, O(a^2/r^2) < 0.0017; keep exact O(a/r) frame-dragging directly in scene axes.
			float inv_r = inversesqrt(rel2);
			vec3 gr = rel * inv_r;
			float am_ir = (a * M) * inv_r;
			vec3 ks = vec3(gr.x - am_ir * gr.z, gr.y, gr.z + am_ir * gr.x);
			float gr_p = dot(gr, p);
			float spin_p = am_ir * (gr.x * p.z - gr.z * p.x);
			float kdotp = gr_p + spin_p;
			float Kp = -pt + kdotp;
			float fKp = (rs * inv_r) * Kp;
			v -= fKp * ks;
			dp += (fKp * inv_r) * (vec3(p.x + am_ir * p.z, p.y, p.z - am_ir * p.x) - gr * (gr_p + 2.0 * spin_p + 0.5 * Kp));
			rh[k] = rel2 * inv_r;
		} else {
			float invM = 1.0 / M;
			float r; vec3 dv_ks, dp_ks;
			kerrSchild_step(toKS(rel * invM), -a, toKS(p), pt, r, dv_ks, dp_ks);
			v -= fromKS(dv_ks);
			dp += fromKS(dp_ks) * invM;
			rh[k] = r * M;
		}
	}
}

void geodesic_mid(vec3 pos, vec3 p, float pt, out vec3 v, out vec3 dp){
	v = p; dp = vec3(0.0);
	for(int k = 0; k < MAX_HOLES; k++){
		if(k >= holeCount) break;
		float rs = holeRs(k);
		float M = 0.5 * rs;
		vec3 rel = pos - holePos(k);
		float a = holeA(k);
		float rel2 = dot(rel, rel);
		if(NON_ROTATING || a == 0.0){
			float r_sc = max(sqrt(rel2), 1e-6 * M);
			float inv_r = 1.0 / r_sc;
			vec3 ks = rel * inv_r;
			float f = rs * inv_r;
			float kdotp = dot(ks, p);
			float Kp = -pt + kdotp;
			float fKp = f * Kp;
			v -= fKp * ks;
			dp += (fKp * inv_r) * (p - ks * (kdotp + 0.5 * Kp));
		} else if(rel2 > 576.0 * M * M){
			float inv_r = inversesqrt(rel2);
			vec3 gr = rel * inv_r;
			float am_ir = (a * M) * inv_r;
			vec3 ks = vec3(gr.x - am_ir * gr.z, gr.y, gr.z + am_ir * gr.x);
			float gr_p = dot(gr, p);
			float spin_p = am_ir * (gr.x * p.z - gr.z * p.x);
			float kdotp = gr_p + spin_p;
			float Kp = -pt + kdotp;
			float fKp = (rs * inv_r) * Kp;
			v -= fKp * ks;
			dp += (fKp * inv_r) * (vec3(p.x + am_ir * p.z, p.y, p.z - am_ir * p.x) - gr * (gr_p + 2.0 * spin_p + 0.5 * Kp));
		} else {
			float invM = 1.0 / M;
			float r; vec3 dv_ks, dp_ks;
			kerrSchild_step(toKS(rel * invM), -a, toKS(p), pt, r, dv_ks, dp_ks);
			v -= fromKS(dv_ks);
			dp += fromKS(dp_ks) * invM;
		}
	}
}

void main(){
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	ivec2 sz = imageSize(gMarch0);
	if(px.x >= sz.x || px.y >= sz.y) return;
	if(update.disc.x == REUSE_MASK && imageLoad(gDiscMask, px).r == 0.0) return;
	// Image row zero and SCREEN_UV are top-down; NDC points up.
	vec2 vUv = vec2((float(px.x) + 0.5) / float(sz.x), 1.0 - (float(px.y) + 0.5) / float(sz.y));
	vec2 ndc = vUv * 2.0 - 1.0;
	ndc.x *= aspect;
	float f = P.camRight.w;
	vec3 rl = normalize(vec3(ndc.x * f, ndc.y * f, -1.0));
	vec3 rd = normalize(P.camRight.xyz * rl.x + P.camUp.xyz * rl.y + P.camBack.xyz * rl.z);

	// The photon leaves the camera along rd in the time-reversed scene: p = u + n, with u
	// a static observer (or, inside an ergosphere, the Kerr–Schild normal observer) and
	// n unit and orthogonal to it, so the camera measures energy 1.
	vec3 pos = camPos;
	vec3 p0 = rd;
	float pt = -1.0;
	bool captured = false;
	if(holeCount == 1){
		float M = 0.5 * holeRs(0);
		float r, fk; vec3 kv;
		kerrSchild_init(toKS((camPos - holePos(0)) / M), -holeA(0), r, fk, kv);
		vec3 D = toKS(rd);
		float ut; vec3 us, w;
		if(fk < 1.0){
			// The static frame's spatial metric is δ + f/(1 − f) k⊗k; its symmetric
			// inverse square root maps the local ray to a coordinate direction.
			float oneMinusF = 1.0 - fk;
			float sq = sqrt(oneMinusF);
			ut = 1.0 / sq; us = vec3(0.0);
			w = D - (1.0 - sq) * dot(kv, D) * kv;
		} else {
			float al = inversesqrt(1.0 + fk);
			ut = al * (1.0 + fk); us = -al * fk * kv;
			w = D * inversesqrt(1.0 + fk * dot(kv, D) * dot(kv, D));
		}
		float nt = fk < 1.0 ? fk * dot(kv, w) / (1.0 - fk) : 0.0;
		float put = ut + nt;
		vec3 pus = us + w;
		float kp = put + dot(kv, pus);
		pt = -put + fk * kp;
		p0 = fromKS(pus + fk * kp * kv);
		captured = r * M < holeRp(0);
	} else {
		// Two holes: the plain direction, with the energy that makes it null.
		float F = 0.0, B = 0.0, C = 0.0;
		vec3 D = toKS(rd);
		for(int k = 0; k < MAX_HOLES; k++){
			if(k >= holeCount) break;
			float M = 0.5 * holeRs(k);
			float r, fk; vec3 kv;
			kerrSchild_init(toKS((camPos - holePos(k)) / M), -holeA(k), r, fk, kv);
			float c = dot(kv, D);
			F += fk; B += fk * c; C += fk * c * c;
		}
		pt = -(-B + sqrt(max(B * B + (1.0 + F) * (1.0 - C), 0.0))) / (1.0 + F);
	}
	// The bend accumulates separately so fp32 keeps it when it is tiny.
	vec3 dP = vec3(0.0);
	vec3 color = vec3(0.0);
	float trans = 1.0;
	bool entersDisc = false;
	float tSum = 0.0, tWeight = 0.0;      // luminance-weighted mean disc temperature

	float rsMax = P.camUp.w;
	float far   = P.camBack.w;
	int steps   = int(P.misc1.w + 0.5);

	vec3 v1 = p0;
	bool escaped = false;
	float nearest = 0.0;   // the last step's closest approach, in that hole's r_s
	for(int i = 0; i < steps && !captured; i++){
		vec3 dp1; float rh[MAX_HOLES];
		geodesic(pos, p0 + dP, pt, v1, dp1, rh);
		// adaptive step: fine near a horizon and near a disc plane
		float step = uintBitsToFloat(0x7f7fffffu);
		float minr = step;
		nearest = step;
		for(int k = 0; k < MAX_HOLES; k++){
			if(k >= holeCount) break;
			float rs = holeRs(k);
			float rp = holeRp(k);
			float r  = rh[k];
			minr = min(minr, r);
			nearest = min(nearest, r / rs);
			if(r < rp){ captured = true; }

			// A floor of 0.1 r_s holds the near-extremal prograde edge to ~1%;
			// beyond 12 r_s the weak field tolerates a 0.22 step without drifting.
			float sf = r > 12.0 * rs ? 0.22 : 0.16;
			step = min(step, max(sf * (r - rp), 0.1 * rs));
		}
		if(captured) break;
		if(minr > far){ escaped = true; break; }
		// Analytic weak-field Kerr–Schild outgoing tail once well outside every hole and disc.
		bool allOut = true;
		for(int k = 0; k < MAX_HOLES; k++){
			if(k >= holeCount) break;
			float rs = holeRs(k);
			float escR = max(28.0 * rs, (discOuter + 2.0) * rs);
			vec3 pl = pos - holePos(k);
			if(rh[k] <= escR || dot(pl, v1) <= 0.0){ allOut = false; break; }
		}
		if(allOut){
			vec3 pCur = p0 + dP;
			float E = -pt;
			vec3 u = normalize(v1);
			vec3 tail = E * u + (pCur - dot(pCur, u) * u);
			for(int k = 0; k < MAX_HOLES; k++){
				if(k >= holeCount) break;
				vec3 pl = pos - holePos(k);
				float r2 = dot(pl, pl);
				float r = sqrt(r2);
				float ru = dot(pl, u);
				float c0 = ru / max(r, 1e-20);
				vec3 bvec = pl - u * ru;
				float iPerp = (2.0 + 1.5 * c0 + 0.5 * c0 * c0) / max(r2 * (1.0 + c0), 1e-20);
				tail -= (E * holeRs(k) * iPerp) * bvec;
			}
			v1 = tail;
			escaped = true;
			break;
		}
		step = clamp(step, rsMax * 0.010, max(12.0 * rsMax, 0.22 * minr));

		// RK2 midpoint in the affine parameter, sized to the spatial step.
		float h = step * inversesqrt(dot(v1, v1));
		vec3 v2, dp2;
		geodesic_mid(pos + v1 * (0.5 * h), p0 + dP + dp1 * (0.5 * h), pt, v2, dp2);
		vec3 npos = pos + v2 * h;
		dP += dp2 * h;

		// Sub-step the volumetric disc along the curved RK2 arc instead of shrinking the
		// geodesic step to 0.7 H across the whole equatorial plane.
		if(discIntensity > 0.0){
			vec3 seg = npos - pos;
			vec3 bend = seg - v1 * h;
			float bendY = 0.25 * abs(bend.y);
			float bendXZ = 0.25 * length(bend.xz);
			vec3 pEnd = p0 + dP;
			for(int k = 0; k < MAX_HOLES; k++){
				if(k >= holeCount) break;
				vec3 hp = holePos(k);
				float y0 = pos.y - hp.y;
				float y1 = npos.y - hp.y;
				// H(r) increases to the outer edge; density vanishes above 2.6 H(r).
				float slabH = 3.0 * holeMaxDiscH(k) + bendY;
				if(min(y0, y1) > slabH || max(y0, y1) < -slabH) continue;
				float t0 = 0.0, t1 = 1.0;
				float dy = y1 - y0;
				float invDy = abs(dy) > 1e-6 ? 1.0 / dy : 0.0;
				if(invDy != 0.0){
					float ta = (-slabH - y0) * invDy;
					float tb = ( slabH - y0) * invDy;
					t0 = max(0.0, min(ta, tb));
					t1 = min(1.0, max(ta, tb));
				}
				if(t1 <= t0) continue;
				float rs = holeRs(k);
				float outRs = discOuter * rs;
				float rin = P.holeSpin[k].y;
				float rinRs = rin * rs;
				vec3 plA = (pos + seg * t0) - hp;
				vec3 plB = (pos + seg * t1) - hp;
				float rA2 = dot(plA.xz, plA.xz);
				float rB2 = dot(plB.xz, plB.xz);
				float rMax = sqrt(max(rA2, rB2)) + bendXZ;
				if(rMax < rinRs) continue;
				float rMin = sqrt(min(rA2, rB2));
				if(rMin > outRs + bendXZ && dot(plA.xz, plB.xz) >= 0.0) continue;
				// Tighten the slab clip to the actual local scale height at rMax.
				float locSlab = 2.65 * scaleHeight(clamp(rMax, rinRs, outRs), rs) + bendY;
				if(min(y0, y1) > locSlab || max(y0, y1) < -locSlab) continue;
				if(invDy != 0.0){
					float ta = (-locSlab - y0) * invDy;
					float tb = ( locSlab - y0) * invDy;
					t0 = max(t0, min(ta, tb));
					t1 = min(t1, max(ta, tb));
				}
				if(t1 <= t0) continue;
				float tm = 0.5 * (t0 + t1);
				vec3 plMid = (pos + tm * (seg + (tm - 1.0) * bend)) - hp;
				float spanLen = length(seg) * (t1 - t0);
				float rMid = length(plMid.xz);
				if(rMid > outRs + 0.5 * spanLen + bendXZ) continue;
				float Hest = scaleHeight(clamp(rMid, rinRs, outRs), rs);
				int nSub = clamp(int(ceil(spanLen / (0.7 * Hest))), 1, 16);
				float dt = (t1 - t0) / float(nSub);
				float subDl = (spanLen / float(nSub)) / rs;
				float M = 0.5 * rs;
				float invM = 1.0 / M;
				float a = holeA(k);
				float a2M2 = a * a * M * M;
				for(int s = 0; s < nSub; s++){
					float ts = t0 + (float(s) + 0.5) * dt;
					vec3 pl = (pos + ts * (seg + (ts - 1.0) * bend)) - hp;
					// Boyer–Lindquist r in the equatorial plane: r² = ϖ² − a²M².
					float r2 = dot(pl.xz, pl.xz) - a2M2;
					if(r2 < rinRs * rinRs || r2 > outRs * outRs) continue;
					float r = sqrt(r2);
					float H = scaleHeight(r, rs);
					float y = pl.y / H;
					if(abs(y) > 2.6) continue;
					// Time changes turbulence, so even an empty sample can emit later.
					entersDisc = true;
					float dens = discDensity(pl, rs, r, y, rin);
					if(dens <= 0.0015) continue;

					// Redshift from the conserved E = −pₜ and L = p_φ: the gas is on a prograde
					// circular orbit, which in the reversed scene runs at Ω = −1/(r^1.5 + a).
					vec3 pm = pEnd - dp2 * ((1.0 - ts) * h);
					float rM = r * invM;
					float sr = sqrt(rM);
					float r15 = rM * sr;
					float r075 = sr * sqrt(sr);
					float r15a = r15 + a;
					float ut = r15a * inversesqrt(max(r15 - 3.0 * sr + 2.0 * a, 1e-6)) / r075;
					// X = toKS(pl) = (pl.x, pl.z, -pl.y), Pk = toKS(pm) = (pm.x, pm.z, -pm.y)
					float L = (pl.x * pm.z - pl.z * pm.x) * invM;
					float g = clamp(1.0 / (ut * (-pt + L / r15a)), 0.04, 5.0);

					// Exact dI/dτ = S − I over the segment: I += S(1 − e^−τ). Path length in horizon
					// radii.
					float tau = dens * subDl * 4.5;
					float att = exp(-tau);
					float Tphys;
					vec3 add = trans * discSource(k, sr, g, dens, Tphys) * (1.0 - att);
					color += add;
					// weight by how much this sample actually contributed to the pixel
					float wt = dot(add, vec3(0.2126, 0.7152, 0.0722));
					tSum += wt * Tphys; tWeight += wt;
					trans *= att;
					if(trans < 0.004) break;
				}
			}
		}

		pos = npos;
		if(trans < 0.004) break;
	}
	// A ray still winding near a photon orbit when the steps run out is all but captured.
	if(!captured && !escaped && trans >= 0.004 && nearest < 4.0) captured = true;

	// hand over to the resolve pass. The direction is stored as a delta from the
	// undeflected ray, so fp16 spends its mantissa on the bend.
	vec3 d = normalize(v1);
	// Zeroing transmittance on capture retires a separate captured flag.
	float tr = captured ? 0.0 : trans;
	float Tmean = tWeight > 1e-9 ? tSum / tWeight : 0.0;

	imageStore(gMarch0, px, vec4(color, tr));
	imageStore(gMarch1, px, vec4(d - rd, Tmean > 1.0 ? log(Tmean) : 0.0));
	if(update.disc.x == BUILD_MASK) imageStore(gDiscMask, px, vec4(entersDisc ? 1.0 : 0.0));
}

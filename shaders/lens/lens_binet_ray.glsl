#[compute]
#version 450
// BLACK HOLE, Schwarzschild pass 1: exact 2D Binet null geodesics in the ray plane
// (u = r_s/r, u'' = 3u²/2 − u) for a single non-rotating hole. Non-disc escaping rays
// solve in closed form via turning-point Gauss–Legendre quadrature with zero stepping;
// disc-crossing rays record up to two slab entry intervals for lens_binet_disc.glsl.
layout(local_size_x = 8, local_size_y = 8) in;

layout(rgba16f, set = 0, binding = 0) uniform restrict writeonly image2D gMarch0;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D gMarch1;
layout(set = 0, binding = 2, std140) uniform Params {
	vec4 holePosRs[2];
	vec4 holeSpin[2];
	vec4 holeRoot[2];
	vec4 holeCoef[2];
	vec4 camRight;
	vec4 camUp;
	vec4 camBack;
	vec4 camPosFov;
	vec4 misc0;
	vec4 misc1;
} P;
// Per-pixel disc crossing intervals: (phi_in, u_in, du_in, phi_out).
// On gCross0: w == 0 marks no crossing, y < 0 marks an eventually captured ray,
// and w < 0 signals a second lensed crossing in gCross1.
layout(rgba16f, set = 0, binding = 3) uniform restrict writeonly image2D gCross0;
layout(rgba16f, set = 0, binding = 4) uniform restrict writeonly image2D gCross1;

const float PI = 3.141592653589793;
const float CRIT_INVB2 = 4.0 / 27.0;

float scaleHeightRs(float rRs) {
	float x = rRs * (1.0 / 3.0);
	return 0.045 * x * sqrt(sqrt(sqrt(x))) + 0.012;
}

// Solves u_t²(1 − u_t) = invB2 for the turning point u_t ∈ (0, 2/3).
float solve_ut(float invB2) {
	float ut = sqrt(invB2);
	for (int i = 0; i < 4; i++) {
		float f = ut * ut * (1.0 - ut) - invB2;
		float df = ut * (2.0 - 3.0 * ut);
		ut -= f / max(df, 1e-12);
	}
	return clamp(ut, 0.0, 0.666666);
}

// Exact ∫₀^u₀ dw / √(invB2 − w²(1 − w)) via w = u_t sin θ, which cancels the turning-point
// singularity identically for all du ≤ 0. 4-point Gauss–Legendre is accurate to < 5e-4 rad
// for u_t < 0.60.
float exact_out_dphi(float u0, float ut) {
	float th0 = asin(clamp(u0 / max(ut, 1e-20), 0.0, 1.0));
	const float t[4] = float[4](0.06943184, 0.33000948, 0.66999052, 0.93056816);
	const float wt[4] = float[4](0.17392742, 0.32607258, 0.32607258, 0.17392742);
	float acc = 0.0;
	for (int i = 0; i < 4; i++) {
		float s = sin(th0 * t[i]);
		float q = ut * (1.0 + s + s * s) / (1.0 + s);
		float sq = sqrt(max(1.0 - q, 1e-12));
		acc += wt[i] * (q / (sq * (1.0 + sq)));
	}
	return th0 * (1.0 + acc);
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	ivec2 sz = imageSize(gMarch0);
	if (px.x >= sz.x || px.y >= sz.y) return;

	vec2 vUv = vec2((float(px.x) + 0.5) / float(sz.x), 1.0 - (float(px.y) + 0.5) / float(sz.y));
	vec2 ndc = vUv * 2.0 - 1.0;
	ndc.x *= P.misc0.x;
	float f = P.camRight.w;
	vec3 rl = normalize(vec3(ndc.x * f, ndc.y * f, -1.0));
	vec3 rd = normalize(P.camRight.xyz * rl.x + P.camUp.xyz * rl.y + P.camBack.xyz * rl.z);

	vec3 rel0 = P.camPosFov.xyz - P.holePosRs[0].xyz;
	float rs = P.holePosRs[0].w;
	float R0 = length(rel0);
	vec3 er = rel0 / max(R0, 1e-20);
	float cosA = dot(rd, er);
	vec3 perp = rd - er * cosA;
	float sinA = length(perp);
	if (sinA < 1e-6) {
		imageStore(gMarch0, px, vec4(0.0, 0.0, 0.0, cosA < 0.0 ? 0.0 : 1.0));
		imageStore(gMarch1, px, vec4(0.0));
		imageStore(gCross0, px, vec4(0.0));
		return;
	}
	vec3 et = perp / sinA;

	float u0 = rs / max(R0, 1e-20);
	bool captured = (u0 >= 1.0);
	float sq = sqrt(max(1.0 - u0, 1e-12));
	float du0 = -(cosA / sinA) * u0 * sq;
	float invB2 = du0 * du0 + u0 * u0 * (1.0 - u0);

	float discOuter = P.misc1.y;
	float rin = P.holeSpin[0].y;
	float maxH3 = 3.0 * P.holeCoef[0].w / rs;
	float uOuter = 1.0 / max(discOuter + 0.15, 1.0);
	float uInner = 1.0 / max(rin * 0.94, 1.0);
	bool hasDisc = P.misc0.z > 0.0 && discOuter > rin;

	bool analyticCapture = (du0 > 0.0) && (invB2 >= CRIT_INVB2);
	float ut = analyticCapture ? 1.0 : solve_ut(invB2);

	// Analytic zero-loop path for escaping rays that never enter the disc volume.
	float uPeak = (du0 <= 0.0) ? u0 : ut;
	if (!captured && !analyticCapture && (!hasDisc || uPeak < uOuter)) {
		vec3 delta;
		if (ut < 1e-3) {
			// Cancellation-free weak-field bend (relative error < 1e-6 at R0 = 1e8 r_s).
			float omc = cosA <= 0.0 ? (1.0 - cosA) : (sinA * sinA / max(1.0 + cosA, 1e-20));
			float dAng = ut * omc;
			vec3 ePerp = -sinA * er + cosA * et;
			delta = (-0.5 * dAng * dAng) * rd + dAng * ePerp;
		} else if (ut < 0.60) {
			float phiInf = (du0 <= 0.0) ? exact_out_dphi(u0, ut) : (2.0 * exact_out_dphi(ut, ut) - exact_out_dphi(u0, ut));
			delta = normalize(er * cos(phiInf) + et * sin(phiInf)) - rd;
		} else {
			// Near-critical photon-ring rays (0.60 <= u_t < 2/3) wind; integrate cleanly with RK4.
			float u = u0, du = du0, phi = 0.0;
			for (int i = 0; i < 160; i++) {
				if (du < 0.0 && u < 0.12) { phi += exact_out_dphi(u, ut); break; }
				float dphi = clamp(0.14 * (1.0 - 0.85 * u), 0.025, 0.14);
				if (du < 0.0 && u + du * dphi <= 0.0) { phi += exact_out_dphi(u, ut); break; }
				float k1v = u * (1.5 * u - 1.0);
				float u2 = u + 0.5 * dphi * du; float v2 = du + 0.5 * dphi * k1v; float k2v = u2 * (1.5 * u2 - 1.0);
				float u3 = u + 0.5 * dphi * v2; float v3 = du + 0.5 * dphi * k2v; float k3v = u3 * (1.5 * u3 - 1.0);
				float u4 = u + dphi * v3;       float v4 = du + dphi * k3v;       float k4v = u4 * (1.5 * u4 - 1.0);
				u += (dphi * (1.0 / 6.0)) * (du + 2.0 * (v2 + v3) + v4);
				du += (dphi * (1.0 / 6.0)) * (k1v + 2.0 * (k2v + k3v) + k4v);
				phi += dphi;
				if (u >= 1.0 || phi > 16.0) { captured = true; break; }
			}
			delta = normalize(er * cos(phi) + et * sin(phi)) - rd;
		}
		imageStore(gMarch0, px, vec4(0.0, 0.0, 0.0, captured ? 0.0 : 1.0));
		imageStore(gMarch1, px, vec4(delta, 0.0));
		imageStore(gCross0, px, vec4(0.0));
		return;
	}

	if (captured || (analyticCapture && (!hasDisc || u0 > uInner))) {
		imageStore(gMarch0, px, vec4(0.0));
		imageStore(gMarch1, px, vec4(0.0));
		imageStore(gCross0, px, vec4(0.0));
		return;
	}

	// Disc height in the ray plane is y/r_s = (A/u) sin(phi − phiEq); track equatorial
	// proximity without trig inside the RK4 loop.
	float A = length(vec2(er.y, et.y));
	float phiEq = atan(-er.y, et.y);
	bool edgeOn = (A < 1e-3);

	float u = u0, du = du0, phi = 0.0;
	vec4 cr0 = vec4(0.0), cr1 = vec4(0.0);
	int crCount = 0;
	bool inSlab = false;
	float prevPhi = 0.0, prevU = u, prevDu = du;

	for (int i = 0; i < 96; i++) {
		float dEq = abs(mod(phi - phiEq + 0.5 * PI, PI) - 0.5 * PI);
		if (hasDisc && crCount < 2 && u >= uOuter * 0.85 && u <= uInner * 1.08 && (edgeOn || A * dEq <= (maxH3 + 0.10) * u)) {
			float Hlim = 2.68 * scaleHeightRs(clamp(1.0 / u, rin, discOuter));
			float halfAng = edgeOn ? 2.0 : (Hlim * u / max(A, 1e-4));
			bool nowIn = (dEq <= halfAng + 0.015) && (u >= uOuter) && (u <= uInner);
			if (nowIn && !inSlab) {
				vec4 st = vec4(prevPhi, prevU, prevDu, phi);
				if (crCount == 0) cr0 = st; else cr1 = st;
				inSlab = true;
			} else if (!nowIn && inSlab) {
				if (crCount == 0) cr0.w = phi; else cr1.w = phi;
				crCount++; inSlab = false;
			}
		} else if (inSlab) {
			if (crCount == 0) cr0.w = phi; else cr1.w = phi;
			crCount++; inSlab = false;
		}

		// A captured ray past r_in cannot re-enter the disc before reaching the horizon.
		if (analyticCapture && u > uInner) { captured = true; break; }
		if (du < 0.0 && u < uOuter && !analyticCapture) {
			if (inSlab) { if (crCount == 0) cr0.w = phi; else cr1.w = phi; crCount++; inSlab = false; }
			phi += exact_out_dphi(u, ut);
			break;
		}
		if (crCount >= 2 && !analyticCapture && ut < 0.60) break;

		float dphi = clamp(0.18 * (1.0 - 0.85 * u), 0.03, 0.18);
		if (hasDisc && u >= uOuter * 0.85) {
			float coarseHalf = edgeOn ? 2.0 : ((maxH3 + 0.10) * u / max(A, 1e-4));
			if (dEq < coarseHalf + dphi) dphi = min(dphi, max(coarseHalf * 0.35, 0.025));
		}
		if (du < 0.0 && u + du * dphi <= 0.0 && !analyticCapture) {
			if (inSlab) { if (crCount == 0) cr0.w = phi; else cr1.w = phi; crCount++; inSlab = false; }
			phi += exact_out_dphi(u, ut);
			break;
		}

		prevPhi = phi; prevU = u; prevDu = du;
		float k1v = u * (1.5 * u - 1.0);
		float u2 = u + 0.5 * dphi * du; float v2 = du + 0.5 * dphi * k1v; float k2v = u2 * (1.5 * u2 - 1.0);
		float u3 = u + 0.5 * dphi * v2; float v3 = du + 0.5 * dphi * k2v; float k3v = u3 * (1.5 * u3 - 1.0);
		float u4 = u + dphi * v3;       float v4 = du + dphi * k3v;       float k4v = u4 * (1.5 * u4 - 1.0);
		u += (dphi * (1.0 / 6.0)) * (du + 2.0 * (v2 + v3) + v4);
		du += (dphi * (1.0 / 6.0)) * (k1v + 2.0 * (k2v + k3v) + k4v);
		phi += dphi;
		if (u >= 1.0 || phi > 16.0) { captured = true; break; }
	}
	if (inSlab) { if (crCount == 0) cr0.w = phi; else cr1.w = phi; crCount++; }
	if (analyticCapture) captured = true;
	if (!captured && ut < 0.60) {
		phi = (du0 <= 0.0) ? exact_out_dphi(u0, ut) : (2.0 * exact_out_dphi(ut, ut) - exact_out_dphi(u0, ut));
	}

	vec3 d = normalize(er * cos(phi) + et * sin(phi));
	imageStore(gMarch0, px, vec4(0.0, 0.0, 0.0, captured ? 0.0 : 1.0));
	imageStore(gMarch1, px, vec4(d - rd, 0.0));
	if (crCount == 0) {
		imageStore(gCross0, px, vec4(0.0));
	} else {
		if (captured) cr0.y = -cr0.y;
		if (crCount >= 2) {
			cr0.w = -cr0.w;
			imageStore(gCross1, px, cr1);
		}
		imageStore(gCross0, px, cr0);
	}
}

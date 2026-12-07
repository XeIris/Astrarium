#[compute]
#version 450
// BLACK HOLE, Schwarzschild pass 1: exact 2D Binet null geodesics in the ray plane
// (u = r_s/r, u'' = 3u²/2 − u) for a single non-rotating hole. Non-disc escaping rays
// solve in closed form via 6-point Gauss–Legendre quadrature with zero stepping;
// disc-crossing rays record up to two slab entry intervals for lens_binet_disc.glsl.
layout(local_size_x = 8, local_size_y = 8) in;

layout(rgba16f, set = 0, binding = 0) uniform restrict writeonly image2D gMarch0;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D gMarch1;
// Per-pixel disc crossing intervals in FP32: (phi_in, u_in, du_in, phi_out).
// On gCross0: w == 0 marks no crossing, y < 0 marks an eventually captured ray,
// and w < 0 signals a second lensed crossing in gCross1.
layout(rgba32f, set = 0, binding = 3) uniform restrict writeonly image2D gCross0;
layout(rgba32f, set = 0, binding = 4) uniform restrict writeonly image2D gCross1;

#include "res://shaders/lens/lens_common.gdshaderinc"

float out_dphi(float u, float invB2, bool subCrit, float ut) {
	return subCrit ? schw_out_dphi_sub(u, ut) : schw_out_dphi_sup(u, invB2);
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	ivec2 sz = imageSize(gMarch0);
	if (px.x >= sz.x || px.y >= sz.y) return;

	vec3 rd = lens_ray_dir(px, sz);
	vec3 rel0 = camPos - P.holePosRs[0].xyz;
	float rs = P.holePosRs[0].w;
	float R0 = length(rel0);
	vec3 er = rel0 / max(R0, 1e-20);
	float cosA = dot(rd, er);
	vec3 perp = rd - er * cosA;
	float sinA = length(perp);

	float u0 = rs / max(R0, 1e-20);
	float rin = P.holeSpin[0].y;
	float maxH3 = 3.0 * P.holeCoef[0].w / rs;
	float uOuter = 1.0 / max(discOuter + 0.15, 1.0);
	float uInner = 1.0 / max(rin * 0.94, 1.0);
	bool hasDisc = discIntensity > 0.0 && discOuter > rin;

	vec3 et;
	if (sinA < 1e-6) {
		bool radialMayHitDisc = hasDisc && abs(er.y) * R0 <= 3.0 * P.holeCoef[0].w + rs
			&& ((cosA < 0.0 && u0 <= uInner) || (cosA > 0.0 && u0 >= uOuter));
		if (!radialMayHitDisc) {
			imageStore(gMarch0, px, vec4(0.0, 0.0, 0.0, cosA < 0.0 ? 0.0 : 1.0));
			imageStore(gMarch1, px, vec4(0.0));
			imageStore(gCross0, px, vec4(0.0));
			return;
		}
		// Keep near-radial rays that pass through a foreground disc on a valid orbital plane.
		vec3 refAxis = abs(er.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
		et = normalize(cross(er, refAxis));
		sinA = 1e-6;
	} else {
		et = perp / sinA;
	}

	bool captured = (u0 >= 1.0);
	float sq = sqrt(max(1.0 - u0, 1e-12));
	float du0 = -(cosA / sinA) * u0 * sq;
	float invB2 = du0 * du0 + u0 * u0 * (1.0 - u0);

	// Inside the photon sphere (u0 >= 2/3) only super-critical outward rays escape the barrier;
	// outside (u0 < 2/3) only super-critical inward rays cross it and fall in.
	bool analyticCapture = (u0 >= 2.0 / 3.0)
		? (du0 >= 0.0 || invB2 <= LENS_CRIT_INVB2)
		: (du0 > 0.0 && invB2 >= LENS_CRIT_INVB2);
	bool subCrit = invB2 < LENS_CRIT_INVB2;
	float ut = (!analyticCapture && subCrit) ? schw_solve_ut(invB2) : 1.0;

	// Analytic zero-loop path for escaping rays that never enter the disc volume.
	float uPeak = (du0 <= 0.0) ? u0 : ut;
	if (!captured && !analyticCapture && (!hasDisc || uPeak < uOuter)) {
		vec3 delta;
		bool nearBarrier = subCrit ? (ut >= 0.60) : (u0 >= 0.55 && invB2 < LENS_CRIT_INVB2 * 1.15);
		if (subCrit && ut < 1e-3) {
			// Cancellation-free weak-field bend (relative error < 1e-6 at R0 = 1e8 r_s).
			float omc = cosA <= 0.0 ? (1.0 - cosA) : (sinA * sinA / max(1.0 + cosA, 1e-20));
			float dAng = ut * omc;
			vec3 ePerp = -sinA * er + cosA * et;
			delta = (-0.5 * dAng * dAng) * rd + dAng * ePerp;
		} else if (!nearBarrier) {
			float phiInf = (du0 <= 0.0)
				? out_dphi(u0, invB2, subCrit, ut)
				: (2.0 * schw_out_dphi_sub(ut, ut) - schw_out_dphi_sub(u0, ut));
			delta = normalize(er * cos(phiInf) + et * sin(phiInf)) - rd;
		} else {
			// Near-critical photon-ring rays wind; integrate cleanly with RK4 until escaping or captured.
			float u = u0, du = du0, phi = 0.0;
			bool escaped = false;
			for (int i = 0; i < 160; i++) {
				if (du < 0.0 && u < 0.12) { phi += out_dphi(u, invB2, subCrit, ut); escaped = true; break; }
				float dphi = clamp(0.14 * (1.0 - 0.85 * u), 0.025, 0.14);
				if (du < 0.0 && u + du * dphi <= 0.0) { phi += out_dphi(u, invB2, subCrit, ut); escaped = true; break; }
				float k1v = u * (1.5 * u - 1.0);
				float u2 = u + 0.5 * dphi * du; float v2 = du + 0.5 * dphi * k1v; float k2v = u2 * (1.5 * u2 - 1.0);
				float u3 = u + 0.5 * dphi * v2; float v3 = du + 0.5 * dphi * k2v; float k3v = u3 * (1.5 * u3 - 1.0);
				float u4 = u + dphi * v3;       float v4 = du + dphi * k3v;       float k4v = u4 * (1.5 * u4 - 1.0);
				u += (dphi * (1.0 / 6.0)) * (du + 2.0 * (v2 + v3) + v4);
				du += (dphi * (1.0 / 6.0)) * (k1v + 2.0 * (k2v + k3v) + k4v);
				phi += dphi;
				if (u >= 1.0 || phi > 16.0) { captured = true; break; }
			}
			if (!escaped) captured = true;
			delta = normalize(er * cos(phi) + et * sin(phi)) - rd;
		}
		imageStore(gMarch0, px, vec4(0.0, 0.0, 0.0, captured ? 0.0 : 1.0));
		imageStore(gMarch1, px, vec4(delta, 0.0));
		imageStore(gCross0, px, vec4(0.0));
		return;
	}

	if (captured || (analyticCapture && (!hasDisc || (du0 >= 0.0 && u0 > uInner) || u0 >= 2.0 / 3.0))) {
		imageStore(gMarch0, px, vec4(0.0));
		imageStore(gMarch1, px, vec4(0.0));
		imageStore(gCross0, px, vec4(0.0));
		return;
	}

	// Disc height in the ray plane is y/r_s = (A/u) sin(phi − phiEq).
	float A = length(vec2(er.y, et.y));
	bool edgeOn = (A < 1e-3);
	float phiEq = edgeOn ? 0.0 : atan(-er.y, et.y);

	float u = u0, du = du0, phi = 0.0;
	vec4 cr0 = vec4(0.0), cr1 = vec4(0.0);
	int crCount = 0;
	bool inSlab = false;
	bool escaped = false;
	float prevPhi = 0.0, prevU = u, prevDu = du;

	for (int i = 0; i < 128; i++) {
		float dEq = edgeOn ? 0.0 : abs(mod(phi - phiEq + 0.5 * LENS_PI, LENS_PI) - 0.5 * LENS_PI);
		float sinEq = edgeOn ? 0.0 : sin(dEq);
		if (hasDisc && crCount < 2 && u >= uOuter * 0.85 && u <= uInner * 1.08
				&& (edgeOn || A * sinEq <= (maxH3 + 0.10) * u)) {
			float Hlim = 2.68 * scaleHeightRs(clamp(1.0 / u, rin, discOuter));
			float halfSin = edgeOn ? 2.0 : (Hlim * u / max(A, 1e-4));
			bool nowIn = (edgeOn || sinEq <= halfSin + 0.015) && (u >= uOuter) && (u <= uInner);
			if (nowIn && !inSlab) {
				vec4 st = vec4(prevPhi, prevU, prevDu, max(phi, 1e-12));
				if (crCount == 0) cr0 = st; else cr1 = st;
				inSlab = true;
			} else if (!nowIn && inSlab) {
				if (crCount == 0) cr0.w = max(phi, 1e-12); else cr1.w = max(phi, 1e-12);
				crCount++; inSlab = false;
			}
		} else if (inSlab) {
			if (crCount == 0) cr0.w = max(phi, 1e-12); else cr1.w = max(phi, 1e-12);
			crCount++; inSlab = false;
		}

		// A captured ray past r_in cannot re-enter the disc before reaching the horizon.
		if (analyticCapture && u > uInner) { captured = true; break; }
		if (du < 0.0 && u < uOuter && !analyticCapture) {
			if (inSlab) { if (crCount == 0) cr0.w = max(phi, 1e-12); else cr1.w = max(phi, 1e-12); crCount++; inSlab = false; }
			phi += out_dphi(u, invB2, subCrit, ut);
			escaped = true;
			break;
		}
		if (crCount >= 2 && !analyticCapture && (!subCrit || ut < 0.60)) { escaped = true; break; }

		float dphi = clamp(0.18 * (1.0 - 0.85 * u), 0.03, 0.18);
		if (hasDisc && u >= uOuter * 0.85) {
			float coarseSin = edgeOn ? 2.0 : ((maxH3 + 0.10) * u / max(A, 1e-4));
			float coarseAng = coarseSin < 1.0 ? asin(coarseSin) : 2.0;
			if (dEq < coarseAng + dphi) dphi = min(dphi, max(coarseAng * 0.35, 0.025));
		}
		float maxDuStep = max(0.04, 0.18 * u);
		if (abs(du) * dphi > maxDuStep) dphi = maxDuStep / abs(du);
		if (du < 0.0 && u + du * dphi <= 0.0 && !analyticCapture) {
			if (inSlab) {
				float phiExit = phi + max((u - uOuter) / max(-du, 1e-9), 1e-9);
				if (crCount == 0) cr0.w = max(phiExit, 1e-12); else cr1.w = max(phiExit, 1e-12);
				crCount++; inSlab = false;
			}
			phi += out_dphi(u, invB2, subCrit, ut);
			escaped = true;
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
	if (inSlab) { if (crCount == 0) cr0.w = max(phi, 1e-12); else cr1.w = max(phi, 1e-12); crCount++; }
	if (analyticCapture || !escaped) captured = true;
	bool closedForm = !captured && (subCrit ? (ut < 0.60) : (u0 < 0.55 || invB2 >= LENS_CRIT_INVB2 * 1.15));
	if (closedForm) {
		phi = (du0 <= 0.0)
			? out_dphi(u0, invB2, subCrit, ut)
			: (2.0 * schw_out_dphi_sub(ut, ut) - schw_out_dphi_sub(u0, ut));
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

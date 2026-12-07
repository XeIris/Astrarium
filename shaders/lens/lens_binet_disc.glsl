#[compute]
#version 450
#extension GL_EXT_shader_explicit_arithmetic_types_float16 : enable
// BLACK HOLE, Schwarzschild pass 2: volumetric Page–Thorne accretion disc shading
// along the slab-crossing intervals cached by lens_binet_ray.glsl. Stationary camera
// frames re-run only this pass while time advances the Keplerian shear.
layout(local_size_x = 8, local_size_y = 4) in;

layout(rgba16f, set = 0, binding = 0) uniform restrict writeonly image2D gMarch0;
layout(rgba16f, set = 0, binding = 1) uniform restrict image2D gMarch1;
layout(rgba32f, set = 0, binding = 3) uniform restrict readonly image2D gCross0;
layout(rgba32f, set = 0, binding = 4) uniform restrict readonly image2D gCross1;
layout(set = 0, binding = 5) uniform sampler3D tNoise;

#define LENS_DISC_SHADING
#include "res://shaders/lens/lens_common.gdshaderinc"

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	ivec2 sz = imageSize(gMarch0);
	if (px.x >= sz.x || px.y >= sz.y) return;
	vec4 cr0 = imageLoad(gCross0, px);
	if (cr0.w == 0.0) return;
	bool captured = cr0.y < 0.0;
	bool hasCr1 = cr0.w < 0.0;
	cr0.y = abs(cr0.y);
	cr0.w = abs(cr0.w);

	vec3 rd = lens_ray_dir(px, sz);
	vec3 rel0 = camPos - P.holePosRs[0].xyz;
	float rs = P.holePosRs[0].w;
	float R0 = length(rel0);
	vec3 er = rel0 / max(R0, 1e-20);
	float cosA = dot(rd, er);
	vec3 perp = rd - er * cosA;
	float sinA = length(perp);
	vec3 et;
	if (sinA < 1e-6) {
		vec3 refAxis = abs(er.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
		et = normalize(cross(er, refAxis));
		sinA = 1e-6;
	} else {
		et = perp / sinA;
	}

	float u0 = rs / max(R0, 1e-20);
	// Conserved static-observer energy −p_t = √(1 − r_s/R0) and azimuthal angular momentum L/M.
	float E = sqrt(max(1.0 - u0, 1e-12));
	float L = 2.0 * (R0 / rs) * sinA * (er.x * et.z - er.z * et.x);
	float rin = P.holeSpin[0].y;
	float maxH3 = 3.0 * P.holeCoef[0].w / rs;

	vec3 color = vec3(0.0);
	float trans = 1.0;
	float tSum = 0.0, tWeight = 0.0;
	int nCr = hasCr1 ? 2 : 1;

	for (int ci = 0; ci < nCr && trans >= 0.004; ci++) {
		vec4 cr = (ci == 0) ? cr0 : imageLoad(gCross1, px);
		if (cr.w <= cr.x) break;
		float phi = cr.x, u = cr.y, du = cr.z, phiEnd = cr.w;
		vec3 posRs = (er * cos(phi) + et * sin(phi)) / max(u, 1e-6);

		// 128-step cap covers full grazing/edge-on disc chords; tilted rays exit in ~8–15 steps.
		for (int s = 0; s < 128 && phi < phiEnd && trans >= 0.004; s++) {
			float rRs = 1.0 / max(u, 1e-6);
			float ay = abs(posRs.y);
			float H = scaleHeightRs(max(length(posRs.xz), rin));
			float targetStep = max(min(rRs * 0.30, max(ay * 0.45, H * 0.7)), 0.01);
			float duu = du / max(u, 1e-5);
			float dphi = min(max(targetStep / max(rRs * sqrt(1.0 + duu * duu), 1e-5), 1e-9), phiEnd - phi);

			float v1 = u * (1.5 * u - 1.0);
			float um = u + 0.5 * dphi * du;
			float dum = du + 0.5 * dphi * v1;
			float un = u + dphi * dum;
			float dun = du + dphi * (um * (1.5 * um - 1.0));
			float nphi = phi + dphi;
			vec3 nposRs = (er * cos(nphi) + et * sin(nphi)) / max(un, 1e-6);
			vec3 mid = 0.5 * (posRs + nposRs);
			float dl = length(nposRs - posRs);

			if (abs(mid.y) <= maxH3) {
				float mr2 = dot(mid.xz, mid.xz);
				if (mr2 >= rin * rin && mr2 <= discOuter * discOuter) {
					float mr = sqrt(mr2);
					float mH = scaleHeightRs(mr);
					float y = mid.y / mH;
					if (abs(y) <= 2.6) {
						float dens = discDensityRs(mid, mr, y, rin);
						if (dens > 0.0015) {
							float rM = 2.0 * mr;
							float sr = sqrt(rM);
							float r15 = rM * sr;
							float ut = inversesqrt(max(1.0 - 3.0 / rM, 1e-6));
							float g = clamp(1.0 / (ut * (E + L / r15)), 0.04, 5.0);
							float tau = dens * dl * 4.5;
							float att = exp(-tau);
							float Tphys;
							vec3 add = trans * discSource(0, sr, g, dens, Tphys) * (1.0 - att);
							color += add;
							float wt = dot(add, vec3(0.2126, 0.7152, 0.0722));
							tSum += wt * Tphys; tWeight += wt;
							trans *= att;
						}
					}
				}
			}
			phi = nphi; u = un; du = dun; posRs = nposRs;
		}
	}

	vec4 prev1 = imageLoad(gMarch1, px);
	float tr = captured ? 0.0 : trans;
	float Tmean = tWeight > 1e-9 ? tSum / tWeight : 0.0;
	imageStore(gMarch0, px, vec4(color, tr));
	imageStore(gMarch1, px, vec4(prev1.xyz, Tmean > 1.0 ? log(Tmean) : 0.0));
}

#[compute]
#version 450
#extension GL_EXT_shader_explicit_arithmetic_types_float16 : enable
// BLACK HOLE, Schwarzschild pass 2: volumetric Page–Thorne accretion disc shading
// along the slab-crossing intervals cached by lens_binet_ray.glsl. Stationary camera
// frames re-run only this pass while time advances the Keplerian shear.
layout(local_size_x = 8, local_size_y = 4) in;

layout(rgba16f, set = 0, binding = 0) uniform restrict writeonly image2D gMarch0;
layout(rgba16f, set = 0, binding = 1) uniform restrict image2D gMarch1;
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
layout(rgba16f, set = 0, binding = 3) uniform restrict readonly image2D gCross0;
layout(rgba16f, set = 0, binding = 4) uniform restrict readonly image2D gCross1;
layout(set = 0, binding = 5) uniform sampler3D tNoise;

#define aspect P.misc0.x
#define time P.misc0.y
#define discIntensity P.misc0.z
#define discTemp P.misc0.w
#define discTpeakPhys P.misc1.x
#define discOuter P.misc1.y

float16_t vnoise16(vec3 p) {
	vec3 i = floor(p);
	f16vec3 f = f16vec3(fract(p));
	f = f * f * (float16_t(3.0) - float16_t(2.0) * f);
	return float16_t(textureLod(tNoise, (i + vec3(f) + 0.5) * (1.0 / 64.0), 0.0).r);
}
float16_t fbm16(vec3 p) {
	float16_t v = float16_t(0.0), a = float16_t(0.5);
	for (int i = 0; i < 4; i++) { v += a * vnoise16(p); p = p * 2.13 + 17.3; a *= float16_t(0.5); }
	return v;
}
float16_t fbm2_16(vec3 p) {
	return vnoise16(p) * float16_t(0.65) + vnoise16(p * 2.17 + 5.1) * float16_t(0.35);
}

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

float scaleHeightRs(float rRs) {
	float x = rRs * (1.0 / 3.0);
	return 0.045 * x * sqrt(sqrt(sqrt(x))) + 0.012;
}

float ptTempX0(float x) {
	vec4 s = P.holeSpin[0];
	float x0 = s.w;
	if (x <= x0) return 0.0;
	vec3 xr = P.holeRoot[0].xyz, c = P.holeCoef[0].xyz;
	float t = x - x0
		- c.x * log((x - xr.x) / (x0 - xr.x))
		- c.y * log((x - xr.y) / (x0 - xr.y))
		- c.z * log((x - xr.z) / (x0 - xr.z));
	float x2 = x * x;
	float F = t / (x2 * x2 * (x2 * x - 3.0 * x));
	return sqrt(sqrt(max(F * s.z, 0.0)));
}

float discDensityRs(vec3 pRs, float rRs, float y, float rin) {
	float rn = (rRs - rin) / max(discOuter - rin, 1e-3);
	float edge = smoothstep(0.0, 0.10, rn) * (1.0 - smoothstep(0.55, 1.0, rn));
	float vert = exp(-0.5 * y * y);
	float ve9 = vert * edge * 9.0;
	if (ve9 <= 0.0015) return 0.0;

	float lr = log(rRs);
	float phi = atan(pRs.z, pRs.x);
	float invSr = inversesqrt(rRs);
	float om = 5.0 * invSr * invSr * invSr;
	float psi = phi + om * time;

	float w = float(fbm2_16(vec3(cos(psi) * 0.55, sin(psi) * 0.55, lr * 2.0 + time * 0.03)));
	psi += (w - 0.5) * 1.3;

	float arms = 0.72 + 0.28 * sin(2.0 * psi + lr * 4.5);
	float scale = arms * ve9;
	if (scale <= 0.0015) return 0.0;

	float cPsi = cos(psi), sPsi = sin(psi);
	float yv = y * 0.35;
	vec3 q1 = vec3(cPsi * 0.80, sPsi * 0.80 + yv, lr * 11.0 + time * 0.035);
	float f1 = float(fbm16(q1));
	float sMin = sqrt(min(0.0015 / scale, 1.0));
	if ((f1 * 0.70 + 0.4125) * 1.70 - 0.52 <= sMin) return 0.0;
	vec3 q2 = vec3(cPsi * 2.20, sPsi * 2.20 + yv * 2.0, lr * 30.0 - time * 0.080);
	float f2 = float(fbm16(q2));

	float strands = f1 * 0.70 + f2 * 0.44;
	strands = pow(clamp(strands * 1.70 - 0.52, 0.0, 1.0), 2.2);
	return strands * scale;
}

vec3 discSource(float sr, float g, float dens, out float Tphys) {
	float Tn = ptTempX0(sr);
	float Tpeak = mix(3200.0, 12000.0, discTemp);
	float TnFloor = max(Tn, 0.02);
	vec3 col = blackbody(Tpeak * TnFloor * g);
	Tphys = discTpeakPhys * TnFloor * g;
	float g2 = g * g;
	float emis = pow(Tn, 2.6) * (g2 * g2);
	float heat = 0.40 + 0.85 * min(dens, 1.8);
	return col * (emis * heat * discIntensity * 0.62);
}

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

	vec2 vUv = vec2((float(px.x) + 0.5) / float(sz.x), 1.0 - (float(px.y) + 0.5) / float(sz.y));
	vec2 ndc = vUv * 2.0 - 1.0;
	ndc.x *= aspect;
	float f = P.camRight.w;
	vec3 rl = normalize(vec3(ndc.x * f, ndc.y * f, -1.0));
	vec3 rd = normalize(P.camRight.xyz * rl.x + P.camUp.xyz * rl.y + P.camBack.xyz * rl.z);

	vec3 rel0 = P.camPosFov.xyz - P.holePosRs[0].xyz;
	float rs = P.holePosRs[0].w;
	float R0 = length(rel0);
	vec3 er = rel0 / max(R0, 1e-20);
	float cosA = dot(rd, er);
	vec3 perp = rd - er * cosA;
	float sinA = max(length(perp), 1e-7);
	vec3 et = perp / sinA;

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
		float cp = cos(phi), sp = sin(phi);
		vec3 posRs = (er * cp + et * sp) / max(u, 1e-6);

		for (int s = 0; s < 48 && phi < phiEnd && trans >= 0.004; s++) {
			float rRs = 1.0 / max(u, 1e-6);
			float ay = abs(posRs.y);
			float H = scaleHeightRs(max(length(posRs.xz), rin));
			float targetStep = max(min(rRs * 0.30, max(ay * 0.45, H * 0.7)), 0.01);
			float duu = du / max(u, 1e-5);
			float dphi = clamp(targetStep / max(rRs * sqrt(1.0 + duu * duu), 1e-5), 1e-5, phiEnd - phi);

			float v1 = u * (1.5 * u - 1.0);
			float um = u + 0.5 * dphi * du;
			float dum = du + 0.5 * dphi * v1;
			float un = u + dphi * dum;
			float dun = du + dphi * (um * (1.5 * um - 1.0));
			float cd = 1.0 - 0.5 * dphi * dphi;
			float sd = dphi * (1.0 - dphi * dphi * (1.0 / 6.0));
			float ncp = cp * cd - sp * sd;
			float nsp = sp * cd + cp * sd;
			vec3 nposRs = (er * ncp + et * nsp) / max(un, 1e-6);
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
							vec3 add = trans * discSource(sr, g, dens, Tphys) * (1.0 - att);
							color += add;
							float wt = dot(add, vec3(0.2126, 0.7152, 0.0722));
							tSum += wt * Tphys; tWeight += wt;
							trans *= att;
						}
					}
				}
			}
			phi += dphi; u = un; du = dun; cp = ncp; sp = nsp; posRs = nposRs;
		}
	}

	vec4 prev1 = imageLoad(gMarch1, px);
	float tr = captured ? 0.0 : trans;
	float Tmean = tWeight > 1e-9 ? tSum / tWeight : 0.0;
	imageStore(gMarch0, px, vec4(color, tr));
	imageStore(gMarch1, px, vec4(prev1.xyz, Tmean > 1.0 ? log(Tmean) : 0.0));
}

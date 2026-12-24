#[compute]
#version 450
// Per-frame 2D sky-view LUT (Hillaire 2020) for shaders/flight/sky_dome.gdshader.
// Parameterized by (relative azimuth in [0, pi], horizon-clustered elevation), splitting
// the sharp Mie phase out so the fragment shader evaluates pm(mu) per pixel.
layout(local_size_x = 8, local_size_y = 4) in;

layout(set = 0, binding = 0) uniform sampler2D uMS;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D outLut0;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D outLut1;
layout(rgba16f, set = 0, binding = 3) uniform restrict writeonly image2D outTv;

layout(set = 0, binding = 4, std140) uniform Params {
	vec4 p0; // (uRadius, uEye, uTop, uHR)
	vec4 p1; // (uHM, uMSN, el_hor, el_max)
	vec4 p2; // (uSunDir.x, uSunDir.y, uSunDir.z, 0)
	vec4 p3; // (uBetaR.xyz, 0)
	vec4 p4; // (uBetaM.xyz, 0)
	vec4 p5; // (uBetaMExt.xyz, 0)
	vec4 p6; // (uBetaO.xyz, 0)
	vec4 p7; // (uMieG.xyz, 0)
	vec4 p8; // the Moon's centre from the Sun's, Sun radii: towards the Sun, up, across; w 1 in an eclipse
	vec4 p9; // separations with the Sun least and wholly uncovered, shift per metre, 0
} P;
// The light an eclipse leaves (sim/observatory/eclipse_sky.gd).
layout(set = 0, binding = 5) uniform sampler2D uEclTab;

const float PI = 3.14159265359;
const float HALF_PI = 1.57079632679;
// Scale into RGBA16F so deep-twilight radiance stays above FP16 subnormals while
// peak radiance (~1-2 before uGain) stays well below 65504.
const float LUT_SCALE = 4096.0;

vec3 dens_inv(float z, float invHR, float invHM) {
	float zz = max(z, 0.0);
	return vec3(exp(-zz * invHR), exp(-zz * invHM), max(1.0 - abs(zz - 25000.0) * (1.0 / 15000.0), 0.0));
}

vec3 sun_depth_fast(float rp2, float bs, float R, float R2, float top2, float invHR, float invHM, out bool shadowed) {
	if (bs < 0.0 && bs * bs - (rp2 - R2) > 0.0) {
		shadowed = true;
		return vec3(1e4);
	}
	shadowed = false;
	float t1 = -bs + sqrt(max(bs * bs - (rp2 - top2), 0.0));
	float two_bs = 2.0 * bs;
	vec3 acc = vec3(0.0);
	float prev = 0.0;
	for (int i = 1; i <= 6; i++) {
		float u = float(i) * (1.0 / 6.0);
		float f = u * u;
		float dist = t1 * 0.5 * (f + prev);
		float r_sun = sqrt(rp2 + dist * (two_bs + dist));
		acc += dens_inv(r_sun - R, invHR, invHM) * (f - prev);
		prev = f;
	}
	acc *= t1;
	return P.p3.xyz * acc.x + P.p5.xyz * acc.y + P.p6.xyz * acc.z;
}

// As sky_dome.gdshader's sun_left() and air_left(), with x towards the Sun and z across.
vec3 sun_left(vec3 q, vec3 s) {
	float x = length(P.p8.xyz - (q - s * dot(q, s)) * P.p9.z);
	float u = sqrt(clamp((x - P.p9.x) / (P.p9.y - P.p9.x), 0.0, 1.0));
	return textureLod(uEclTab, vec2((0.5 + u * 127.0) / 128.0, 0.5), 0.0).rgb;
}
vec3 air_left(vec3 q, vec3 s) {
	const float RING[5] = float[5](5.096e3, 14.704e3, 42.426e3, 122.417e3, 353.222e3);
	vec3 acc = vec3(0.0);
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 5; i++) {
		vec3 w = exp(-RING[i] / vec3(137e3, 118e3, 102e3));
		for (int j = 0; j < 6; j++) {
			float a = (float(j) + 0.5) * PI / 3.0;
			acc += w * sun_left(q + vec3(cos(a), 0.0, sin(a)) * RING[i], s);
		}
		sum += w * 6.0;
	}
	return acc / sum;
}

vec3 deep_haze(float h, float sy) {
	float mu0 = max(sy, 0.0);
	if (mu0 <= 0.0) return vec3(0.0);
	float uHR = P.p0.w;
	float uHM = P.p1.x;
	float em = exp(-h / uHM);
	vec3 tau_r = P.p3.xyz * uHR * exp(-h / uHR);
	vec3 tau_m = P.p4.xyz * uHM * em;
	vec3 tau = tau_r + P.p5.xyz * uHM * em;
	float w = smoothstep(2.0, 4.0, dot(tau, vec3(0.3333)));
	if (w <= 0.0) return vec3(0.0);
	vec3 tau_s = tau_r + tau_m;
	vec3 omega = tau_s / max(tau, vec3(1e-9));
	vec3 g = tau_m * P.p7.xyz / max(tau_s, vec3(1e-9));
	vec3 k = sqrt(3.0 * (vec3(1.0) - omega) * (vec3(1.0) - omega * g));
	vec3 t = (0.5 + 0.75 * mu0) / (vec3(1.0) + 0.75 * (vec3(1.0) - g) * tau_s) * exp(-k * tau);
	return w * mu0 * t / PI;
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	ivec2 sz = imageSize(outLut0);
	if (px.x >= sz.x || px.y >= sz.y) return;

	float R = P.p0.x;
	float h = P.p0.y;
	float uTop = P.p0.z;
	float invHR = 1.0 / P.p0.w;
	float invHM = 1.0 / P.p1.x;
	float uMSN = P.p1.y;
	float el_hor = P.p1.z;
	float el_max = P.p1.w;

	int half_h = sz.y / 2;
	float el;
	bool below_hor = px.y < half_h;
	if (below_hor) {
		float t = float(half_h - 1 - px.y) / float(half_h - 1);
		float eps_b = min(1e-5, 0.01 * max(el_hor + HALF_PI, 0.0));
		el = mix(el_hor - eps_b, -HALF_PI, t * t);
	} else {
		float t = float(px.y - half_h) / float(half_h - 1);
		float eps = min(1e-5, 0.01 * max(el_max - el_hor, 0.0));
		el = mix(el_hor + eps, el_max - eps, t * t);
	}
	float dy = sin(el);
	float cos_el = cos(el);
	bool ecl = P.p8.w > 0.5;
	float az = (float(px.x) / float(sz.x - 1)) * PI;
	if (ecl) az = 2.0 * az - PI;
	float sy = P.p2.y;
	float cos_els = sqrt(max(1.0 - sy * sy, 0.0));
	float mu = clamp(dy * sy + cos_el * cos_els * cos(az), -1.0, 1.0);

	float top = R + uTop;
	float o_y = R + h;
	float o2 = o_y * o_y;
	float R2 = R * R;
	float top2 = top * top;
	float b = o_y * dy;
	float dT = b * b - (h - uTop) * (2.0 * R + h + uTop);
	if (dT <= 0.0) {
		imageStore(outLut0, px, vec4(0.0));
		imageStore(outLut1, px, vec4(0.0));
		if (px.x == 0) imageStore(outTv, ivec2(0, px.y), vec4(1.0));
		return;
	}
	float sT = sqrt(dT);
	float t0 = h > uTop ? max(-b - sT, 0.0) : 0.0;
	float t1 = -b + sT;
	if (t1 <= t0) {
		imageStore(outLut0, px, vec4(0.0));
		imageStore(outLut1, px, vec4(0.0));
		if (px.x == 0) imageStore(outTv, ivec2(0, px.y), vec4(1.0));
		return;
	}
	if (below_hor) {
		float dG = b * b - h * (2.0 * R + h);
		if (dG > 0.0) {
			float tg = -b - sqrt(dG);
			if (tg > 0.0) t1 = min(t1, tg);
		}
	}

	float pr = 3.0 / (16.0 * PI) * (1.0 + mu * mu);
	float invTop = 1.0 / uTop;
	float ms_scale = (uMSN - 1.0) / uMSN;
	float ms_bias = 0.5 / uMSN;
	float os = o_y * sy;
	float two_b = 2.0 * b;
	vec3 betaR = P.p3.xyz;
	vec3 betaM = P.p4.xyz;
	vec3 betaMExt = P.p5.xyz;
	vec3 betaO = P.p6.xyz;

	vec3 tau_v = vec3(0.0);
	vec3 L_rm = vec3(0.0); // Rayleigh direct + multiple scattering
	vec3 I_m = vec3(0.0);  // Mie direct without phase pm(mu)
	float span = t1 - t0;
	float prev = 0.0;
	vec3 s = vec3(cos_els, sy, 0.0);
	vec3 d = vec3(cos_el * cos(az), dy, cos_el * sin(az));
	// The shadow's edge crosses the ray a hundred kilometres out, where the steps are longest.
	int steps = ecl ? 32 : 16;
	for (int i = 1; i <= steps; i++) {
		float u = float(i) / float(steps);
		float f = u * u;
		float tm = t0 + span * 0.5 * (f + prev);
		float ds = span * (f - prev);
		prev = f;
		float rp2 = o2 + tm * (two_b + tm);
		float rp = sqrt(rp2);
		vec3 dn = dens_inv(rp - R, invHR, invHM);
		vec3 step_tau = (betaR * dn.x + betaMExt * dn.y + betaO * dn.z) * ds;
		vec3 tr_v = exp(-(tau_v + 0.5 * step_tau));
		float ps = os + tm * mu;
		bool shadowed;
		vec3 sd = sun_depth_fast(rp2, ps, R, R2, top2, invHR, invHM, shadowed);
		vec2 uv = vec2(clamp(ps / rp * 0.5 + 0.5, 0.0, 1.0), sqrt(clamp((rp - R) * invTop, 0.0, 1.0)));
		vec3 ms = textureLod(uMS, uv * ms_scale + ms_bias, 0.0).rgb;
		vec3 scat_r = betaR * dn.x;
		vec3 scat_m = betaM * dn.y;
		vec3 once = vec3(1.0);
		if (ecl) {
			once = sun_left(d * tm, s);
			ms *= air_left(d * tm, s);
		}
		L_rm += tr_v * (scat_r + scat_m) * ms * ds;
		if (!shadowed) {
			vec3 tr = tr_v * exp(-sd) * once;
			L_rm += tr * (scat_r * pr) * ds;
			I_m += tr * scat_m * ds;
		}
		tau_v += step_tau;
	}
	vec3 tv_end = exp(-tau_v);
	L_rm += deep_haze(h, sy) * (vec3(1.0) - tv_end);
	float ext_a = 1.0 - exp(-dot(tau_v, vec3(0.333)));
	imageStore(outLut0, px, vec4(min(L_rm * LUT_SCALE, vec3(65000.0)), ext_a));
	imageStore(outLut1, px, vec4(min(I_m * LUT_SCALE, vec3(65000.0)), 0.0));
	if (px.x == 0) imageStore(outTv, ivec2(0, px.y), vec4(tv_end, 1.0));
}

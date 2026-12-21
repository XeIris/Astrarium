// The glow's body (galaxy_glow*.gdshader). Specialised wrappers drop dead branches at compile
// time (LOCAL_DUST, NO_LOCAL_GRID, NO_ISM, CAT_MAP, ANALYTIC_DISC, MAP_DISC) so unused paths
// never cost GPU registers.
#include "res://shaders/common/temp_pass.gdshaderinc"
#include "res://shaders/galaxy/gal_model.gdshaderinc"

uniform vec3 uCamLocal = vec3(0.0, 0.0, 60.0);
uniform vec3 uBox = vec3(30.0, 4.0, 30.0);
uniform float uSphereR = 8.0;
uniform float uSphereCore = 0.5;
uniform float uRes = 0.0;
// Share of each population's light in stars too faint to resolve: (disc, spheroid).
uniform vec2 uFaint = vec2(1.0);
// Pixel value per L☉ kpc⁻² sr⁻¹ (the sky's star calibration, sim/galaxy/gal_visual.gd).
uniform float uGain = 1.0;
uniform float uField = 0.0;
// One pixel's angle (rad): the interstellar medium's finest drawn octave.
uniform float uPix = 1e-3;
uniform vec3 uDiscCol = vec3(1.0);
uniform vec3 uSphereCol = vec3(1.0);
uniform vec3 uYoungCol = vec3(1.0);
// Extinction in the red, green and blue channels relative to V.
uniform vec3 uExt = vec3(0.748, 1.0, 1.324);
// galaxylookcheck only: no light nearer than this.
uniform float uInner = 0.0;
#ifdef CAT_MAP
// Real far stars' light seen from the Sun (sim/galaxy/gal_neighbourhood.gd): read with
// texelFetch so RGB32F never relies on float32 linear filtering, wrapped in longitude and clamped in latitude.
uniform sampler2D uCatMap : filter_nearest, repeat_disable;
uniform mat3 uSunBasis = mat3(1.0);
uniform float uCatGain = 0.0;

vec3 cat_map(vec2 uv) {
	ivec2 size = textureSize(uCatMap, 0);
	vec2 p = uv * vec2(size) - 0.5;
	vec2 f = p - floor(p);
	int x0 = int(floor(p.x));
	x0 = ((x0 % size.x) + size.x) % size.x;
	int x1 = (x0 + 1) % size.x;
	int y0 = clamp(int(floor(p.y)), 0, size.y - 1);
	int y1 = clamp(int(floor(p.y)) + 1, 0, size.y - 1);
	vec3 a = mix(texelFetch(uCatMap, ivec2(x0, y0), 0).rgb, texelFetch(uCatMap, ivec2(x1, y0), 0).rgb, f.x);
	vec3 b = mix(texelFetch(uCatMap, ivec2(x0, y1), 0).rgb, texelFetch(uCatMap, ivec2(x1, y1), 0).rgb, f.x);
	return mix(a, b, f.y);
}
#endif
// The thinnest dust layer's scale height (kpc); large where there is none thinner.
uniform float uThin = 1e9;

#include "res://shaders/galaxy/gal_photo.gdshaderinc"
#include "res://shaders/galaxy/gal_volume.gdshaderinc"

#ifdef DUST_RING
const int N_DISC = 64;
const int N_SPHERE = 64;
#else
const int N_DISC = 32;
const int N_SPHERE = 16;
#endif
// The asinh scale (kpc) about the camera for rays from inside the disc's layer.
const float SC_INSIDE = 0.5;
const int N_NEAR = 4;
const int N_TAU = N_DISC + 1;

vec2 box_hit(vec3 o, vec3 d, vec3 b) {
	vec3 inv = 1.0 / d;
	vec3 t1 = (-b - o) * inv;
	vec3 t2 = (b - o) * inv;
	vec3 lo = min(t1, t2);
	vec3 hi = max(t1, t2);
	return vec2(max(max(lo.x, lo.y), lo.z), min(min(hi.x, hi.y), hi.z));
}

vec2 sphere_hit(vec3 o, vec3 d, float r) {
	float b = dot(o, d);
	float c = dot(o, o) - r * r;
	float h = b * b - c;
	if (h < 0.0) return vec2(1.0, 0.0);
	h = sqrt(h);
	return vec2(-b - h, -b + h);
}

// On Metal, log(x + sqrt(x*x + 1)) loses all precision on long negative
// sightlines through thin discs. Evaluate the positive half and use odd symmetry.
float gal_asinh(float x) {
	return sign(x) * asinh(abs(x));
}

// Light through a step of optical depth kd (V-band), using precomputed invExt = 1/uExt.
// Kept in full float32: FP16 overflows invExt/kd and rounds exp(-kc) to 1.0 on thin dust.
vec3 even_step_kd(float kd, vec3 invExt, inout vec3 trans) {
	if (kd <= 1e-6) return trans;
	vec3 kc = kd * uExt;
	vec3 t_next = trans * exp(-kc);
	vec3 inv_kc = invExt / kd;
	vec3 a = mix(trans * (vec3(1.0) - 0.5 * kc), (trans - t_next) * inv_kc, step(vec3(1e-4), kc));
	trans = t_next;
	return a;
}

// Optical depth where exp(-tau * min(uExt)) < 1e-6 (breaks march_sphere early).
const float TAU_OPAQUE = 19.0;
// Cap mediump tv[] storage well below FP16 max (65504) so mix() never sees +inf * 0 = NaN.
const float TAU_STORE_MAX = 64.0;

vec3 march_disc(vec3 o, vec3 d, float t0, float t1, float tc, float sc, float jit, float faint,
		vec2 ism, out mediump float tv[N_TAU], out vec4 leg, out vec4 arc, out vec2 sh) {
#ifdef LOCAL_DUST
	bool ld = uLDK > 0 && uLDFade > 0.0;
#else
	const bool ld = false;
#endif
	vec3 acc = vec3(0.0);
	float tau = 0.0;
	vec3 trans = vec3(1.0);
	float tm = clamp(uRes, t0, t1);
	float dn = (tm - t0) / float(N_NEAR);
	int ks = 0;
	int n_sh = 0;
	float tx = tm;
	vec2 uv = vec2(0.0);
#ifdef LOCAL_DUST
	if (ld) {
		for (int k = 0; k < LD_MAX; k++) {
			if (k >= uLDK || uLDR[k] > tm) break;
			ks = k + 1;
		}
		n_sh = uLDK - ks;
		tx = clamp(uLDR[uLDK - 1], tm, t1);
		uv = gal_ld_uv(d);
	}
	float r0 = ld ? uLDFade * uLDW[0] * gal_ld_at(uv, 0) : 0.0;
	float w0 = ld ? uLDFade * uLDW[0] : 0.0;
#else
	const float r0 = 0.0;
	const float w0 = 0.0;
#endif
	float u0 = gal_asinh((tx - tc) / sc);
	float u1 = gal_asinh((t1 - tc) / sc);
	float du_ref = (u1 - gal_asinh((t0 - tc) / sc)) / float(N_DISC - N_NEAR);
	float du = (u1 - u0) / float(N_DISC - N_NEAR - n_sh);
	leg = vec4(t0, dn, tm, t1);
	arc = vec4(tc, sc, u0, du);
	sh = vec2(tx, float(n_sh));
#ifndef NO_ISM
	float ism_d = gal_ism_dust(ism.x);
#else
	const float ism_d = 1.0;
#endif
	float ref_ratio = du > 0.0 ? du_ref / du : 0.0;
	vec3 invExt = 1.0 / uExt;
	float ea = exp(u0 + jit * du);
	float iea = 1.0 / ea;
	float ea_step = exp(du);
	float iea_step = 1.0 / ea_step;

	float inv_2arm = 0.5 / uArmHalf;
	vec2 o_arm = vec2(o.x * uArmRot.x + o.z * uArmRot.y, o.z * uArmRot.x - o.x * uArmRot.y) * inv_2arm + 0.5;
	vec2 d_arm = vec2(d.x * uArmRot.x + d.z * uArmRot.y, d.z * uArmRot.x - d.x * uArmRot.y) * inv_2arm;
#ifndef NO_LOCAL_GRID
	// Pre-intersect the solar 3D dust sphere once per ray to skip gal_ld3 outside it.
	vec2 t_ld = uLD3P.w > 0.0 ? sphere_hit(o - uLD3Sun, d, uLD3Blend.y) : vec2(1.0, 0.0);
	bool has_ld3 = uLD3P.w > 0.0 && t_ld.y > max(t_ld.x, t0) && t_ld.x < t1;
	vec3 inv_2ld3 = 0.5 / max(uLD3P.xyz, vec3(1e-6));
	vec3 inv_2ld3in = 0.5 / max(uLD3IP.xyz, vec3(1e-6));
	vec2 log2_ld3_cell = log2(max(uLD3Cell, vec2(1e-6)));
#endif
	for (int i = 0; i < N_DISC; i++) {
		tv[i] = min(tau, TAU_STORE_MAX);
		bool near_leg = i < N_NEAR;
#ifdef LOCAL_DUST
		bool in_shell = i >= N_NEAR && i < N_NEAR + n_sh;
#else
		const bool in_shell = false;
#endif
		float t;
		float ds;
		float foot;
		float rate = 0.0;
		float keep = 1.0;
		bool dust = true;
#ifdef LOCAL_DUST
		if (in_shell) {
			int k = ks + i - N_NEAR;
			float ta = min(max(tm, k > 0 ? uLDR[k - 1] : 0.0), t1);
			float te = min(uLDR[k], t1);
			ds = te - ta;
			float w = uLDFade * uLDW[k];
			rate = w * gal_ld_at(uv, k);
			keep = 1.0 - w;
			dust = w < 1.0;
			t = 0.5 * (ta + te);
			foot = ds;
		} else
#endif
		if (near_leg) {
			t = t0 + (float(i) + jit) * dn;
			ds = dn;
			rate = r0;
			keep = 1.0 - w0;
			dust = w0 < 1.0;
#ifndef NO_LOCAL_GRID
			foot = has_ld3 ? sqrt(sc * sc + (t - tc) * (t - tc)) * du_ref : 0.0;
#else
			foot = 0.0;
#endif
		} else {
			t = tc + sc * 0.5 * (ea - iea);
			ds = sc * 0.5 * (ea + iea) * du;
			foot = ds * ref_ratio;
			ea *= ea_step;
			iea *= iea_step;
		}
		if (ds == 0.0) continue;

		vec3 p = o + d * t;
		float R2 = p.x * p.x + p.z * p.z;
		float R = sqrt(R2);
		float ay = abs(p.y);
		vec3 m = vec3(0.0);
#ifdef ANALYTIC_DISC
		float a = uDisc.y;
		float zb2 = p.y * p.y + uDisc.z * uDisc.z;
		float zb = sqrt(zb2);
		float s = a + zb;
		float qm = R2 + s * s;
		float jd = uDisc.x * (a * R2 + (a + 3.0 * zb) * s * s) * inversesqrt(qm) / (qm * qm * zb2 * zb);
		float jy = 0.0;
		float dk = 0.0;
		float dg = 0.0;
		float wg = 0.0;
		// Past 2.6 kpc off the plane every arm/young/dust layer is < 1e-5 of its plane peak.
		if (ay < 2.6) {
			if (uYoung.w >= 0.5) {
				vec2 q = o_arm + d_arm * t;
				if (q.x > 0.0 && q.y > 0.0 && q.x < 1.0 && q.y < 1.0) m = textureLod(uArmMap, q, 0.0).rgb;
			}
			if (uSpiral.x > 0.0) jd += uSpiral.x * m.b * gal_sech2(ay / uSpiral.w);
			float env = gal_envelope(R);
			if (uYoung.x > 0.0) jy = uYoung.x * env * m.r * exp(-ay / uYoung.y) / (2.0 * uYoung.y);
			if (dust) {
				float hd = uDust.z + (R > uDustB.x ? uDust.w * (R - uDustB.x) : 0.0);
				dk = uDust.x * env * gal_sech2(ay / hd);
				if (uDustArm.x > 0.0) {
					float dr = R - uDustB.z;
					float ha = uDustB.y + (dr > 0.0 ? uDustB.w * dr * dr : 0.0);
					float yha = ay / ha;
					dk += uDustArm.x * m.g * exp(-yha * yha);
				}
			}
		}
		jd = max(jd, 0.0) * smoothstep(uEdge, 0.8 * uEdge, R);
#ifndef NO_LOCAL_GRID
		if (dust && has_ld3 && t > t_ld.x && t < t_ld.y) {
			vec3 dp = p - uLD3Sun;
			float r2 = dot(dp, dp);
			if (r2 < uLD3Blend.y * uLD3Blend.y) {
				wg = uLD3P.w * (1.0 - smoothstep(uLD3Blend.x, uLD3Blend.y, sqrt(r2)));
				if (abs(dp.y) < uLD3P.y) {
					vec3 sl = dp * uLDBasis;
					vec3 uvw = sl * inv_2ld3 + 0.5;
					if (uvw.x > 0.0 && uvw.x < 1.0 && uvw.z > 0.0 && uvw.z < 1.0) {
						float tb = 0.0;
						if (uLD3IP.w > 0.0) {
							vec3 eb = uLD3IP.xyz - abs(sl);
							tb = clamp(min(min(eb.x, eb.y), eb.z) / uLD3IP.w, 0.0, 1.0);
						}
						float log2_foot = log2(max(foot, 1e-9));
						float rho_in = tb > 0.0 ? textureLod(uLD3In, sl * inv_2ld3in + 0.5, max(log2_foot - log2_ld3_cell.y, 0.0)).r : 0.0;
						float g = tb >= 1.0 ? rho_in : mix(textureLod(uLD3, uvw, max(log2_foot - log2_ld3_cell.x, 0.0)).r, rho_in, tb);
						dg = g * wg;
					}
				}
			}
		}
#endif
#elif defined(MAP_DISC)
		if (uYoung.w >= 0.5) {
			vec2 q = o_arm + d_arm * t;
			if (q.x > 0.0 && q.y > 0.0 && q.x < 1.0 && q.y < 1.0) m = textureLod(uArmMap, q, 0.0).rgb;
		}
		float jd = max(uDiscMap.x * m.b * exp(-ay / uDiscMap.y) / (2.0 * uDiscMap.y), 0.0) * smoothstep(uEdge, 0.8 * uEdge, R);
		float env = gal_envelope(R);
		float jy = uYoung.x > 0.0 ? uYoung.x * env * m.r * exp(-ay / uYoung.y) / (2.0 * uYoung.y) : 0.0;
		float dk = dust && uDustMap.x > 0.0 ? uDustMap.x * m.g * exp(-ay / uDustMap.y) / (2.0 * uDustMap.y) : 0.0;
		const float dg = 0.0;
		const float wg = 0.0;
#else
		if (uYoung.w >= 0.5) {
			vec2 q = o_arm + d_arm * t;
			if (q.x > 0.0 && q.y > 0.0 && q.x < 1.0 && q.y < 1.0) m = textureLod(uArmMap, q, 0.0).rgb;
		}
		float jd;
		if (uDiscMap.x > 0.0) {
			jd = uDiscMap.x * m.b * exp(-ay / uDiscMap.y) / (2.0 * uDiscMap.y);
		} else {
			float a = uDisc.y;
			float zb2 = p.y * p.y + uDisc.z * uDisc.z;
			float zb = sqrt(zb2);
			float s = a + zb;
			float qm = R2 + s * s;
			jd = uDisc.x * (a * R2 + (a + 3.0 * zb) * s * s) * inversesqrt(qm) / (qm * qm * zb2 * zb);
		}
		if (uSpiral.x > 0.0) jd += uSpiral.x * m.b * gal_sech2(ay / uSpiral.w);
		jd = max(jd, 0.0) * smoothstep(uEdge, 0.8 * uEdge, R);
		float env = gal_envelope(R);
		float jy = uYoung.x > 0.0 ? uYoung.x * env * m.r * exp(-ay / uYoung.y) / (2.0 * uYoung.y) : 0.0;
		float dk = 0.0;
		float dg = 0.0;
		float wg = 0.0;
		if (dust) {
			if (uDustMap.x > 0.0) dk = uDustMap.x * m.g * exp(-ay / uDustMap.y) / (2.0 * uDustMap.y);
			if (uDust.x > 0.0) {
				float hd = uDust.z + (R > uDustB.x ? uDust.w * (R - uDustB.x) : 0.0);
				dk = uDust.x * env * gal_sech2(ay / hd);
				if (uDustArm.x > 0.0) {
					float dr = R - uDustB.z;
					float ha = uDustB.y + (dr > 0.0 ? uDustB.w * dr * dr : 0.0);
					float yha = ay / ha;
					dk += uDustArm.x * m.g * exp(-yha * yha);
				}
			}
			if (uRing[0].z > 0.0) dk += gal_rings(R, p.y);
#ifndef NO_LOCAL_GRID
			if (has_ld3 && t > t_ld.x && t < t_ld.y) {
				float g = gal_ld3(p, foot, wg);
				dg = g * wg;
			}
#endif
		}
#endif
		// The shells' share is 1 − keep, the grid's wg; the model's dust has what they leave.
		float kk = max(keep - wg, 0.0) * dk * ism_d + dg + rate;
		float in_mask = step(uInner, t);
		float near = (t < uRes ? faint : 1.0) * in_mask;
		vec3 old = jd * near * uDiscCol;
		vec3 young = jy * ism.y * in_mask * uYoungCol;
		vec3 emit = old + young;
		if (uPhoto > 0.0 && uMedium > 0 && (uMedium == SOMBRERO || ay < (uMedium == SMC ? 4.5 : 2.0))) {
			float opacity = dk;
			float footprint = max(uPix * t, 0.42 * ds);
			vec3 detailed = medium_light(p, R, m, jd * near, jy * in_mask, footprint, old, young, opacity);
			emit = mix(emit, detailed * in_mask, uPhoto);
			if (dust) kk = mix(kk, max(keep - wg, 0.0) * opacity + dg + rate, uPhoto);
		}
		float kd = kk * ds;
		vec3 att = even_step_kd(kd, invExt, trans);
		acc += emit * ds * att;
		tau += kd;
	}
	tv[N_DISC] = min(tau, TAU_STORE_MAX);
	return acc;
}

vec3 march_sphere(vec3 o, vec3 d, float t0, float t1, float tc, float sc, float jit, float faint,
		bool has_disc, mediump float tv[N_TAU], vec4 leg, vec4 arc, vec2 sh) {
	float u0 = gal_asinh((t0 - tc) / sc);
	float u1 = gal_asinh((t1 - tc) / sc);
	float du = (u1 - u0) / float(N_SPHERE);
	float tau_end = has_disc ? tv[N_DISC] : 0.0;
	vec3 att_end = tau_end > 0.0 ? exp(-tau_end * uExt) : vec3(1.0);
	// Centre the quadratic at closest approach. With a telephoto view,
	// subtracting two camera-distance squares loses the entire nucleus.
	o += tc * d;
	float inv_bz = 1.0 / uBar.z;
	float inv_bw = 1.0 / uBar.w;
	vec3 ob = vec3(o.x * uBar.x + o.z * uBar.y, o.y * inv_bw, (-o.x * uBar.y + o.z * uBar.x) * inv_bz);
	vec3 db = vec3(d.x * uBar.x + d.z * uBar.y, d.y * inv_bw, (-d.x * uBar.y + d.z * uBar.x) * inv_bz);
	float ob2 = dot(ob, ob);
	float two_ob_db = 2.0 * dot(ob, db);
	float db2 = dot(db, db);
	float k_bar = inv_bz * inv_bw;
	// A flattened power-cutoff bulge (c/a = 0.26 in the Milky Way) is < 1e-7 past 4*rc in bar frame.
	float max_r2 = uSphere.x < 0.5 ? 16.0 * uSphere.w * uSphere.w : 1e30;
	float inv_rc2 = uSphere.x < 0.5 ? 1.0 / (uSphere.w * uSphere.w) : 0.0;
	if (uSphere.x < 0.5) {
		float disc_e = 0.25 * two_ob_db * two_ob_db - db2 * (ob2 - max_r2);
		if (disc_e <= 0.0) return vec3(0.0);
		float sh_e = sqrt(disc_e);
		float inv_db2 = 1.0 / max(db2, 1e-12);
		float te0 = (-0.5 * two_ob_db - sh_e) * inv_db2;
		float te1 = (-0.5 * two_ob_db + sh_e) * inv_db2;
		if (te1 <= t0 - tc || te0 >= t1 - tc) return vec3(0.0);
	}
	float inv_dn = 1.0 / max(leg.y, 1e-9);
	float sh_scale = sh.y / max(sh.x - leg.z, 1e-9);
	float inv_sc = 1.0 / arc.y;
	float inv_du = 1.0 / max(arc.w, 1e-9);
	float e = exp(u0 + jit * du);
	float ie = 1.0 / e;
	float e_step = exp(du);
	float ie_step = 1.0 / e_step;
	vec3 acc = vec3(0.0);
	for (int i = 0; i < N_SPHERE; i++) {
		float offset = sc * 0.5 * (e - ie);
		float t = tc + offset;
		float ch = 0.5 * (e + ie);
		e *= e_step;
		ie *= ie_step;
		float r2 = max(ob2 + offset * (two_ob_db + db2 * offset), 1e-6);
		if (r2 > max_r2) continue;
		vec3 att = vec3(1.0);
		if (tau_end > 0.0 && t > leg.x) {
			if (t >= leg.w) {
				if (tau_end > TAU_OPAQUE) break;
				att = att_end;
			} else {
				float x;
				if (t < leg.z) {
					x = (t - leg.x) * inv_dn;
				} else if (t < sh.x) {
					x = float(N_NEAR) + (t - leg.z) * sh_scale;
				} else {
					x = float(N_NEAR) + sh.y + (gal_asinh((t - arc.x) * inv_sc) - arc.z) * inv_du;
				}
				x = clamp(x, 0.0, float(N_DISC) - 1e-3);
				int idx = int(x);
				float tau_s = mix(tv[idx], tv[idx + 1], x - float(idx));
				if (tau_s > TAU_OPAQUE) break;
				att = tau_s > 1e-5 ? exp(-tau_s * uExt) : vec3(1.0);
			}
		}
#if defined(ANALYTIC_DISC) || defined(MAP_DISC)
		float js;
		if (uSphere.x < 0.5) {
			js = k_bar * uSphere.y * exp((-0.5 * uSphere.z) * log(r2) - r2 * inv_rc2);
		} else {
			float r = sqrt(r2);
			float ra = r + uSphere.z;
			js = k_bar * uSphere.y * uSphere.z / (6.2831853 * r * ra * ra * ra);
		}
#else
		float js = gal_sphere_j_r2(r2, k_bar);
#endif
#ifdef DUST_RING
		// The optical exposure loses the outer halo before the ring.
		js *= mix(1.0, 1.0 - 0.86 * smoothstep(15.0, 100.0, r2), uPhoto);
#endif
		acc += js * (sc * ch * (t < uRes ? faint : 1.0) * step(uInner, t)) * att;
	}
	return acc * du;
}

void fragment() {
	if (is_temp_pass(CAMERA_VISIBLE_LAYERS)) discard;
	// Camera-relative world direction, then galaxy-local (the model has no scale).
	vec3 dw = normalize((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	vec3 d = normalize(transpose(mat3(MODEL_MATRIX)) * dw);
	vec3 o = uCamLocal;
	// A per-pixel offset from an integer hash: structured noise (interleaved gradient)
	// reads as hatching across a thin dust lane, white noise as grain.
	uvec2 px = uvec2(FRAGCOORD.xy);
	uint hh = px.x * 1973u + px.y * 9277u + 26699u;
	hh = (hh ^ (hh >> 16u)) * 2246822519u;
	hh = (hh ^ (hh >> 13u)) * 3266489917u;
	hh ^= hh >> 16u;
	float jit = float(hh >> 8u) * (1.0 / 16777216.0);
	vec3 disc = vec3(0.0);
	mediump float tv[N_TAU];
	vec4 leg = vec4(1e30);
	vec4 arc = vec4(0.0, 1.0, 0.0, 1.0);
	vec2 sh = vec2(0.0);
	vec2 tbx = box_hit(o, d, uBox);
	tbx.x = max(tbx.x, 0.0);
	bool extra_gas = uPhoto > 0.0 && (uMedium == SMC || uMedium == COMPANION);
	bool disc_on = (extra_gas || uDisc.x > 0.0 || uDiscMap.x > 0.0 || uYoung.x > 0.0 || uSpiral.x > 0.0
		|| uDust.x > 0.0 || uDustMap.x > 0.0 || uRing[0].z > 0.0) && tbx.y > tbx.x;
	if (disc_on) {
		float sc = max(min(uDisc.z, uThin), 0.005) / max(abs(d.y), 1e-4);
		if (extra_gas) sc = (uMedium == SMC ? 0.44 : 0.12) / max(abs(d.y), 1e-4);
		if (uPhoto > 0.0 && uMedium == ANDROMEDA) sc = 0.095 / max(abs(d.y), 1e-4);
		float tc = clamp(-o.y / (abs(d.y) > 1e-6 ? d.y : 1e-6), tbx.x, tbx.y);
#ifndef NO_ISM
		bool outside = abs(o.y) > uISMLayer.y || any(greaterThan(abs(o), uBox));
#else
		const bool outside = false;
#endif
		if (!outside) {
			sc = min(sc, SC_INSIDE);
			tc = tbx.x;
		}
#ifndef NO_ISM
		vec2 ism = outside && uPhoto < 1.0 ? gal_ism(o + d * tc, tc * uPix) : vec2(1.0);
#else
		const vec2 ism = vec2(1.0);
#endif
		// Bound grain where a grazing ray spans many clouds.
		float offset = mix(jit, 0.5, 0.68 * uPhoto);
		disc = march_disc(o, d, tbx.x, tbx.y, tc, sc, offset, uFaint.x, ism, tv, leg, arc, sh);
	}
	vec3 sph = vec3(0.0);
	vec2 ts = sphere_hit(o, d, uSphereR);
	ts.x = max(ts.x, 0.0);
	if (ts.y > ts.x && uSphere.y > 0.0) {
		float sc = max(uSphere.x < 0.5 ? uSphere.w * 0.3 : (uSphere.x < 1.5 ? uSphere.z * 0.5 : uSphereCore), 0.02);
		float tc = clamp(-dot(o, d), ts.x, ts.y);
		sph = march_sphere(o, d, ts.x, ts.y, tc, sc, jit, uFaint.y, disc_on, tv, leg, arc, sh);
	}
	vec3 col = disc + sph * uSphereCol;
	if (uPhoto > 0.0) {
		vec3 imaged = col;
		if (uMedium == MW) {
			float nucleus = 1.0 - smoothstep(0.35, 1.9, length(cross(o, d)));
			imaged = col * (1.0 + vec3(0.12, 0.28, 0.43) * nucleus);
		} else if (uMedium == WHIRLPOOL) {
			imaged = col * vec3(0.35, 0.29, 0.26);
		} else if (uMedium == COMPANION) {
			imaged = (disc + sph * uSphereCol * 0.34) * vec3(0.64, 0.70, 0.77);
		} else if (uMedium == SOMBRERO) {
			float radius = length(cross(o, d));
			vec3 core = vec3(5.50, 6.82, 10.20) * (1.0 + 0.68 * exp(-2.8 * radius));
			vec3 tint = mix(core, vec3(4.46, 5.24, 5.88), smoothstep(1.08, 5.0, radius));
			tint *= 1.0 + 0.45 * smoothstep(5.5, 7.7, radius);
			imaged = col * tint;
		} else if (uMedium == SMC) {
			imaged = (disc + sph * uSphereCol * 0.021) * vec3(1.03, 1.10, 1.07);
		} else if (uMedium == ANDROMEDA) {
			imaged = disc * (1.0 - 0.76 * uAssociations) + sph * uSphereCol * vec3(0.56, 0.60, 0.67) * (1.0 - 0.12 * uAssociations);
		} else if (uMedium == LMC) {
			imaged = col * 0.92;
		} else if (uSphere.x > 1.5) {
			// A compact, unresolved nucleus with a finite instrumental footprint.
			vec3 impact = cross(o, d);
			float width2 = 0.00028 + pow(length(o) * uPix, 2.0);
			float core = dot(o, d) < 0.0 ? exp(-0.5 * dot(impact, impact) / width2) * 1.4e7 / width2 : 0.0;
			// The Hubble jet exposure (heic2411b) has a much steeper radial
			// stretch than the wide field that shows the globular clusters.
			float r = length(impact);
			float close_up = 1.0 - smoothstep(6.2, 15.9, uField);
			float wide = smoothstep(17.0, 57.0, uField);
			float halo = (0.35 + 0.145 * smoothstep(0.0, 1.4, r)) / (1.0 + pow(0.244 * r, 1.63));
			halo = mix(halo, 0.35 / (1.0 + pow(1.97 * r, 1.44)), close_up);
			halo = mix(halo, mix(0.59, 3.5, smoothstep(0.9, 3.6, r)) * (1.0 - 0.44 * smoothstep(8.0, 32.0, r)), wide);
			float outer = smoothstep(3.3, 7.5, r / (1.0 + 3.0 * wide));
			vec3 tint = mix(vec3(0.93, 1.0, 1.09 + 0.68 * outer), vec3(1.18, 0.99, 0.66), close_up * smoothstep(0.0, 1.1, r));
			imaged = col * tint * halo + core * vec3(0.86, 0.97, 1.2);
		}
		// The resolved associations carry part of the visible luminosity.
		if (uAssociations > 0.0) {
			float diffuse = 1.0;
			if (uMedium == TRIANGULUM) diffuse = 0.115;
			if (uMedium == COMPANION) diffuse = 0.145;
			if (uMedium == LMC) diffuse = 0.060;
			if (uMedium == SMC) diffuse = 0.135;
			if (uMedium == WHIRLPOOL) diffuse = 0.071;
			imaged *= mix(1.0, diffuse, uAssociations);
		}
		if (uSatellites) {
			for (int i = 0; i < 2; i++) {
				imaged += vec3(1.1, 1.0, 0.96) * companion_light(o, d, uCentres[i], uAxes[i]);
			}
		}
		col = mix(col, imaged, uPhoto);
	}
	col *= uGain;
#ifdef CAT_MAP
	if (uCatGain > 0.0) {
		vec3 s = transpose(uSunBasis) * d;
		vec2 uv = vec2(fract(atan(-s.z, s.x) / 6.2831853), 0.5 - asin(clamp(s.y, -1.0, 1.0)) / 3.1415927);
		col = max(col - uCatGain * cat_map(uv), vec3(0.0));
	}
#endif
	ALBEDO = col;
}

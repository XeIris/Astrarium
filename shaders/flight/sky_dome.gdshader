// THE SKY DOME: a spherical atmosphere seen from inside a 3000 km sphere. From orbit
// it is the limb. An atmosphere with measured scattering coefficients (uPhysical:
// Earth) is single-scattered: Rayleigh λ⁻⁴, Mie and ozone absorption, each sample lit
// through its own sun path and dark in the planet's shadow, so sunsets redden, the
// Chappuis band keeps the twilight zenith blue, and the Earth shadow and Belt of Venus
// appear (Bruneton 2017 coefficients; docs/physics/sky.md#flight-sky). Multiple
// scattering comes from a precomputed table (sim/flight/sky_ms.gd, Hillaire 2020).
// Mars (dust) and Titan (haze) use the same path with their own coefficients, the
// aerosol's albedo and g per primary. Earth adds its night emission: 557.7 nm and
// 630 nm airglow and the auroral ovals. Other bodies use the older grey column.
//
// Depth-tested, no depth write, back faces, transparent (blend_mix). Transparent
// objects draw after all opaque ones, so it must depth-test, or it draws over the
// vehicle.
//
// Alpha is coverage, steeper than the radiance: in daylight the sky is 10⁴ brighter
// than the stars, and with no adapted exposure here the way to say so is to cover
// them. compose.glsl blends it premultiplied over the orrery.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_front;

uniform vec3 uSunDir = vec3(0.0, 1.0, 0.0);
uniform vec3 uTint;
uniform vec3 uHaze;
uniform float uEye = 0.0;
uniform float uScaleH = 8500.0;
uniform float uHasAir = 1.0;
uniform float uThick = 1.05;
uniform float uRadius = 6.371e6;    // the planet, m
uniform float uPhysical = 0.0;
// Sea-level coefficients, m⁻¹, for the R, G, B primaries (680, 550, 440 nm).
uniform vec3 uBetaR = vec3(5.802e-6, 13.558e-6, 33.1e-6);
uniform vec3 uBetaM = vec3(3.996e-6);
uniform vec3 uBetaMExt = vec3(4.44e-6);  // aerosol extinction; Earth's albedo is 0.9
uniform vec3 uBetaO = vec3(0.650e-6, 1.881e-6, 0.085e-6);
uniform float uHR = 8000.0;
uniform float uHM = 1200.0;
uniform vec3 uMieG = vec3(0.8);
uniform float uTop = 96000.0;       // the scattering shell's height, m
uniform float uSkyFlux = 1.0;       // the star's irradiance relative to the calibration
// Night emission (Earth): airglow on/off, the geomagnetic north pole in this dome's
// frame, Kp, and the display gain it is drawn at once the sun is down.
uniform float uAirglow = 0.0;
uniform vec3 uMagPole = vec3(0.0, 1.0, 0.0);
uniform float uKp = 0.0;
uniform float uAurora = 0.0;
uniform float uEmitGain = 0.0;
uniform float uEmitGrey = 0.0;   // 1: as a dark-adapted eye sees it, without colour
// The ecliptic's pole in this dome's frame (either sign), for the zodiacal light, and
// noctilucent clouds' occurrence at the site and season (0–1).
uniform vec3 uEclPole = vec3(0.0, 1.0, 0.0);
uniform float uZodiac = 0.0;
uniform float uNLC = 0.0;
uniform float uGain = 10.0;         // SkyMS.GAIN: the pad's noon zenith at the old calibration
// A camera's exposure for the sunlit sky, relative to day; night emission is not scaled.
uniform float uSkyExposure = 1.0;
// The Moon's direction and angular radius (rad; 0 for none). Air scatters in front of it, so
// over its disc the coverage is the air's real extinction and the orrery's Moon shows through.
uniform vec3 uMoonDir = vec3(0.0, 1.0, 0.0);
uniform float uMoonR = 0.0;
// Below 1, opaque geometry is the only thing with alpha 1: the overlay's mask reads that.
uniform float uCoverMax = 1.0;
// Ψ(h, μ_s), the multiply scattered light per unit σ_s (SkyMS); u is μ_s, v is √(h/top).
uniform sampler2D uMS : filter_linear, repeat_disable;
uniform float uMSN = 32.0;
// Per-frame 2D sky-view LUT (render/sky_lut_pass.gd, shaders/flight/sky_lut.glsl).
uniform float uSkyLut = 0.0;
uniform sampler2D uSkyLut0 : filter_linear, repeat_disable;
uniform sampler2D uSkyLut1 : filter_linear, repeat_disable;
uniform sampler2D uSkyLutTv : filter_linear, repeat_disable;
uniform vec4 uSkyLutRange = vec4(0.0, 1.5707963, 192.0, 128.0);
// The Moon in front of the Sun (sim/observatory/eclipse_sky.gd): its centre from the Sun's in Sun radii,
// the separations where the Sun is least and wholly uncovered with the shift per metre, and the light left
// between them, over the root of the way.
uniform float uEclipse = 0.0;
uniform vec3 uEclOff = vec3(10.0, 0.0, 0.0);
uniform vec3 uEclScale = vec3(0.0, 2.0, 0.0);
uniform sampler2D uEclTab : hint_default_white, filter_linear, repeat_disable;
varying vec3 vDir;

vec3 sun_left(vec3 q, vec3 s) {
	float x = length(uEclOff - (q - s * dot(q, s)) * uEclScale.z);
	float u = sqrt(clamp((x - uEclScale.x) / (uEclScale.y - uEclScale.x), 0.0, 1.0));
	return textureLod(uEclTab, vec2((0.5 + u * 127.0) / 128.0, 0.5), 0.0).rgb;
}
// The same over the air round q, which lights it at second hand (EclipseSky.RINGS, REACH).
vec3 air_left(vec3 q, vec3 s) {
	const float RING[5] = float[5](5.096e3, 14.704e3, 42.426e3, 122.417e3, 353.222e3);
	vec3 acc = vec3(0.0);
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 5; i++) {
		vec3 w = exp(-RING[i] / vec3(137e3, 118e3, 102e3));
		for (int j = 0; j < 6; j++) {
			float a = (float(j) + 0.5) * TAU / 6.0;
			acc += w * sun_left(q + vec3(cos(a), 0.0, sin(a)) * RING[i], s);
		}
		sum += w * 6.0;
	}
	return acc / sum;
}

// Column density from the eye, in sea-level scale heights, ∫ exp(−z/H) ds / H through
// a spherical shell and stopping at the ground, so a tangent ray from altitude
// shows the limb.
float column(vec3 d) {
	float R = uRadius;
	float H = max(uScaleH, 1.0);
	float top = 12.0 * H;                               // e⁻¹² of the air is above this
	float h = uEye;
	float r0 = R + h;
	float b = r0 * d.y;                                 // dot(ro, rd), ro straight up
	// where the ray leaves the top of the atmosphere (or enters it, from above)
	float cT = (h - top) * (2.0 * R + h + top);         // |ro|² − (R+top)², without cancellation
	float dT = b * b - cT;
	if (dT <= 0.0) return 0.0;
	float sT = sqrt(dT);
	float t0 = h > top ? max(-b - sT, 0.0) : 0.0;
	float t1 = -b + sT;
	if (t1 <= t0) return 0.0;
	// ...and where it meets the ground, if it does
	float cG = h * (2.0 * R + h);
	float dG = b * b - cG;
	if (dG > 0.0) {
		float tg = -b - sqrt(dG);
		if (tg > 0.0) t1 = min(t1, tg);
	}
	// sixteen samples, crowded toward the start where the air is densest from
	// inside and spread through the tangent point from outside
	float acc = 0.0;
	float span = t1 - t0;
	float prev = 0.0;
	for (int i = 1; i <= 16; i++) {
		float u = float(i) / 16.0;
		float f = u * u;
		float tm = t0 + span * 0.5 * (f + prev);
		float ds = span * (f - prev);
		prev = f;
		vec3 p = vec3(0.0, r0, 0.0) + d * tm;
		float z = length(p) - R;
		acc += exp(-max(z, 0.0) / H) * ds;
	}
	return acc / H;
}


// Rayleigh, Mie and ozone densities (relative to sea level) at height z.
vec3 dens_inv(float z, float invHR, float invHM) {
	float zz = max(z, 0.0);
	return vec3(exp(-zz * invHR), exp(-zz * invHM), max(1.0 - abs(zz - 25000.0) * (1.0 / 15000.0), 0.0));
}

// Optical depth (per channel) from a point with |p|² = rp2 and p·s = bs toward the sun.
// Sets shadowed = true inside the planet's geometric shadow so callers can skip exp(-tau).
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
	return uBetaR * acc.x + uBetaMExt * acc.y + uBetaO * acc.z;
}

// Optical depth (per channel) from p toward the sun; a huge value in the shadow.
vec3 sun_depth(vec3 p, vec3 s) {
	float R = uRadius;
	float top = R + uTop;
	bool shadowed;
	return sun_depth_fast(dot(p, p), dot(p, s), R, R * R, top * top, 1.0 / uHR, 1.0 / uHM, shadowed);
}

vec3 seen_dark(vec3 e) {
	return mix(e, vec3(0.9, 0.98, 1.12) * dot(e, vec3(0.25, 0.6, 0.15)), uEmitGrey);
}

// Volume emission (sky units per metre, per unit solar irradiance in the band) at p.
// Airglow: O(¹S) 557.7 nm, 250 R at the zenith from a layer at 97 km, and O(¹D) 630 nm,
// 50 R near 250 km. Aurora: an oval round the geomagnetic pole whose midnight edge
// moves equatorward 2° per Kp from 70°, 3° further poleward at noon, green near
// 110 km and red above 200 km, 1 kR at Kp 2 doubling per unit. 1 R of 557.7 nm is
// 1.5e-12 of the G band's solar irradiance per steradian.
vec3 emitted(vec3 p, float z) {
	vec3 e = vec3(0.0);
	float green = exp(-pow((z - 97000.0) / 6000.0, 2.0)) / 10600.0 * 250.0;
	float red = exp(-pow((z - 250000.0) / 30000.0, 2.0)) / 53200.0 * 50.0;
	e += uAirglow * (green * vec3(0.30, 1.0, 0.06) + red * vec3(1.0, 0.05, 0.02));
	if (uAurora > 0.5) {
		vec3 n = normalize(p);
		float sm = dot(n, uMagPole);
		float lat = degrees(asin(clamp(abs(sm), 0.0, 1.0)));
		// Magnetic local time: the angle from the anti-sun meridian.
		vec3 q = normalize(n - uMagPole * sm + vec3(1e-6));
		vec3 night = -normalize(uSunDir - uMagPole * dot(uSunDir, uMagPole) + vec3(1e-6));
		float cmid = dot(q, night);
		float edge = 70.0 - 2.0 * uKp + 1.5 * (1.0 - cmid);
		float w = 2.5 + 0.6 * uKp;
		float band = exp(-pow((lat - (edge + w)) / w, 2.0));
		// Arcs: thin in latitude and long along the oval, folded where they bend.
		float mlon = atan(dot(q, cross(uMagPole, night)), cmid);
		float arcs = pow(0.5 + 0.5 * sin((lat - edge) * 4.0 + 1.6 * sin(mlon * 9.0) + 0.7 * sin(mlon * 23.0)), 4.0);
		float kr = 1000.0 * exp2(uKp - 2.0) * band * (0.15 + 0.85 * arcs);
		float g = exp(-pow((z - 110000.0) / 12000.0, 2.0)) / 21300.0;
		float r = 0.3 * exp(-pow((z - 230000.0) / 40000.0, 2.0)) / 70900.0;
		e += kr * (g * vec3(0.30, 1.0, 0.06) + r * vec3(1.0, 0.05, 0.02));
	}
	return e * 1.5e-12;
}

// Zodiacal light, in S10 (one V = 10 solar-type star per square degree: 6.5e-12 of the
// Sun's irradiance per sr), fitted to Leinert et al. (1998) table 17 within ~30%: in the
// ecliptic 3500 at 30° elongation, 260 at 90°, 150 at 135° and 180 in the gegenschein;
// 60 at the ecliptic poles. Reflected sunlight, slightly reddened.
vec3 zodiacal(vec3 d, vec3 s) {
	float eps = degrees(acos(clamp(dot(d, s), -1.0, 1.0)));
	float beta = degrees(asin(clamp(abs(dot(d, uEclPole)), 0.0, 1.0)));
	float ecl = 100.0 + 160.0 * pow(max(eps, 15.0) / 90.0, -2.8) + 60.0 * exp(-pow((eps - 180.0) / 8.0, 2.0));
	float s10 = 60.0 + (ecl - 60.0) * exp(-beta / 25.0);
	return s10 * 6.5e-12 * vec3(1.05, 1.0, 0.90);
}

// Noctilucent clouds: ice at 83 km over the summer pole (Gadsden & Schröder 1989), a
// vertical optical depth of ~3e-4 at 550 nm going as λ^−2.5, forward scattering
// (g = 0.6), in billows. Lit only where the sun still reaches 83 km, so they show in
// deep twilight against a dark sky. Returns radiance per unit solar irradiance.
float nlc_noise(vec2 x) {
	vec2 i = floor(x); vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	float a = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5453);
	float b = fract(sin(dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7))) * 43758.5453);
	float c = fract(sin(dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	float e = fract(sin(dot(i + vec2(1.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	return mix(mix(a, b, f.x), mix(c, e, f.x), f.y);
}
vec3 noctilucent(vec3 o, vec3 d, vec3 s) {
	float R = uRadius;
	float Rn = R + 83000.0;
	float b = dot(o, d);
	float c = dot(o, o) - Rn * Rn;
	float disc = b * b - c;
	if (disc <= 0.0) return vec3(0.0);
	float t = c > 0.0 ? -b - sqrt(disc) : -b + sqrt(disc);
	if (t <= 0.0) return vec3(0.0);
	float dG = b * b - (dot(o, o) - R * R);
	if (dG > 0.0 && -b - sqrt(dG) > 0.0 && -b - sqrt(dG) < t) return vec3(0.0);
	vec3 p = o + d * t;
	vec3 n = p / length(p);
	// 1.5 km thick; grazing paths capped where the shell's curvature takes over.
	float path = 1500.0 / max(abs(dot(n, d)), sqrt(2.0 * 1500.0 / Rn));
	vec2 q = p.xz / 9000.0;
	float bill = nlc_noise(q + vec2(0.0, 3.0 * nlc_noise(q * 0.3)));
	float bands = 0.5 + 0.5 * sin(dot(p.xz, vec2(0.7, 0.3)) / 2500.0 + 4.0 * bill);
	float patch = smoothstep(0.35, 0.8, nlc_noise(q * 0.15)) * (0.4 + 0.6 * bands);
	float mu = dot(d, s);
	float dm = 1.0 + 0.36 - 1.2 * mu;
	float hg = (1.0 - 0.36) / (4.0 * PI * dm * sqrt(dm));
	vec3 beta = 2e-7 * vec3(0.76, 1.0, 1.51);
	return uNLC * patch * beta * path * hg * exp(-sun_depth(p, s));
}

// The night emission along the ray, through a 400 km shell, 48 samples.
vec3 emission(vec3 d) {
	float R = uRadius;
	float top = R + 400000.0;
	vec3 o = vec3(0.0, R + uEye, 0.0);
	float b = dot(o, d);
	float dT = b * b - (dot(o, o) - top * top);
	if (dT <= 0.0) return vec3(0.0);
	float t0 = max(-b - sqrt(dT), 0.0);
	float t1 = -b + sqrt(dT);
	float dG = b * b - (dot(o, o) - R * R);
	if (dG > 0.0) {
		float tg = -b - sqrt(dG);
		if (tg > 0.0) t1 = min(t1, tg);
	}
	if (t1 <= t0) return vec3(0.0);
	vec3 acc = vec3(0.0);
	float ds = (t1 - t0) / 48.0;
	for (int i = 0; i < 48; i++) {
		vec3 p = o + d * (t0 + (float(i) + 0.5) * ds);
		acc += emitted(p, length(p) - R) * ds;
	}
	return acc;
}

// Under a haze too thick for the table (Titan's), whose light is the direct beam's at each point and so dies with
// it: the diffuse light that has worked its way down, near isotropic. Eddington's two-stream transmission of
// the column above the eye (Meador & Weaver 1980), absorption from the aerosol's albedo; radiance per unit
// solar irradiance. Nothing below a zenith depth of 2, where the table carries the sky (Earth's is 0.1–0.3).
vec3 deep_haze(float h, vec3 s) {
	float mu0 = max(s.y, 0.0);
	if (mu0 <= 0.0) return vec3(0.0);
	float em = exp(-h / uHM);
	vec3 tau_r = uBetaR * uHR * exp(-h / uHR);
	vec3 tau_m = uBetaM * uHM * em;
	vec3 tau = tau_r + uBetaMExt * uHM * em;
	float w = smoothstep(2.0, 4.0, dot(tau, vec3(0.3333)));
	if (w <= 0.0) return vec3(0.0);
	vec3 tau_s = tau_r + tau_m;
	vec3 omega = tau_s / max(tau, vec3(1e-9));
	vec3 g = tau_m * uMieG / max(tau_s, vec3(1e-9));
	vec3 k = sqrt(3.0 * (vec3(1.0) - omega) * (vec3(1.0) - omega * g));
	vec3 t = (0.5 + 0.75 * mu0) / (vec3(1.0) + 0.75 * (vec3(1.0) - g) * tau_s) * exp(-k * tau);
	return w * mu0 * t / PI;
}

vec4 physical_sky(vec3 d, vec3 s) {
	float R = uRadius;
	float top = R + uTop;
	float h = uEye;
	float o_y = R + h;
	float o2 = o_y * o_y;
	float R2 = R * R;
	float top2 = top * top;
	float b = o_y * d.y;
	float dT = b * b - (o2 - top2);
	if (dT <= 0.0) return vec4(0.0);
	float sT = sqrt(dT);
	float t0 = max(-b - sT, 0.0);
	float t1 = -b + sT;
	if (t1 <= t0) return vec4(0.0);
	float dG = b * b - (o2 - R2);
	bool hit_ground = false;
	if (dG > 0.0) {
		float tg = -b - sqrt(dG);
		if (tg > 0.0) {
			t1 = min(t1, tg);
			hit_ground = true;
		}
	}
	float mu = dot(d, s);
	float pr = 3.0 / (16.0 * PI) * (1.0 + mu * mu);
	vec3 g = uMieG;
	vec3 dm = max(1.0 + g * g - 2.0 * g * mu, vec3(1e-4));
	vec3 pm = (1.0 - g * g) / (4.0 * PI * dm * sqrt(dm));
	float invHR = 1.0 / uHR;
	float invHM = 1.0 / uHM;
	float invTop = 1.0 / uTop;
	float ms_scale = (uMSN - 1.0) / uMSN;
	float ms_bias = 0.5 / uMSN;
	float os = o_y * s.y;
	float two_b = 2.0 * b;
	vec3 tau_v = vec3(0.0);
	vec3 L = vec3(0.0);
	float span = t1 - t0;
	float prev = 0.0;
	for (int i = 1; i <= 16; i++) {
		float u = float(i) * (1.0 / 16.0);
		float f = u * u;
		float tm = t0 + span * 0.5 * (f + prev);
		float ds = span * (f - prev);
		prev = f;
		float rp2 = o2 + tm * (two_b + tm);
		float rp = sqrt(rp2);
		vec3 dn = dens_inv(rp - R, invHR, invHM);
		vec3 step_tau = (uBetaR * dn.x + uBetaMExt * dn.y + uBetaO * dn.z) * ds;
		vec3 tr_v = exp(-(tau_v + 0.5 * step_tau));
		float ps = os + tm * mu;
		bool shadowed;
		vec3 sd = sun_depth_fast(rp2, ps, R, R2, top2, invHR, invHM, shadowed);
		vec2 uv = vec2(clamp(ps / rp * 0.5 + 0.5, 0.0, 1.0), sqrt(clamp((rp - R) * invTop, 0.0, 1.0)));
		vec3 ms = textureLod(uMS, uv * ms_scale + ms_bias, 0.0).rgb;
		vec3 scat_r = uBetaR * dn.x;
		vec3 scat_m = uBetaM * dn.y;
		vec3 once = vec3(1.0);
		if (uEclipse > 0.5) {
			once = sun_left(d * tm, s);
			ms *= air_left(d * tm, s);
		}
		vec3 step_L = tr_v * (scat_r + scat_m) * ms;
		if (!shadowed) {
			step_L += (tr_v * exp(-sd)) * (scat_r * pr + scat_m * pm) * once;
		}
		L += step_L * ds;
		tau_v += step_tau;
	}
	vec3 tv_end = exp(-tau_v);
	if (uNLC > 0.0) L += noctilucent(vec3(0.0, o_y, 0.0), d, s) * tv_end;
	L += deep_haze(h, s) * (vec3(1.0) - tv_end);
	L *= uSkyFlux * uSkyExposure;
	if (uEmitGain > 0.0) {
		vec3 night = emission(d);
		if (uZodiac > 0.5 && !hit_ground) night += zodiacal(d, s);
		L += seen_dark(night * tv_end) * uEmitGain;
	}
	return vec4(L * uGain, 1.0 - exp(-dot(tau_v, vec3(0.333))));
}

vec4 physical_sky_lut(vec3 d, vec3 s) {
	float R = uRadius;
	float h = uEye;
	float o_y = R + h;
	float b = o_y * d.y;
	float dT = b * b - (h - uTop) * (2.0 * R + h + uTop);
	if (dT <= 0.0) return vec4(0.0);
	float sT = sqrt(dT);
	float t0 = h > uTop ? max(-b - sT, 0.0) : 0.0;
	if (-b + sT <= t0) return vec4(0.0);

	float el_hor = uSkyLutRange.x;
	float el_max = uSkyLutRange.y;
	float lut_w = uSkyLutRange.z;
	float lut_h = uSkyLutRange.w;
	float half_h = 0.5 * lut_h;
	float el = asin(clamp(d.y, -1.0, 1.0));
	bool hit_ground = el < el_hor;
	float py;
	if (hit_ground) {
		float t = sqrt(clamp((el_hor - el) / max(el_hor + 1.57079632679, 1e-6), 0.0, 1.0));
		py = (half_h - 1.0) * (1.0 - t);
	} else {
		float t = sqrt(clamp((el - el_hor) / max(el_max - el_hor, 1e-6), 0.0, 1.0));
		py = half_h + (half_h - 1.0) * t;
	}
	float len_dxz = length(d.xz);
	float len_sxz = length(s.xz);
	float cos_az = (len_dxz > 1e-6 && len_sxz > 1e-6)
		? clamp(dot(d.xz, s.xz) / (len_dxz * len_sxz), -1.0, 1.0)
		: 1.0;
	float turn = acos(cos_az) * (1.0 / PI);
	// A shadow's sky has no mirror line through the Sun, so its table goes all the way round.
	if (uEclipse > 0.5) turn = 0.5 + 0.5 * turn * (d.z * s.x - d.x * s.z < 0.0 ? -1.0 : 1.0);
	vec2 uv = vec2((0.5 + turn * (lut_w - 1.0)) / lut_w, (py + 0.5) / lut_h);

	vec4 s0 = textureLod(uSkyLut0, uv, 0.0);
	vec3 i_m = textureLod(uSkyLut1, uv, 0.0).rgb * (1.0 / 4096.0);
	float mu = dot(d, s);
	vec3 g = uMieG;
	vec3 dm = max(1.0 + g * g - 2.0 * g * mu, vec3(1e-4));
	vec3 pm = (1.0 - g * g) / (4.0 * PI * dm * sqrt(dm));
	vec3 L = s0.rgb * (1.0 / 4096.0) + i_m * pm;
	if (uNLC > 0.0 || uEmitGain > 0.0) {
		vec3 tv_end = textureLod(uSkyLutTv, vec2(0.5, uv.y), 0.0).rgb;
		if (uNLC > 0.0) L += noctilucent(vec3(0.0, o_y, 0.0), d, s) * tv_end;
		L *= uSkyFlux * uSkyExposure;
		if (uEmitGain > 0.0) {
			vec3 night = emission(d);
			if (uZodiac > 0.5 && !hit_ground) night += zodiacal(d, s);
			L += seen_dark(night * tv_end) * uEmitGain;
		}
	} else {
		L *= uSkyFlux * uSkyExposure;
	}
	return vec4(L * uGain, s0.a);
}

void vertex() {
	vDir = VERTEX;
}

void fragment() {
	if (uHasAir < 0.5) discard;
	vec3 d = normalize(vDir);
	if (uPhysical > 0.5) {
		vec3 s = normalize(uSunDir);
		vec4 ps = uSkyLut > 0.5 ? physical_sky_lut(d, s) : physical_sky(d, s);
		// Coverage follows radiance (a sky brighter than ~0.15 hides the stars), but the
		// light itself adds: blend_mix multiplies ALBEDO by ALPHA, so divide it back out
		// and a faint twilight still glows over the stars it barely dims.
		float a = clamp(max(ps.r, max(ps.g, ps.b)) * 6.0, 0.02, 1.0);
		// And never less than the air's own extinction: a star behind τ is dimmed by e^−τ however dim the
		// sky in front of it is (Titan's haze hides them by day and night).
		a = max(a, ps.a);
		if (uMoonR > 0.0) {
			// A chord: a cosine this close to 1 has no precision left.
			float chord = length(d - uMoonDir);
			float w = fwidth(chord);
			a = mix(max(ps.a, 0.001), a, smoothstep(uMoonR - w, uMoonR + w, chord));
		}
		a = min(a, uCoverMax);
		ALBEDO = ps.rgb / a;
		ALPHA = a;
	} else {
	// Saturating column depth (uThick is the zenith depth from sea level; the 0.917
	// keeps the pad sky calibrated).
	float tau = uThick * 0.917 * column(d);
	float scatter = 1.0 - exp(-tau);

	float cosT = dot(d, uSunDir);
	// Rayleigh phase, and a forward Mie lobe for the glare around the sun.
	float ray = 0.75 * (1.0 + cosT * cosT);
	float mie = pow(max(cosT, 0.0), 220.0);

	float sun = clamp(uSunDir.y * 2.0 + 0.25, 0.0, 1.0);
	vec3 col = uTint * ray * scatter * sun;
	col = mix(col, uHaze * scatter * sun, clamp(scatter * 1.3 - 0.25, 0.0, 1.0));
	col += vec3(1.0, 0.82, 0.60) * mie * scatter * sun * 0.16;
	// At sunrise/sunset the path through the atmosphere reddens what is left.
	col *= mix(vec3(1.0, 0.45, 0.22), vec3(1.0), clamp(uSunDir.y * 3.0 + 0.35, 0.0, 1.0));

	// Clouds are not drawn here either: shaders/flight/clouds.gdshader marches
	// them as a volume, from above as well as below.

	// The sun's disc is sun_disc.gdshader; the Mie lobe is the sky's share.
	float a = clamp(scatter * 3.2, 0.0, 1.0) * sun;
	// 0.85: the horizon term already reaches (0.56, 0.71, 0.91), and more flattens into
	// white on the tone curve's shoulder.
	ALBEDO = col * 0.85;
	ALPHA = a;
	}
}

shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

// M87* from any distance, lengths in GM/c². Near the hole every pixel's ray is integrated
// through Kerr's spacetime in Mino time and collects light where it crosses the equator: the
// emission, flow and weights of sim/events/vlbi/m87_image.gd. The jet and the galaxy's stars
// round it are drawn along straight rays and are illustrative. docs/physics/vlbi.md.

#include "res://shaders/common/temp_pass.gdshaderinc"

uniform vec3 cam;                   // the camera from the hole
uniform mat3 hole;                  // columns: the hole's axes, z its spin, x towards Earth's side
uniform float spin = 0.9375;
uniform float peak = 3.8;
uniform float wide = 0.34;
uniform float kepler = 0.5;
uniform float later = 0.6666667;
uniform vec2 patch_cs = vec2(0.0);  // strength × (cos, sin) of its azimuth
uniform float band = 0.0;           // 0: 1.3 mm in false colour, 1: visible light
uniform float scale_on = 0.0;       // the Solar System's sizes
uniform float churn = 0.35;         // streaks in the gas (illustrative)
uniform float turn = 0.0;           // GM/c³ since the start
uniform float beam_on = 0.0;        // the same source through the telescopes' 20 µas beam
uniform sampler2D beam_map : filter_linear, repeat_disable;
uniform float beam_span = 33.5;     // the map's width

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// 1 + z of light leaving the flow at r, inverted: KerrRay.flow and redshift.
float redshift(float r, float lam, float kr) {
	float a = spin;
	float z1 = 1.0 + pow(1.0 - a * a, 1.0 / 3.0) * (pow(1.0 + a, 1.0 / 3.0) + pow(1.0 - a, 1.0 / 3.0));
	float z2 = sqrt(3.0 * a * a + z1 * z1);
	float ri = 3.0 + z2 - sqrt((3.0 - z1) * (3.0 + z1 + 2.0 * z2));
	float d = r * r - 2.0 * r + a * a;
	float ok = 1.0 / (pow(r, 1.5) + a);
	float uk = 0.0;
	if (r < ri) {
		float l = (ri * ri - 2.0 * a * sqrt(ri) + a * a) / (pow(ri, 1.5) - 2.0 * sqrt(ri) + a);
		float h = (2.0 * r - a * l) / d;
		ok = (l + a * h) / (r * r + 2.0 * r * (1.0 + h));
		uk = -sqrt(2.0 / (3.0 * ri)) * pow(ri / r - 1.0, 1.5);
	}
	float big = (r * r + a * a) * (r * r + a * a) - a * a * d;
	float off = 2.0 * a * r / big;
	float om = off + kepler * (ok - off);
	float uff = -sqrt(2.0 * r * (r * r + a * a)) / (r * r);
	float ur = uff + kepler * (uk - uff);
	float k0 = (1.0 - 2.0 / r) + 4.0 * a / r * om - big / (r * r) * om * om;
	if (k0 <= 0.0) return 0.0;
	float ut = sqrt((1.0 + r * r / d * ur * ur) / k0);
	return 1.0 / max(ut * (1.0 - lam * om) - kr * ur, 1e-6);
}

// The papers' colours, black through red and orange to white.
vec3 ramp(float t) {
	vec3 c = clamp(vec3(2.0 * t, 2.0 * t - 0.5, 2.0 * t - 1.0), 0.0, 1.0);
	return c * c * (1.0 + max(t - 1.0, 0.0));
}

// Light from the equator along the ray from `p` going `d`; w: 1 when the hole swallows it.
vec4 trace(vec3 p, vec3 d, float jitter) {
	float a = spin;
	float r = length(p);
	float c = p.z / r;
	float s = sqrt(max(1.0 - c * c, 1e-8));
	vec3 er = p / r;
	vec3 ep = vec3(-p.y, p.x, 0.0) / max(length(p.xy), 1e-6);
	vec3 et = cross(ep, er);
	float sg = r * r + a * a * c * c;
	float dl = r * r - 2.0 * r + a * a;
	float big = (r * r + a * a) * (r * r + a * a) - a * a * dl * s * s;
	// The photon's constants from its direction for an observer the hole's turning carries round.
	float pp = -dot(d, ep) * sqrt(big / sg) * s;
	float e = sqrt(sg * dl / big) + 2.0 * a * r / big * pp;
	float lam = pp / e;
	float pt = -sqrt(sg) * dot(d, et) / e;
	float eta = pt * pt + c * c * (lam * lam / (s * s) - a * a);
	float k = eta + (lam - a) * (lam - a);
	float u2 = a * a - lam * lam - eta;
	float u = 1.0 / r;
	float du = sqrt(max(1.0 + u * u * (u2 + u * (2.0 * k - u * a * a * eta)), 0.0)) * (dot(d, er) < 0.0 ? 1.0 : -1.0);
	float dc = s * pt;
	float ph = atan(p.y, p.x);
	float rh = 1.0 + sqrt(1.0 - a * a);
	float h = 0.06 / max(sqrt(max(eta, 0.0) + lam * lam), 3.5);
	float light = 0.0;
	float hot = 0.0;
	float weight = 1.0;
	float u0 = u;
	for (int i = 0; i < 190; i++) {
		float au = u * (u2 + u * (3.0 * k - 2.0 * a * a * eta * u));
		float ac = c * (u2 - 2.0 * a * a * c * c);
		float nu = u + h * du + 0.5 * h * h * au;
		float nc = c + h * dc + 0.5 * h * h * ac;
		float bu = nu * (u2 + nu * (3.0 * k - 2.0 * a * a * eta * nu));
		float bc = nc * (u2 - 2.0 * a * a * nc * nc);
		du += 0.5 * h * (au + bu);
		dc += 0.5 * h * (ac + bc);
		float mu = clamp(0.5 * (u + nu), 0.0, 0.98 / rh);
		float mc = 0.5 * (c + nc);
		float dph = -h * (a * (1.0 + (a * a - a * lam) * mu * mu) / (1.0 - 2.0 * mu + a * a * mu * mu) - a + lam / max(1.0 - mc * mc, 1e-4));
		if (c * nc < 0.0) {
			float x = c / (c - nc);
			float uc = mix(u, nu, x);
			float rc = 1.0 / max(uc, 1e-6);
			if (uc > 0.0 && rc > rh * 1.01) {
				float q = log(rc / peak) / wide;
				float em = exp(-0.5 * q * q);
				if (em > 1e-5) {
					float dr = rc * rc - 2.0 * rc + a * a;
					float w = rc * rc + a * a - a * lam;
					float kr = (du > 0.0 ? 1.0 : -1.0) * sqrt(max(w * w - dr * k, 0.0)) / dr;
					float g = redshift(rc, lam, kr);
					float az = ph + dph * x;
					em *= 1.0 + patch_cs.x * cos(az) + patch_cs.y * sin(az);
					// Trailing streaks, carried round with the gas.
					float om = 0.6 / (pow(rc, 1.5) + a);
					float sp = az - om * turn + 2.2 * log(rc);
					vec2 on = vec2(cos(sp), sin(sp));
					em *= 1.0 + churn * (2.0 * noise(on * 3.0 + rc * vec2(3.1, 1.7)) - 1.0) + 0.6 * churn * (2.0 * noise(on * 8.0 + rc * vec2(9.0, 5.0)) - 1.0);
					light += weight * em * g * g * g;
					hot += weight * em * g * g * g * g;
				}
				weight = later;
			}
		}
		u = nu;
		c = nc;
		ph += dph;
		if (u > 0.97 / rh) return vec4(light, hot, 0.0, 1.0);
		if (u < 0.6 * u0 || u < 1e-4) break;
	}
	return vec4(light, hot, 0.0, 0.0);
}

float jet_width(float z) {
	return z < 4e5 ? 1.7 * pow(z, 0.58) : 1.7 * pow(4e5, 0.58) * z / 4e5;
}

// The jet's brightness along a straight ray, edges brightest. Its width goes as distance to
// the power 0.58 out to about 4e5, then in proportion.
float jet(vec3 p, vec3 d, float jitter) {
	// Samples gather where the ray passes the axis closest, over a few of the widths there.
	float dd = max(dot(d.xy, d.xy), 1e-4);
	float ta = -dot(p.xy, d.xy) / dd;
	float s0 = 0.3 * jet_width(max(abs(p.z + d.z * ta), 4.0)) / sqrt(dd);
	const int N = 72;
	float x0 = max(-4.6, asinh(-ta / s0));
	float dx = (4.6 - x0) / float(N);
	if (dx <= 0.0) return 0.0;
	float sum = 0.0;
	for (int i = 0; i < N; i++) {
		float x = x0 + (float(i) + jitter) * dx;
		vec3 q = p + d * (ta + s0 * sinh(x));
		float z = abs(q.z);
		if (z < 3.0) continue;
		float w = jet_width(z);
		float rr = length(q.xy) / w;
		if (rr > 2.0) continue;
		float sheath = exp(-pow((rr - 0.85) / 0.22, 2.0)) + 0.22 * exp(-rr * rr * 3.0);
		float lz = log(z);
		float az = atan(q.y, q.x);
		float lump = 0.45 + 1.1 * noise(vec2(lz * 3.0, 2.0 * cos(az - 1.3 * lz) + 7.0)) * noise(vec2(lz * 9.0 + 4.0, 3.0 * sin(az - 1.3 * lz)));
		// Moving at us on one side of the hole and away on the other.
		float beam = q.z < 0.0 ? 1.0 : 0.05;
		float fade = smoothstep(3.0, 14.0, z) * exp(-pow(z / 6e6, 2.0)) * pow(z / 10.0, -0.12);
		sum += sheath * lump * beam * fade / w * dx * s0 * cosh(x);
	}
	return sum;
}

// Light of a cluster of stars with a flat core (King's profile) in front of and behind p.
float stars_glow(vec3 p, vec3 d, float core) {
	float tc = -dot(p, d);
	float b2 = 1.0 + dot(p + d * tc, p + d * tc) / (core * core);
	float t = -tc / core;
	return (1.0 - t / sqrt(b2 + t * t)) / b2;
}

// Stars all round, a few in each cell of a grid on the direction's cube (illustrative).
vec3 star_field(vec3 d) {
	vec3 a = abs(d);
	vec2 q = a.x > a.y && a.x > a.z ? d.yz / a.x : (a.y > a.z ? d.xz / a.y : d.xy / a.z);
	float face = a.x > a.y && a.x > a.z ? sign(d.x) : (a.y > a.z ? 3.0 * sign(d.y) : 7.0 * sign(d.z));
	vec3 sum = vec3(0.0);
	for (int l = 0; l < 3; l++) {
		float n = 26.0 * pow(2.1, float(l));
		vec2 g = q * n;
		vec2 id = floor(g) + face * 131.0 + float(l) * 977.0;
		vec2 at = vec2(hash(id), hash(id + 17.3)) * 0.8 + 0.1;
		float m = hash(id + 41.7);
		vec2 fw = max(fwidth(g), vec2(1e-5));
		vec2 o = (fract(g) - at) / fw;
		if (max(fw.x, fw.y) > 0.4) continue;
		float hot = hash(id + 73.1);
		sum += exp(-dot(o, o) * 0.7) * pow(m, 26.0) * 2.4 * mix(vec3(1.0, 0.62, 0.36), vec3(0.85, 0.9, 1.0), hot * hot);
	}
	return sum;
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.5, 1.0);
}

void fragment() {
	if (is_temp_pass(CAMERA_VISIBLE_LAYERS)) discard;
	vec2 ndc = vec2(2.0 * SCREEN_UV.x - 1.0, 1.0 - 2.0 * SCREEN_UV.y);
	vec3 v = vec3(ndc.x / PROJECTION_MATRIX[0][0], ndc.y / abs(PROJECTION_MATRIX[1][1]), -1.0);
	vec3 dw = normalize(mat3(INV_VIEW_MATRIX) * v);
	vec3 p = transpose(hole) * cam;
	vec3 d = normalize(transpose(hole) * dw);
	float jitter = hash(FRAGCOORD.xy);
	float tc = -dot(p, d);
	float b = length(p + d * tc);
	vec3 col = vec3(0.0);
	const float NEAR = 400.0;
	bool gone = false;
	if (b < 60.0 && tc > 0.0 || length(p) < NEAR) {
		vec3 q = p;
		float r = length(p);
		if (r > NEAR) q = p + d * (tc - sqrt(NEAR * NEAR - b * b));
		vec4 t = trace(q, d, jitter);
		gone = t.w > 0.5;
		float show = t.x;
		if (band < 0.5) col += ramp(0.85 * pow(show, 0.8)) * 1.7;
		else col += pow(show, 1.2) * 1.1 * mix(vec3(1.0, 0.42, 0.14), vec3(0.62, 0.78, 1.0), smoothstep(0.55, 1.45, t.y / max(t.x, 1e-5)));
	}
	if (!gone) {
		float j = jet(p, d, jitter);
		// Close in the gas outshines it; far out it is what there is to see.
		float up = mix(0.004, 0.42, smoothstep(1.5, 4.0, log(length(p)) / log(10.0)));
		col += (band < 0.5 ? ramp(min(j * up, 0.8)) : j * up * vec3(0.55, 0.72, 1.0));
		if (band > 0.5) col += vec3(1.0, 0.8, 0.56) * mix(0.012, 0.2, smoothstep(5.0, 7.3, log(length(p)) / log(10.0))) * stars_glow(p, d, 1.8e6) + star_field(d) * mix(1.0, 0.3, smoothstep(6.0, 7.3, log(length(p)) / log(10.0)));
	}
	if (beam_on > 0.5) {
		// Laid out as on Earth's sky: x runs west, y north.
		vec3 at = cam + dw * tc;
		vec2 uv = vec2(0.5 + at.x / beam_span, 0.5 - at.y / beam_span);
		col = ramp(0.92 * textureLod(beam_map, uv, 0.0).r) * 1.2;
	}
	if (scale_on > 0.5) {
		// Orbits laid face on at the hole's distance: Neptune, Pluto, and Voyager 1 in 2017.
		float fw = fwidth(b);
		for (int i = 0; i < 3; i++) {
			float rr = i == 0 ? 0.469 : (i == 1 ? 0.615 : 2.15);
			float line = 1.0 - smoothstep(0.7 * fw, 1.7 * fw, abs(b - rr));
			col = mix(col, i == 2 ? vec3(1.0, 0.72, 0.35) : vec3(0.5, 0.75, 1.0), line * 0.9);
		}
	}
	ALBEDO = col;
	ALPHA = 1.0;
}

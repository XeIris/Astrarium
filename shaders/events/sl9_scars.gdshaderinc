// Comet Shoemaker–Levy 9's debris on Jupiter: Sl9Scars.site_tau()'s formula on the GPU (no check
// compares the two, so change both together), and the light a fireball throws on the clouds
// round it. `p` is the unit sphere's point, y the pole.
// Needs terrain_noise.gdshaderinc. docs/physics/sl9.md#the-scars.

uniform int uScarN = 0;
uniform vec4 uScar[80];              // four a site: Sl9Scars.pack
uniform float uScarBelt = 0.0;
uniform float uScarQ = 0.935136;     // polar over equatorial radius
uniform vec4 uFlash = vec4(0.0);     // the light's place in the sphere's own axes, and its size
uniform vec3 uFlashCol = vec3(0.0);

const float SL9_KM = 69300.0;
const vec2 SL9_AXIS = vec2(0.573576, -0.819152);   // 145°, north through east

float sl9_site(int i, float x, float y) {
	vec4 a = uScar[i], b = uScar[i + 1], c = uScar[i + 2], d = uScar[i + 3];
	float xs = (x - d.y * y) / d.x;
	float r = sqrt(xs * xs + y * y);
	float q = r / b.y;
	float s = q < 3.0 ? b.z * exp(-0.693 * q * q * q) : 0.0;
	float u = xs * SL9_AXIS.x + y * SL9_AXIS.y;
	float v = xs * SL9_AXIS.y - y * SL9_AXIS.x;
	float inn = b.x;
	if (d.z > 0.0 && u > 0.0 && u < inn * 1.1) {
		float w = v / (0.32 * b.y);
		s += d.z * exp(-0.5 * w * w) * sstep(0.0, b.y, u) * (1.0 - sstep(b.y, inn * 1.1, u));
	}
	if (b.w > 0.0 && r > inn * 0.88) {
		float phi = atan(v, u);
		float ray = 0.82 + 0.18 * sin(9.0 * phi + d.w) * sin(23.0 * phi - 2.0 * d.w);
		s += b.w * sstep(-0.35, 0.5, u / r) * sstep(inn * 0.88, inn * 1.12, r) * (1.0 - sstep(inn + (a.w - inn) * 0.3, a.w, r)) * ray;
	}
	float rr = sqrt(x * x + y * y);
	if (c.y > 0.0) { float g = (rr - c.x) / 170.0; s += c.y * exp(-0.5 * g * g); }
	if (c.w > 0.0) { float g = (rr - c.z) / 170.0; s += c.w * exp(-0.5 * g * g); }
	return s;
}

// Optical depth at 890 nm over the point `p`.
float sl9_tau(vec3 p) {
	float lat = atan(uScarQ * p.y, length(p.xz));
	float lon = atan(-p.z, p.x);
	float s = 0.0;
	if (uScarBelt > 0.0) {
		float b = (lat + 0.768) / 0.095;
		s = uScarBelt * exp(-0.5 * b * b);
	}
	for (int i = 0; i < uScarN; i++) {
		vec4 a = uScar[i * 4];
		float dlat = lat - a.y;
		float dlon = mod(lon - a.x + 9.42477796, 6.28318531) - 3.14159265;
		float x = dlon * SL9_KM * cos(lat - dlat * 0.5);
		float y = dlat * SL9_KM;
		float far = max(a.w, 6500.0) * 1.05 * uScar[i * 4 + 3].x;
		if (abs(y) > far || abs(x) > far * 1.5) continue;
		s += sl9_site(i * 4, x, y);
	}
	return s;
}

// The clouds' colour under the debris: darker toward the blue, with wisps finer than the
// published sizes say anything about (illustrative, mean one, gone below a pixel).
vec3 sl9_darken(vec3 col, vec3 p) {
	if (uScarN == 0 && uScarBelt <= 0.0) return col;
	float tau = sl9_tau(p);
	if (tau <= 0.002) return col;
	float fw = length(fwidth(p));
	float k = 1.0 - sstep(0.002, 0.012, fw);
	if (k > 0.0) tau *= 1.0 + k * 1.1 * (fbm(p * vec3(150.0, 210.0, 150.0), 4) - 0.5);
	vec3 t = exp(-tau * vec3(0.95, 1.05, 1.25));
	return col * t + vec3(0.034, 0.024, 0.016) * (1.0 - t);
}

vec3 sl9_flash(vec3 p) {
	if (uFlash.w <= 0.0) return vec3(0.0);
	vec3 d = uFlash.xyz - p;
	float r2 = dot(d, d) + uFlash.w * uFlash.w;
	return uFlashCol * max(dot(p, d), 0.0) / (r2 * sqrt(r2)) * uFlash.w * uFlash.w;
}

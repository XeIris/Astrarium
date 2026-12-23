// THE SUN WITH THE MOON IN FRONT OF IT, in the flight pass in place of sun_disc.gdshader's disc (which
// keeps the glare). From the bright end down: the photosphere with its limb darkening, the chromosphere's
// pink rim, prominences and the corona, all cut by the Moon's measured edge (lunar_limb.gd), so the
// last light comes through its valleys: Baily's beads. The corona's fall with distance is Baumbach's
// (1937) and its flattening follows the sunspot cycle; its streamers and the prominences are drawn,
// not observed. docs/physics/eclipses.md#the-corona.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled;

const int STREAMERS = 14;
const int PROMINENCES = 6;
const float THREAD_MEAN = 0.413;      // of threads()' lines, over the noise's distribution
uniform float uExtent = 0.065;        // the quad's half-size, rad
uniform float uRs = 0.0046;           // the Sun's angular radius, rad
uniform vec3 uSun = vec3(0.0, 1.0, 0.0);
uniform vec3 uNorth = vec3(0.0, 0.0, 1.0);  // celestial north and east on the sky there
uniform vec3 uEast = vec3(1.0, 0.0, 0.0);
uniform vec3 uThrough = vec3(1.0);    // the air's transmission along the line
uniform float uDisc = 2400.0;         // the disc's centre as drawn
uniform float uTrue = 1.0e5;          // the same on the sky's own scale, under its exposure
uniform vec3 uDarkA = vec3(0.33, 0.43, 0.63);
uniform vec3 uDarkB = vec3(0.33, 0.30, 0.18);
uniform vec2 uMoon = vec2(5.0, 0.0);  // the Moon's centre, east and north, Sun radii
uniform float uK = 1.0;               // its mean radius
uniform sampler2D uEdge : filter_linear, repeat_enable;
uniform float uPole = 0.0;            // position angle of the Sun's north pole
uniform float uQuiet = 0.5;           // 0 at sunspot maximum, 1 at minimum
uniform float uSeed = 1.0;
uniform vec4 uStreamer[STREAMERS];    // angle from the Sun's north through east, half-width, strength, lean
uniform vec4 uProminence[PROMINENCES];// the same angle, half-width, height, kind (0 none, 1 hedge, 2 arch)

varying vec3 vRay;

void vertex() {
	// On axes of the sky, whatever way the camera is turned.
	vec3 c = uSun * 3.0e6;
	vec3 p = c + (uEast * VERTEX.x + uNorth * VERTEX.y) * 2.0 * 3.0e6 * uExtent;
	vRay = p;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(p, 1.0));
}

float hash1(float n) { return fract(sin(n * 91.3458 + uSeed * 7.13) * 47453.5453); }
float noise2(vec2 x) {
	vec2 i = floor(x), f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	float n = i.x + i.y * 57.0;
	return mix(mix(hash1(n), hash1(n + 1.0), f.x), mix(hash1(n + 57.0), hash1(n + 58.0), f.x), f.y);
}
float turn(float a) { return a - TAU * floor(a / TAU + 0.5); }

// How much of a pattern shows when a pixel covers `foot` of its cells. What is lost goes to the pattern's mean.
float shows(float foot) { return 1.0 - smoothstep(0.3, 0.9, foot); }

// Rays: fine across and long outwards, and the same after a whole turn. A pixel covers `da` of the angle.
float rays(float a, float r, float n, float da) {
	float x = a / TAU * n;
	float f = fract(x);
	float i = floor(x);
	float y = log(r) * 1.6;
	float w = f * f * (3.0 - 2.0 * f);
	float p = noise2(vec2(mod(i, n) * 3.7, y)), q = noise2(vec2(mod(i + 1.0, n) * 3.7, y));
	return mix(0.5, mix(p, q, w), shows(da / TAU * n));
}

// Surface brightness of the corona over the disc's centre at `r` Sun radii, position angle `a`.
float corona(float r, float a, float da) {
	float lat = asin(clamp(cos(a - uPole), -1.0, 1.0));
	float out_ = smoothstep(1.0, 2.0, r);
	// Ludendorff's flattening, about 0.04 at maximum and 0.3 at minimum, two radii out.
	float flat_ = mix(0.04, 0.30, uQuiet) * out_;
	float s = r * (1.0 + flat_ * sin(lat) * sin(lat) / (1.0 - flat_));
	float k = 1.425 * pow(s, -7.0) + 2.565 * pow(s, -17.0);
	float f = 0.0532 * pow(s, -2.5);
	// Helmets: broad at the Sun, drawn out to stalks by two or three radii.
	float pull = 0.0;
	for (int i = 0; i < STREAMERS; i++) {
		vec4 h = uStreamer[i];
		if (h.z <= 0.0) continue;
		float w = h.y * (0.28 + 0.72 * exp(-1.5 * (r - 1.0)));
		float d = turn(a - uPole - h.x - h.w * (r - 1.0) * 0.12) / w;
		pull += h.z * exp(-d * d);
	}
	float fine = 0.55 * rays(a, r, 90.0, da) + 0.45 * rays(a + 0.1, r, 260.0, da);
	// Plumes stand over the poles of a quiet Sun.
	float cap = uQuiet * smoothstep(1.0, 1.35, abs(lat));
	fine = mix(fine, 1.5 * pow(rays(a, 1.0, 150.0, da), 2.0), cap);
	float open_ = mix(1.0, 0.30 + 1.15 * pull, smoothstep(1.0, 1.7, r));
	// The K corona fades more slowly along a streamer than between them.
	k *= open_ * (0.72 + 0.56 * fine) * (1.0 + 1.6 * pull * smoothstep(1.6, 3.5, r));
	return (k + f * (0.92 + 0.16 * fine)) * 1.0e-6;
}

// Threads of cool gas along the field: noise pulled out along `along`, sharp across. A pixel covers `foot` of `p`.
float threads(vec2 p, float k, vec2 foot) {
	float w = mix(0.5, noise2(p * vec2(1.6, 1.1) + 11.0), shows(max(foot.x * 1.6, foot.y * 1.1)));
	vec2 q = p + 0.55 * vec2(noise2(p * 2.3 + 3.0), noise2(p * 2.3 + 17.0));
	float line = pow(1.0 - abs(2.0 * noise2(q * vec2(k, k * 0.32)) - 1.0), 2.5);
	return w * 0.35 + 0.65 * mix(THREAD_MEAN, line, shows(max(foot.x * k, foot.y * k * 0.32)));
}

// Prominences over the limb, as a share of the disc's centre in Hα seen with white light's eye.
float prominence(float r, float a, float px) {
	float out_ = 0.0;
	float h = r - 1.0;
	for (int i = 0; i < PROMINENCES; i++) {
		vec4 p = uProminence[i];
		if (p.w < 0.5) continue;
		float x = turn(a - uPole - p.x) / p.y;
		if (abs(x) > 1.6 || h > p.z * 1.7) continue;
		float y = h / p.z;
		vec2 foot = px / vec2(p.z, r * p.y);    // of y and x
		float n = float(i) * 7.3;
		float body;
		if (p.w < 1.5) {
			// A hedge: trunks of unequal height under a ragged crown.
			float top = (1.0 - x * x) * (0.35 + 1.1 * noise2(vec2(x * 3.5 + n, 1.7)));
			body = smoothstep(top, top * 0.35, y) * smoothstep(1.05, 0.7, abs(x)) * threads(vec2(y * 2.0 + n, x * 3.0), 6.0, foot * vec2(2.0, 3.0));
		} else {
			// An arch leaning over, one leg stout and one thin, with gas raining from its crown.
			float lean = x - 0.35 * y;
			float ring = length(vec2(lean * 0.92, y * 0.9)) + 0.16 * (noise2(vec2(x * 2.5, y * 2.5) + n) - 0.5);
			float wide = mix(0.10, 0.24, smoothstep(-0.8, 0.9, lean));
			float arch = exp(-pow((ring - 0.78) / wide, 2.0));
			float rain = 0.35 * smoothstep(0.85, 0.3, abs(lean)) * smoothstep(0.95, 0.55, ring);
			float along = atan(lean, y);
			// Along the arch and across it, a pixel's width whichever way it lies.
			float f = max(foot.x, foot.y);
			body = arch * threads(vec2(along * 2.2 + n, ring * 5.0), 5.0, f * vec2(2.2 / max(ring, 0.3), 5.0))
				+ rain * pow(threads(vec2(y * 1.5 + n, x * 5.0), 5.0, foot * vec2(1.5, 5.0)), 2.0);
		}
		out_ += body;
	}
	return out_ * 1.4e-5;
}

void fragment() {
	vec3 d = normalize(vRay);
	vec2 p = vec2(dot(d, uEast), dot(d, uNorth)) / uRs;
	float r = length(p);
	float px = max(length(vec2(dFdx(r), dFdy(r))), 1e-6);
	if (r > uExtent / uRs) discard;
	float a = atan(p.x, p.y);     // from north through east
	// The Moon, with its mountains.
	vec2 q = p - uMoon;
	float qr = length(q);
	float edge = uK * (1.0 + texture(uEdge, vec2(atan(q.x, q.y) / TAU, 0.5)).r);
	float w = 0.75 * px;
	float clear = clamp((qr - edge + w) / (2.0 * w), 0.0, 1.0);
	if (clear <= 0.0) discard;

	vec3 c = vec3(0.0);
	// How much of the pixel the bare disc fills between the two edges. The product of the edges' own
	// coverages would let light through a crescent already closed, and this light is 10⁵ corona.
	float disc = clamp((min(1.0 - r, w) + min(qr - edge, w)) / (2.0 * w), 0.0, 1.0);
	if (disc > 0.0) {
		float e = 1.0 - sqrt(max(1.0 - min(r, 1.0) * min(r, 1.0), 0.0));
		c += disc * uDisc * (1.0 - uDarkA * e - uDarkB * e * e);
	}
	if (disc < clear) {
		float o = max(r, 1.0);
		// The eye takes in the corona's range a part at a time; drawn at once, its inner part is held
		// near white. By eye. The Hα rim keeps its colour where it outshines the corona.
		float da = px / o;
		float k = corona(o, a, da);
		float m = k * uTrue;
		vec3 L = vec3(0.75 * m * pow(1.0 + m / 0.2, -0.68));
		float spic = 0.75 + 0.5 * rays(a, 1.0, 900.0, da);
		float h = 4.0e-4 * exp(-(o - 1.0) / (0.0016 * spic)) + prominence(o, a, px);
		L = mix(L, vec3(1.25, 0.13, 0.27), h / (h + k));
		c += (clear - disc) * L * smoothstep(uExtent / uRs, 0.55 * uExtent / uRs, r);
	}
	ALBEDO = c * uThrough;
	ALPHA = 0.0;
}

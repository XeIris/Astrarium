// The ground round an observatory: the DEM's mesh with its material chosen by height,
// slope and noise, from a palette per site. Its irradiance is the local sun's, as a
// vehicle's is, and its haze is the flight ground's (ground.gdshader) along the view path.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform vec3 uRockA;
uniform vec3 uRockB;
uniform vec3 uSoil;
uniform vec3 uGreen;
uniform float uGreenTop = -1.0;   // m: vegetation thins out to none here
uniform float uFields = 0.0;      // 1: hedged fields, for a farmed plain
uniform vec3 uHaze;
uniform vec3 uSunDir = vec3(0.0, 1.0, 0.0);
uniform float uDensity = 2.6e-5;
uniform float uScaleH = 8500.0;
uniform float uEye = 1.0;
uniform float uHasAir = 1.0;
uniform float uSkyI = 0.35;       // the flight ground's skylight
uniform vec3 uFillTint = vec3(1.0);// the skylight's colour, where a world's sky is not ours
uniform vec3 uNightSky = vec3(0.0); // the night sky's own glow as drawn: ground returns its albedo's share
uniform float uSnowLine = 1.0e9;  // m: a world's frost line, in its own lapse rate
uniform float uSnowPatch = 240.0; // m: how unevenly the snow's edge lies
uniform float uSnowCalm = 0.0;    // how far snow hides the ground's mottling
uniform float uContrast = 1.0;    // how far the noise mottles the ground
uniform sampler2D uTrackMap : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable; // roads and cleared pads
uniform float uTrackHalf = 0.0;   // m: what the map reaches; 0 for none
uniform vec3 uTrack;
uniform sampler2D uWoodMap : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;  // where trees stand
uniform float uWoodHalf = 0.0;
uniform vec3 uWood;
uniform float uWoodFoot = -1.0e6;  // m: no trees below, on a desert mountain
// Underfoot, out to where each thing falls below a pixel. At zero the ground is as it was.
uniform float uStones = 0.0;      // share of the ground under loose stones
uniform float uStoneSize = 0.4;   // m, the largest
uniform vec3 uStoneA;
uniform vec3 uStoneB;
uniform float uTufts = 0.0;       // share under tufts of grass
uniform vec3 uTuft;
uniform float uRipple = 0.0;      // m: height of wind-cut snow (sastrugi)
uniform vec2 uRippleDir = vec2(0.0, 1.0); // downwind, east and north
uniform float uRows = 0.0;        // 1: crops drilled in rows
uniform float uRivers = 0.0;      // 1: UV2.y is log₁₀ drainage area, and water runs where it is large

varying vec3 vPlace;     // x, height, z in the site's frame
varying vec3 vNormalL;
varying float vChannel;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float a = 0.5, s = 0.0;
	for (int i = 0; i < 4; i++) { s += a * noise(p); p = p * 2.03 + vec2(17.3, 9.1); a *= 0.5; }
	return s;
}

// One layer of loose stones, at most one to a cell: xy its top's slope, z its tone, w its cover;
// `shade` darkens the side away from the sun.
vec4 stones(vec2 p, float size, float share, vec2 sun, inout float shade) {
	vec2 i = floor(p / size), f = p / size - i;
	float h = hash(i + 3.7);
	if (h > share) return vec4(0.0);
	vec2 mid = 0.5 + 0.34 * (vec2(hash(i + 11.3), hash(i + 27.9)) - 0.5);
	float turn = 6.2832 * hash(i + 41.1);
	mat2 m = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
	float r = mix(0.12, 0.32, h / share);
	vec2 q = m * (f - mid) / r;
	q.y *= 1.35;
	// Flats knocked off a round outline.
	float a = atan(q.y, q.x);
	float d = length(q) * (1.0 + 0.13 * sin(3.0 * a + turn * 5.0) + 0.08 * sin(5.0 * a + turn));
	vec2 s = m * (f - mid + sun * 0.5 * r) / r;
	s.y *= 1.35;
	float w = 1.0 - smoothstep(0.86, 1.0, d);
	shade = max(shade, (1.0 - smoothstep(0.75, 1.15, length(s))) * (1.0 - w));
	return vec4((f - mid) / r * smoothstep(0.25, 1.0, d) * 1.1 * w, hash(i + 63.0), w);
}

float drift(vec2 q) { return fbm(vec2(q.x / 1.5, q.y / 11.0)) + 0.35 * fbm(vec2(q.x / 0.35, q.y / 2.4)); }

void vertex() {
	vPlace = vec3(UV.x, UV2.x, UV.y);
	vNormalL = NORMAL;
	vChannel = UV2.y;
}

void fragment() {
	float dist = length(VERTEX);
	vec2 p = vPlace.xz;
	float slope = 1.0 - clamp(vNormalL.y, 0.0, 1.0);
	// Noise that fades with range, or it shimmers below a pixel.
	float near_k = exp(-dist / 1500.0);
	float big = fbm(p / 900.0);
	float mid = fbm(p / 70.0);
	float fine = fbm(p / 3.5) * near_k;
	vec3 col = mix(uRockA, uRockB, smoothstep(0.32, 0.68, big * 0.7 + mid * 0.3));
	col = mix(col, uSoil, smoothstep(0.42, 0.75, mid) * (1.0 - smoothstep(0.08, 0.3, slope)));
	if (uGreenTop > 0.0) {
		float g = (1.0 - smoothstep(uGreenTop - 500.0, uGreenTop, vPlace.y)) * (1.0 - smoothstep(0.2, 0.55, slope));
		vec3 green = uGreen;
		if (uFields > 0.5) {
			// Hedged fields: a warped grid, each cell its own crop, a dark line round it.
			vec2 q = p + 60.0 * vec2(noise(p / 400.0), noise(p / 400.0 + 7.0));
			vec2 cell = floor(q / 190.0);
			vec2 f = abs(fract(q / 190.0) - 0.5);
			float crop = hash(cell);
			green = mix(uGreen, uSoil, step(0.72, crop));
			green *= 0.85 + 0.3 * hash(cell + 3.0);
			if (uRows > 0.5) {
				// Drilled one way in each field; bare soil shows between the rows.
				float way = 3.1416 * floor(4.0 * hash(cell + 9.0)) / 4.0 + 0.2;
				float row = sin(dot(p, vec2(cos(way), sin(way))) * 6.2832 / 0.9 + 2.0 * noise(p / 6.0));
				green = mix(green, uRockA * 0.8, smoothstep(-0.2, 0.9, row) * 0.6 * exp(-dist / 70.0) * step(0.35, hash(cell + 5.0)));
			}
			green *= 1.0 - 0.55 * smoothstep(0.47, 0.495, max(f.x, f.y)) * exp(-dist / 5000.0);
		}
		col = mix(col, green, g);
	}
	if (uWoodHalf > 0.0) {
		// Past the map the wood goes on by noise, at the same cover.
		float inside = 1.0 - smoothstep(0.9, 1.0, max(abs(p.x), abs(p.y)) / uWoodHalf);
		float w = mix(smoothstep(0.35, 0.6, big), smoothstep(0.25, 0.75, texture(uWoodMap, p / uWoodHalf * 0.5 + 0.5).r), inside);
		col = mix(col, uWood * (0.75 + 0.5 * mid), w * (1.0 - smoothstep(uGreenTop - 150.0, uGreenTop + 100.0, vPlace.y)) * smoothstep(uWoodFoot, uWoodFoot + 500.0, vPlace.y + (mid - 0.5) * 400.0));
	}
	float track = 0.0;
	if (uTrackHalf > 0.0) {
		track = texture(uTrackMap, p / uTrackHalf * 0.5 + 0.5).r;
		track = smoothstep(0.2, 0.7, track * (0.8 + 0.5 * fine));
		col = mix(col, uTrack, track * 0.85);
	}
	// Water stands in what drains the most, and frost above its line, thinning on steep rock.
	if (uRivers > 0.5) {
		float wet = smoothstep(6.0, 7.2, vChannel + (mid - 0.5) * 0.3);
		col = mix(col, vec3(0.03, 0.06, 0.09), wet * 0.9);
	}
	float snow = smoothstep(uSnowLine - 220.0, uSnowLine + 160.0, vPlace.y + (mid - 0.5) * uSnowPatch) * (1.0 - smoothstep(0.35, 0.65, slope));
	col = mix(col, vec3(0.82, 0.85, 0.9), snow);
	vec2 tilt = vec2(0.0);
	float open_ = (1.0 - track * 0.7) * (1.0 - 0.75 * snow);
	if (uTufts > 0.0) {
		float t = noise(p / 0.55) * 0.6 + noise(p / 0.17 + 5.0) * 0.4;
		float blades = noise(vec2(p.x / 0.03 + 4.0 * noise(p / 0.2), p.y / 0.11));
		float k = smoothstep(1.0 - uTufts - 0.12, 1.0 - uTufts + 0.12, t + 0.35 * (mid - 0.5)) * open_ * exp(-dist / 55.0);
		col = mix(col, uTuft * (0.55 + 0.75 * blades), 0.8 * k);
		tilt += k * 0.5 * (vec2(blades, noise(p.yx / 0.05)) - 0.5);
	}
	if (uStones > 0.0) {
		vec2 sun = uSunDir.xz * vec2(-1.0, 1.0) / max(uSunDir.y, 0.35) * smoothstep(-0.05, 0.1, uSunDir.y);
		float shade = 0.0;
		for (int k = 2; k >= 0; k--) {
			float size = uStoneSize * (k == 0 ? 1.0 : (k == 1 ? 0.41 : 0.16)) * 1.6;
			float seen = 1.0 - smoothstep(size * 70.0, size * 190.0, dist);
			if (seen <= 0.0) continue;
			vec2 turned = k == 1 ? vec2(p.x * 0.8 - p.y * 0.6, p.x * 0.6 + p.y * 0.8) : p;
			vec2 lit = k == 1 ? vec2(sun.x * 0.8 - sun.y * 0.6, sun.x * 0.6 + sun.y * 0.8) : sun;
			// The largest stand out of a thin snow; the gravel is under it.
			float bare = (1.0 - track * 0.7) * (1.0 - (k == 0 ? 0.25 : 0.85) * snow);
			float sh = 0.0;
			vec4 st = stones(turned, size, uStones * (0.55 + 0.9 * mid) * (k == 0 ? 0.45 : 1.0), lit, sh);
			vec2 up = k == 1 ? vec2(st.x * 0.8 + st.y * 0.6, st.y * 0.8 - st.x * 0.6) : st.xy;
			col *= 1.0 - 0.5 * sh * seen * bare;
			col = mix(col, mix(uStoneA, uStoneB, st.z) * (0.75 + 0.5 * fract(st.z * 7.3)), st.w * seen * bare);
			tilt = mix(tilt, up, st.w * seen * bare);
		}
	}
	if (uRipple > 0.0) {
		vec2 along = normalize(uRippleDir);
		vec2 q = vec2(p.x * along.y - p.y * along.x, dot(p, along));
		float seen = exp(-dist / 160.0) * max(snow, step(1.0e8, uSnowLine));
		float h0 = drift(q);
		vec2 g = vec2(drift(q + vec2(0.12, 0.0)) - h0, drift(q + vec2(0.0, 0.12)) - h0) / 0.12 * uRipple * seen;
		tilt -= vec2(g.x * along.y + g.y * along.x, g.y * along.y - g.x * along.x);
		col *= 1.0 + 0.12 * (h0 - 0.65) * seen;
	}
	// Stones and grit underfoot, out to where they would shimmer.
	float grit = (fbm(p / 0.45) - 0.47) * exp(-dist / 90.0);
	col *= 1.0 + uContrast * (1.0 - uSnowCalm * snow) * (1.0 - 0.5 * track) * (0.3 * mid - 0.18 + 0.25 * (fine - 0.25) + 0.9 * grit);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	vec3 nl = vNormalL;
	if (tilt != vec2(0.0)) {
		// The mesh's x is west, the ground's plan is east and north.
		nl = normalize(vNormalL + vec3(-tilt.x, 0.0, tilt.y));
		NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(nl, 0.0)).xyz);
	}
	// Air along the view path, as the ground patch computes it.
	// Skylight, the same term the planet's ground patch adds.
	EMISSION = ALBEDO * uFillTint * uSkyI * (0.55 + 0.45 * nl.y) * smoothstep(-0.18, 0.05, uSunDir.y);
	EMISSION += ALBEDO * uNightSky * (0.5 + 0.5 * nl.y);
	if (uHasAir > 0.5) {
		float dh = max(uEye, 1.0);
		float mean_rho = uScaleH * (1.0 - exp(-dh / uScaleH)) / dh;
		float fog = 1.0 - exp(-uDensity * dist * mean_rho);
		float ndl = max(dot(normalize(vNormalL), uSunDir), 0.0);
		ALBEDO *= 1.0 - fog;
		EMISSION = EMISSION * (1.0 - fog) + uHaze * (0.35 + 0.75 * ndl) * fog * smoothstep(-0.12, 0.08, uSunDir.y);
	}
}

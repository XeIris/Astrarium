// THE SUN, SEEN FROM THE VEHICLE, drawn in the local pass (the orrery's Sun is
// calibrated for a solar system, and the sky dome's disc needed air):
//   THE DISC at its true angular radius (0.267° from Earth), Eddington limb
//     darkening I(μ) = I₀(0.4 + 0.6μ), at radiance E/Ω: π/Ω ≈ 46 000 times a white
//     surface it lights, left to the tone curve.
//   THE AUREOLE: aerosol forward scattering a few degrees round the sun, scaled by
//     the air column along the sun line, gone in vacuum.
//   THE VEILING GLARE of the optics: a 1/θ² wing and the starburst (an n-blade iris
//     throws 2n streaks for odd n, 14 for 7), plus fainter hair-thin rays from edge
//     roughness and dust. Widths in pixels, lengths in angle, set by overexposure.
//     Lens ghosts are lens_flare.gdshader.
// EXTINCTION per channel: Rayleigh τ ∝ λ⁻⁴ plus grey aerosol, along the real air
// mass, scaled by density at the observer's altitude (sunset reddening).
// OCCLUSION: by local geometry (depth test disabled; reads the depth buffer: the
// disc per pixel, the glare by the uncovered fraction sampled at the centre and a
// ring), by the planet (uVisible, from the script), and by clouds (transmittance
// toward the centre, from the cloud field). Additive (premultiplied, ALPHA = 0).
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled;

#include "res://shaders/flight/clouds.gdshaderinc"

uniform sampler2D uDepth : hint_depth_texture, filter_nearest, repeat_disable;
uniform float uAngR = 0.00465;          // angular radius, rad
uniform float uExtent = 0.75;           // the quad's half-size, as tan(angle)
uniform vec3 uColor = vec3(1.0);        // the star's colour, luminance 1
uniform float uRadiance = 1500.0;       // disc centre, HDR
uniform float uDisc = 1.0;              // 0: the glare alone, another pass drawing the disc (an eclipse)
uniform vec3 uTau = vec3(0.0);          // zenith optical depth at the observer, per channel
uniform float uAirMass = 1.0;           // relative air column along the sun line
uniform float uAureole = 0.0;           // aerosol column along the sun line, 0 in vacuum
uniform float uVisible = 1.0;           // fraction of the disc above the horizon
uniform vec3 uCamLocal = vec3(0.0);     // the camera in the local frame, for the clouds
uniform vec3 uSunLocal = vec3(0.0, 1.0, 0.0);
uniform float uGlare = 1.0;             // lens glare strength
uniform float uDist = 3.0e6;            // where the quad is, m
uniform int uBlades = 7;                // the iris: 2n streaks for an odd n
uniform float uIrisRot = 0.31;          // its orientation in the frame, rad

varying vec3 vCentre;                   // view-space centre of the quad
varying vec3 vView;                     // view-space position of this fragment
varying vec3 vSunTint;                  // uColor * T * uRadiance * uVisible * vCloudT
varying vec2 vCuv;                      // screen-space sun centre
varying float vRpx;                     // screen-space sun radius in UV
varying vec3 vFx;                       // iris axis X in view space
varying vec3 vFy;                       // iris axis Y in view space
varying vec4 vQuadMeta;                 // (ext, d_thresh, cos(dphi), sin(dphi))

void vertex() {
	vec4 c = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	vCentre = c.xyz;
	float lc = length(c.xyz);
	float s = lc * uExtent;
	vec4 p = c + vec4(VERTEX.xy * 2.0 * s, 0.0, 0.0);
	vView = p.xyz;
	POSITION = PROJECTION_MATRIX * p;
	vec3 sd = c.xyz / max(lc, 1e-6);
	vec4 cc = PROJECTION_MATRIX * vec4(c.xyz, 1.0);
	vCuv = cc.xy / cc.w * 0.5 + 0.5;
	vec4 ce = PROJECTION_MATRIX * vec4(c.xyz + normalize(cross(sd, vec3(0.0, 1.0, 0.0))) * lc * uAngR, 1.0);
	vRpx = length((ce.xy / ce.w * 0.5 + 0.5) - vCuv);
	vec3 fx = vec3(1.0, 0.0, 0.0) - sd * sd.x;
	vFx = dot(fx, fx) > 1e-6 ? normalize(fx) : normalize(cross(sd, vec3(0.0, 1.0, 0.0)));
	vFy = cross(sd, vFx);
	float dphi = 3.14159265 / float(max(uBlades, 1));
	float d_thresh = PROJECTION_MATRIX[3][2] / (uDist * 0.9 * max(-sd.z, 1e-4)) - PROJECTION_MATRIX[2][2];
	vQuadMeta = vec4(atan(uExtent), d_thresh, cos(dphi), sin(dphi));
	// CLOUDS toward the sun's centre, marched per vertex: the glare responds to what of
	// the sun gets through, the same for every fragment.
	float cloud_t = 1.0;
	if (uCloudCoverage > 0.0) {
		vec3 ro = uCamLocal;
		float h = length(vec3(ro.x, ro.y + uPlanetR, ro.z)) - uPlanetR;
		vec2 tb = cloud_sphere(ro, uSunLocal, uCloudBase);
		vec2 tt = cloud_sphere(ro, uSunLocal, uCloudTop);
		float a0 = h < uCloudBase ? max(tb.y, 0.0) : 0.0;
		float a1 = h > uCloudTop ? -1.0 : (h < uCloudBase ? tt.y : (tb.x > 0.0 ? tb.x : tt.y));
		if (a1 > a0) {
			float ds = (a1 - a0) / 10.0;
			float od = 0.0;
			for (int i = 0; i < 10; i++)
				od += cloud_density(ro + uSunLocal * (a0 + (float(i) + 0.5) * ds), false) * ds;
			cloud_t = exp(-od);
		}
	}
	vSunTint = uColor * exp(-uTau * uAirMass) * (uRadiance * uVisible * cloud_t);
}

float h1(float n) { return fract(sin(n * 127.1) * 43758.5453); }
// value noise round the circle, periodic in `cells`
float ring_noise(float a, float cells, float seed) {
	float x = a * (1.0 / 6.2831853) * cells;
	float i = floor(x), f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(h1(mod(i, cells) + seed), h1(mod(i + 1.0, cells) + seed), f);
}

void fragment() {
	if (uVisible <= 0.0 || max(vSunTint.r, max(vSunTint.g, vSunTint.b)) < 1e-4) discard;
	vec3 sd = normalize(vCentre);
	vec3 vd = normalize(vView);
	// 2·asin(|a − b|/2), not acos(a·b): acos is flat at 1, and a quarter-degree
	// disc lives entirely in the part of it float32 cannot resolve.
	float th = 2.0 * asin(clamp(length(vd - sd) * 0.5, 0.0, 1.0));

	// Everything off the disc fades out well inside the quad, so its edge is
	// never seen however bright the sun is. Reject corners before depth/glare work.
	float px = 2.0 / abs(PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float r_draw = max(uAngR, 1.2 * px);
	float ext = vQuadMeta.x;
	float window = 1.0 - smoothstep(0.45 * ext, 0.92 * ext, th);
	float edge = uDisc * (1.0 - smoothstep(r_draw - px * 0.7, r_draw + px * 0.7, th));
	if (edge <= 0.0 && (window <= 0.0 || (uGlare <= 0.0 && uAureole <= 0.0))) discard;

	float d_thresh = vQuadMeta.y;
	// ---- the disc, limb-darkened and antialiased. Never under a pixel and a bit: drawn
	// larger means drawn dimmer by the area ratio, so flux is kept. abs(): Godot's
	// projection has a flipped y.
	float disc_term = 0.0;
	if (edge > 0.0) {
		float mu = sqrt(max(1.0 - (th * th) / (r_draw * r_draw), 0.0));
		float disc = edge * (0.4 + 0.6 * mu) * (uAngR * uAngR) / (r_draw * r_draw);
		// hidden, per pixel, by anything nearer than the sun
		disc_term = textureLod(uDepth, SCREEN_UV, 0.0).r < d_thresh ? disc : 0.0;
	}

	float sky_part = 0.0;
	if (window > 0.0 && (uGlare > 0.0 || uAureole > 0.0)) {
		// ---- how much of the sun is uncovered, for the glare: its centre and a
		// ring at the disc's edge, in screen space
		float open_sun = 0.0;
		const vec2 RING6[6] = vec2[6](
			vec2(0.5001711, 0.8659266), vec2(-0.4996578, 0.8662229), vec2(-0.9999998, 0.0005927),
			vec2(-0.5006842, -0.8656301), vec2(0.4991443, -0.8665189), vec2(0.9999993, -0.0011853)
		);
		float r8 = vRpx * 0.8;
		for (int i = 0; i < 7; i++) {
			vec2 uv = i == 0 ? vCuv : vCuv + RING6[i - 1] * r8;
			bool on = all(greaterThanEqual(uv, vec2(0.0))) && all(lessThanEqual(uv, vec2(1.0)));
			// off screen: assume open, as a real lens would still see it
			open_sun += (!on || textureLod(uDepth, uv, 0.0).r < d_thresh) ? 1.0 : 0.0;
		}
		open_sun *= (1.0 / 7.0);
		if (open_sun > 0.0) {
			// ---- aureole: aerosol forward scattering, ~θ^-1.5 out to tens of degrees
			float x = th / uAngR;
			float x1 = max(x, 1.0);
			float aureole = uAureole > 0.0 ? uAureole * 0.012 * pow(x1, -1.6) : 0.0;
			float glare = 0.0;
			if (uGlare > 0.0) {
				// ---- veiling glare: a 1/θ² wing and a soft floor, scaled with the sun's flux.
				float flux = (uAngR * uAngR) * (1.0 / (0.00465 * 0.00465));
				glare = uGlare * (0.0012 / (x1 * x1) + 0.00005 * exp(-th * 20.0) * flux);
				float burst_w = smoothstep(1.0, 2.5, x);
				if (burst_w > 0.0) {
					// ---- the starburst, in the frame's axes (the iris doesn't turn with the sun).
					float ang = atan(dot(vd, vFy), dot(vd, vFx) + 1e-12);
					float rpx_here = th / px;                                   // pixels from the centre
					float xs = x1 / sqrt(max(flux, 1e-4));                      // a fainter star streaks shorter
					float lxs = log2(xs);
					float w = mix(1.25, 0.6, smoothstep(0.0, 380.0, rpx_here)); // tapering to a hairline
					float inv_w2 = -0.5 / (w * w);
					float cd = vQuadMeta.z;
					float sd_step = vQuadMeta.w;
					float a0 = ang - uIrisRot;
					float c_da = cos(a0);
					float s_da = sin(a0);
					float star = 0.0;
					for (int k = 0; k < 16; k++) {
						if (k >= uBlades) break;
						float perp = rpx_here * s_da;
						float p2 = perp * perp * inv_w2;
						// Skip blades more than ~5.6σ away (exp(-16) < 1.2e-7).
						if (p2 > -16.0) {
							float side = c_da >= 0.0 ? 0.0 : 1.0;
							float seed = float(k) * 2.0 + side + 3.0;
							float L = mix(35.0, 125.0, h1(seed));
							float A = mix(0.45, 1.0, h1(seed + 17.0));
							star += A * exp(p2 - xs / L);
						}
						float nc = c_da * cd + s_da * sd_step;
						s_da = s_da * cd - c_da * sd_step;
						c_da = nc;
					}
					if (star > 0.0) star *= exp2(-1.25 * lxs);
					// the hair: many faint, thin rays of random length between the streaks
					float n1 = ring_noise(ang, 211.0, 11.0);
					float n2 = ring_noise(ang, 127.0, 29.0);
					float n1_2 = n1 * n1; float n1_4 = n1_2 * n1_2; float n1_8 = n1_4 * n1_4;
					float n1_22 = n1_8 * n1_8 * n1_4 * n1_2;
					float n2_2 = n2 * n2; float n2_4 = n2_2 * n2_2; float n2_8 = n2_4 * n2_4;
					float n2_16 = n2_8 * n2_8;
					float hair_base = n1_22 + 0.7 * n2_16;
					float hair = 0.0;
					if (hair_base > 1e-6) {
						float r3 = ring_noise(ang, 67.0, 47.0);
						float Lh = mix(6.0, 80.0, r3 * sqrt(r3));
						hair = hair_base * exp2(-1.3 * lxs) * exp(-xs / Lh);
					}
					glare += uGlare * flux * (0.008 * star + 0.022 * hair) * burst_w;
				}
			}
			sky_part = (aureole + glare) * open_sun * window;
		}
	}

	vec3 rgb = vSunTint * (disc_term + sky_part);
	// A cloud in front scatters the sun into its own light (drawn by the cloud pass), so
	// only the direct terms are cut. Positive test so a NaN is discarded too.
	if (!(max(rgb.r, max(rgb.g, rgb.b)) >= 1e-4)) discard;
	ALBEDO = rgb;
	ALPHA = 0.0;
}

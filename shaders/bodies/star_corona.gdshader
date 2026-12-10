// THE ATMOSPHERE ABOVE THE LIMB, as a camera-facing billboard (a shell's fresnel makes
// a hard bubble ring): the chromosphere's spicule forest, the transition region's glow
// that He II 304 Å images show, and the white-light corona with its streamers. All three
// are optically thin, blended ONE, ONE (blend_premul_alpha, ALPHA = 0); depth test off,
// so they add over the photosphere's edge. The temperature pass writes only the spicule
// fringe (replace, ALPHA = 1). Models: docs/physics/stellar-surfaces.md.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, depth_test_disabled, cull_disabled;

#include "res://shaders/common/temp_pass.gdshaderinc"
#include "res://shaders/bodies/star_noise.gdshaderinc"

uniform float uTime = 0.0;
uniform vec3 uColor = vec3(1.0);
uniform float uFlux = 1.0;
uniform float uSize = 1.0;
uniform float uCore = 0.22;
// The photosphere's breathing, so the limb features stay on the limb.
uniform float uRScale = 1.0;
// The chromosphere's colour (linear) and display weight (StarVisual.CHROMO_GAIN); 0 for
// a star without a convective envelope, which has neither spicules nor a transition region.
uniform vec3 uChromo = vec3(1.0, 0.30, 0.09);
uniform float uChromoW = 0.0;
// The photosphere's flattening 1 − R_pole/R_eq (uSize is sized to the equator), and the
// spin its Roche surface is drawn from.
uniform float uFlat = 0.0;
uniform float uSpin = 0.0;
// Glare at the limb, its colour (linear) and its 1/θ² wing's width in pixels on a large
// disc (StarVisual.glare_of). It is a display PSF, so it is sized on the screen.
uniform float uGlare = 0.0;
uniform float uGlareW = 40.0;
uniform vec3 uGlareCol = vec3(1.0);
// The display's height in the pixels the wing is measured in (VisualCtx.viewport_h), so
// render scale doesn't change its apparent width; 0 uses the render target's.
uniform float uViewH = 0.0;
// Opaque geometry in front of the star hides its glare.
uniform sampler2D uDepth : hint_depth_texture, filter_nearest, repeat_disable;
// How far past the limb, in wing widths, the quad reaches when 4 R is too little room.
const float GLARE_REACH = 4.0;
// The photosphere mesh's largest excursion past the analytic limb, in radii.
const float GLARE_BULGE = 0.03;

varying vec2 vP;
varying vec3 vView;
varying vec3 vCentre;
varying vec2 vAxis;
varying float vScale;
varying flat vec3 vAx3;
// The quad's growth over its 4 R span, so the glare has its reach on a small disc.
varying flat float vGrow;
// The disc's radius and the glare wing's width, in pixels.
varying flat float vRpx;
varying flat float vGlareW;

void vertex() {
	// The orchestrator's group scale is in MODELVIEW; the billboard offset is not.
	vScale = length(MODELVIEW_MATRIX[0].xyz);
	float size = uSize * vScale;
	vec4 centre = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	vCentre = centre.xyz;
	vGrow = 1.0;
	vRpx = 0.0;
	vGlareW = 0.0;
	if (uGlare > 0.0) {
		float view_h = uViewH > 0.0 ? uViewH : VIEWPORT_SIZE.y;
		float per_px = 2.0 * max(-centre.z, 1e-12) / (abs(PROJECTION_MATRIX[1][1]) * view_h);
		vRpx = uCore * size / per_px;
		// A disc smaller than the wing gets a halo of its own size, not a fixed blob round it.
		vGlareW = uGlareW * vRpx / (vRpx + uGlareW);
		vGrow = max(1.0, (uCore * size + GLARE_REACH * vGlareW * per_px) / size);
	}
	VERTEX.xy *= vGrow;
	vP = VERTEX.xy;
	vView = centre.xyz + vec3(VERTEX.xy * size, 0.0);
	// The spin axis on the billboard, which streamers and plumes are arranged about.
	vec3 ax = (MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vAxis = length(ax.xy) > 1e-6 * vScale ? normalize(ax.xy) : vec2(0.0, 1.0);
	vAx3 = ax / max(length(ax), 1e-12);
	POSITION = PROJECTION_MATRIX * (centre + vec4(VERTEX.xy * size, 0.0, 0.0));
}

// The photosphere's Roche surface, as star_photo.gdshader draws it: radius R_pole·X(u) at
// u = spin·sin(colatitude).
float rocheShape(float u0) {
	float u = clamp(u0, 0.0, 1.0);
	if (u < 1e-3) return 1.0 + 0.148148 * u * u;
	return (3.0 / u) * cos((3.14159265 + acos(u)) / 3.0);
}

// A point's distance from the centre over the surface's radius in its direction.
float over_surface(vec3 w, vec3 axis, float Rp) {
	float r = length(w);
	float ct = dot(w, axis) / max(r, 1e-12);
	return r / (Rp * rocheShape(uSpin * sqrt(max(1.0 - ct * ct, 0.0))));
}

void fragment() {
	float px = length(fwidth(vP)) / uCore;        // stellar radii per pixel (uniform control flow)
	float r = length(vP);
	bool temp = is_temp_pass(CAMERA_VISIBLE_LAYERS);
	if (r > vGrow || (temp && (uChromoW <= 0.0 || r > 1.0))) discard;
	vec2 d2 = vP / max(r, 1e-6);

	// The view ray's closest approach to the star's centre, in stellar radii past the
	// limb: exact from any viewpoint, which the billboard's own radius is not.
	vec3 d = normalize(vView);
	float R = uCore * uSize * vScale * uRScale;
	float ca = dot(d2, vAxis);
	// Height above the limb: the least, along this view ray, of distance over the surface's
	// radius in that direction. A sphere has it in closed form; a rotating star's Roche
	// surface is searched for it, so the halo starts at the drawn limb under perspective.
	float tca = dot(vCentre, d);
	float x = length(vCentre - d * tca) / R - 1.0;
	if (uSpin > 0.02) {
		float Rp = R * (1.0 - uFlat);
		// Golden section: the surviving inner sample is reused, one new one per step.
		const float GS = 0.381966;
		float lo = tca - 1.6 * R, hi = tca + 1.6 * R;
		float m1 = mix(lo, hi, GS), m2 = mix(lo, hi, 1.0 - GS);
		float f1 = over_surface(d * m1 - vCentre, vAx3, Rp);
		float f2 = over_surface(d * m2 - vCentre, vAx3, Rp);
		for (int k = 0; k < 14; k++) {
			if (f1 < f2) {
				hi = m2; m2 = m1; f2 = f1;
				m1 = mix(lo, hi, GS); f1 = over_surface(d * m1 - vCentre, vAx3, Rp);
			} else {
				lo = m1; m1 = m2; f1 = f2;
				m2 = mix(lo, hi, 1.0 - GS); f2 = over_surface(d * m2 - vCentre, vAx3, Rp);
			}
		}
		x = min(f1, f2) - 1.0;
	}
	if (tca < 0.0) x = 1e3;
	float h = max(x, 0.0);
	float aaS = 1.0 - smoothstep(0.004, 0.012, px);
	if (temp) {
		// Spicule height is bounded by 0.008 + 0.014 + 0.010 = 0.032 R; past 0.035 spic == 0.
		if (x <= 0.0 || h > 0.035) discard;
		float lean = 0.6 * (sn_noise(vec3(d2 * 40.0, 3.0)) - 0.5);
		vec2 dl = d2 + vec2(-d2.y, d2.x) * (h * lean * 4.0);
		float jets = sn_noise(vec3(dl * 190.0, uTime * 0.18)) * 0.6 + sn_noise(vec3(dl * 430.0, uTime * 0.3)) * 0.4;
		jets = mix(0.5, jets, aaS);
		float hgt = 0.008 + 0.014 * sn_noise(vec3(d2 * 60.0, uTime * 0.05)) + 0.010 * jets;
		float spic = (1.0 - smoothstep(hgt * 0.35, hgt, h)) * (0.35 + 1.1 * jets) * smoothstep(-0.004, 0.002, x);
		if (spic < 0.3) discard;
		ALBEDO = vec3(temp_code(1.0e4), 0.0, 0.0);
		ALPHA = 1.0;
	} else {

	float corona = 0.0;
	float tr = 0.0;
	float spic = 0.0;
	if (r <= 1.0) {
		// Latitude of the limb point behind this pixel (exact when the axis is in the sky).
		float lat = asin(clamp(ca, -1.0, 1.0));
		float alat = abs(lat);
		float aaR = 1.0 - smoothstep(0.02, 0.06, px);
		if (x > -0.01 && uFlux > 0.0) {
			// --- THE CORONA: the K-corona falls off steeply; helmet streamers rise over the active
			// belts and narrow into rays, polar plumes stand over the dark coronal holes.
			float kc = pow(1.0 + h, -4.0) * 0.55 + exp(-h * 9.0) * 0.45;
			float bl = lat / 0.62;
			float belt = exp(-bl * bl);
			float ray = sn_fbm(vec3(d2 * 3.2 * (1.0 + 1.6 * h), 0.25 * h + uTime * 0.004), 3);
			float helmet = smoothstep(0.42, 0.78, ray) * belt;
			float plume = (alat > 0.9 && aaR > 0.0)
				? smoothstep(0.5, 0.9, sn_noise(vec3(d2 * 48.0, h * 1.5))) * smoothstep(0.9, 1.35, alat) * exp(-h * 2.5)
				: 0.0;
			corona = kc * (0.45 * (1.0 - 0.45 * smoothstep(0.85, 1.3, alat)) + 1.5 * helmet + 0.12 * plume * aaR);
			corona *= uFlux * (1.0 - smoothstep(0.72, 1.0, r)) * smoothstep(-0.01, 0.0, x);
		}
		if (uChromoW > 0.0 && x > -0.004) {
			float onLimb = smoothstep(-0.004, 0.002, x);
			// --- THE TRANSITION REGION's glow, clumped over the network: the soft halo just off
			// the limb in He II images.
			float clump = sn_fbm(vec3(d2 * 18.0, h * 6.0 - uTime * 0.02), 3);
			tr = (exp(-h / 0.022) * 1.6 + exp(-h / 0.09) * 0.35) * (0.55 + 0.9 * clump) * onLimb;
			// --- SPICULES: bounded by 0.032 R; skip the 4 noise lookups outside the fringe.
			if (h < 0.035) {
				float lean = 0.6 * (sn_noise(vec3(d2 * 40.0, 3.0)) - 0.5);
				vec2 dl = d2 + vec2(-d2.y, d2.x) * (h * lean * 4.0);
				float jets = sn_noise(vec3(dl * 190.0, uTime * 0.18)) * 0.6 + sn_noise(vec3(dl * 430.0, uTime * 0.3)) * 0.4;
				jets = mix(0.5, jets, aaS);
				float hgt = 0.008 + 0.014 * sn_noise(vec3(d2 * 60.0, uTime * 0.05)) + 0.010 * jets;
				spic = (1.0 - smoothstep(hgt * 0.35, hgt, h)) * (0.35 + 1.1 * jets) * onLimb;
			}
		}
	}

	// --- GLARE: the disc is held under the tone curve's shoulder to keep its colour, so the
	// part of a hot star's brightness it cannot carry is spread round it as the display's
	// PSF would. It starts at the limb (a short antialiasing ramp inside) and is not drawn
	// over the disc, which stays legible.
	float glare = 0.0;
	if (uGlare > 0.0 && x < 1e2) {
		float dpx = x * vRpx;
		glare = dpx >= 0.0
			? pow(1.0 + dpx / max(vGlareW, 1e-3), -2.0)
			: exp(dpx / 1.2);
		glare *= uGlare * (1.0 - smoothstep(0.7 * vGrow, vGrow, r));
		// Opaque geometry nearer than the star along this ray hides it: off the limb that is
		// the ray's closest approach, on the disc the photosphere. The photosphere is taken
		// GLARE_BULGE larger, the most its mesh stands past the analytic limb, so a grazing
		// ray's chord through the mesh is not an occluder.
		float bR = max(1.0 + x, 0.0);
		float rB = 1.0 + GLARE_BULGE;
		float tStar = tca - R * (sqrt(max(rB * rB - bR * bR, 0.0)) + 0.01);
		vec4 vv = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(uDepth, SCREEN_UV).r, 1.0);
		if (glare > 0.0 && length(vv.xyz / vv.w) < tStar) glare = 0.0;
	}

	ALBEDO = uColor * corona * 0.45 + uChromo * (uChromoW * (spic * 7.0 + tr * 2.2))
		+ uGlareCol * glare;
	ALPHA = 0.0;
	}
}

// The procedural sky, resolution-free and band-aware. Derivation:
// docs/physics/sky.md; CPU half: sim/sky.gd, whose defaults equal the ones here.
// Included by background.gdshader (colour) and background_temp.gdshader
// (temperature pass), both `shader_type sky`, where dFdx/dFdy work.
//
// gdshader has no mutable globals, so the observer's Doppler factor is explicit:
//   vec3  sky_aberrate(vec3 dir)          rest-frame direction
//   float sky_doppler(vec3 dir)           D for ship-frame direction dir
//   vec3  skyRadianceD(dir, ddx, ddy, D)  radiance at that D
//   vec3  skyRadiance(dir, ddx, ddy)      == skyRadianceD(..., 1.0), for the lens resolve
//   float sky_beaming(float D)            D^4
// The backdrop reads  rd = sky_aberrate(d); D = sky_doppler(d);
//                     skyRadianceD(rd, dFdx(rd), dFdy(rd), D) * sky_beaming(D)

// ---- uniforms --------------------------------------------------------------
#include "res://shaders/common/point_source.gdshaderinc"

uniform vec3  uGalNormal = vec3(0.2798740849862627, 0.929581782275801, 0.23989207284536798);  // unit normal of the galactic plane
uniform vec3  uGalCenter = vec3(0.910455341534624, -0.2201100825688102, 0.35017513135947076); // unit direction toward the galactic centre
uniform vec3  uGalEast = vec3(0.0, 0.0, 1.0);    // completes the frame; longitude runs toward it

uniform float uVisibleBand = 1.0;  // 1.0 in the visible band, 0.0 otherwise
uniform float uTheta = 0.0;        // h*nu/k for the current band, in kelvin
uniform float uThetaVis = 0.0;     // the same for the visible band (the reference)
uniform float uNuRatio3 = 1.0;     // (nu / nu_visible)^3
uniform float uExtCoef = 1.0;      // dust extinction, relative to the visible
uniform float uSkyGain = 1.0;
uniform float uStarGain = 1.0;
// Tiers below this are drawn by a star catalogue instead (BrightStars.catalogue_tiers).
uniform int uFirstTier = 0;

uniform float uStarFlux = 2.2e-4;  // flux of a tier-0 star, in radiance*steradian
uniform float uStarDensity = 0.70; // stars per cell, before plane concentration
uniform float uPlaneConc = 2.2;    // how much the band crowds stars toward itself
uniform float uPsfPx = 1.25;       // instrument PSF width, in pixels
uniform float uPixAngle = 8.7e-4;  // unlensed angular size of one pixel, radians
uniform float uSpikes = 1.0;       // diffraction spikes on the brightest stars

uniform float uGlow = 1.0;
uniform float uBulge = 1.0;
uniform float uDust = 1.0;
uniform float uHii = 1.0;
uniform float uRefl = 1.0;
uniform float uGalaxies = 1.0;
uniform float uBandScaleH = 0.055;
uniform float uBulgeSize = 0.30;

// per-component band weights, set from the tables in sim/sky.gd
uniform float uwSynch = 0.0;
uniform float uwH21 = 0.0;
uniform float uwCmb = 0.0;
uniform float uwDustEm = 0.0;
uniform float uwGlow = 1.0;
uniform float uwBulge = 1.0;
uniform float uwHii = 1.0;
uniform float uwRefl = 1.0;
uniform float uwGalaxies = 1.0;
uniform float uwXrayBg = 0.0;
uniform float uwPion = 0.0;
uniform float uwSnr = 0.0;
uniform float uwPulsar = 0.0;
uniform float uwXrb = 0.0;
uniform float uwBlazar = 0.0;

// Observer velocity/c in world coordinates; nonzero only in interstellar cruise.
uniform vec3 uBeta = vec3(0.0);

// Cube-face atlas of the diffuse emission (rgb) and dust depth (a), rendered by
// render/sky_cache.gd. Face size in texels; 0 evaluates them live.
uniform sampler2D uSkyCache : filter_linear, repeat_disable;
uniform float uSkyCacheFace = 0.0;
// Static spatial overlap indices built once at startup (shaders/sky/sky_accel_build.glsl).
uniform sampler2D uSkyCellMask : filter_nearest, repeat_disable;
uniform sampler2D uSkyClusterTex : filter_nearest, repeat_disable;
uniform bool uSkyMaskReady = false;
// Checks keep the neighbour walk and stellar spectrum exhaustive.
uniform bool uSkyExhaustive = false;

/**
 * Alpha sentinel meaning "this pixel is sky, already imaged in the current
 * band - do not infer a temperature, do not apply a Planck ratio". The value
 * and its reasoning are SkyModel.SKY_ALPHA's (sim/sky.gd).
 */
const float SKY_ALPHA = 0.995;

#define SKY_PI 3.141592653589793
// Six magnitude bins of resolved stars, then glow: a confusion limit near mag 8.
#define SKY_TIERS 6
const float SKY_STAR_MAX_TEMP = 34000.0;

// Band-weight cull thresholds. A W weight is also a predicate: a component that
// can't survive the band's display scale is skipped (a uniform branch, so no
// divergence). Both are measured, not chosen by eye:
//   visible   ACES against bright stars: culling below 0.03 changes 0 of 921600
//             pixels at 1280x720
//   all else  the remap's log stretch lifts faint values, so the floor sits under
//             the smallest intended weight (0.01): 0.005 is pixel-identical, 0.05
//             visibly damages all four non-visible bands
#define SKY_W_EPS_VIS 0.03
#define SKY_W_EPS_LOG 0.005

// Godot re-prints float constants in fixed notation, so literals below ~1e-14
// reach the GPU as 0.0. Spell floors as bit patterns, or a degenerate Jacobian on
// photon-ring pixels divides by zero and the bloom spreads the NaNs.
#define SKY_1E_16 uintBitsToFloat(0x24e69595u)   // 1e-16
#define SKY_1E_24 uintBitsToFloat(0x179abe15u)   // 1e-24
#define SKY_1E_30 uintBitsToFloat(0x0da24260u)   // 1e-30

// Diffuse layers come from the cache only below 4x magnification; the photon ring
// keeps evaluating them, since no fixed resolution survives it.
#define SKY_CACHE_MIN_W2 0.25

// smoothstep with reversed edges, written out: the spec leaves it undefined, and
// this is what WebGL/ANGLE evaluates. It sets the star-tier LOD boundary.
float sky_hermite(float e0, float e1, float x){
	float t = clamp((x - e0) / (e1 - e0), 0.0, 1.0);
	return t * t * (3.0 - 2.0 * t);
}

// ---- hashing: three independent streams from one 3-vector.
vec3 sky_hash33(vec3 p_in){
	vec3 p = fract(p_in * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}
float sky_hash13(vec3 p_in){
	vec3 p = fract(p_in * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float sky_vnoise(vec3 p){
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(sky_hash13(i + vec3(0.0, 0.0, 0.0)), sky_hash13(i + vec3(1.0, 0.0, 0.0)), f.x),
	               mix(sky_hash13(i + vec3(0.0, 1.0, 0.0)), sky_hash13(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
	           mix(mix(sky_hash13(i + vec3(0.0, 0.0, 1.0)), sky_hash13(i + vec3(1.0, 0.0, 1.0)), f.x),
	               mix(sky_hash13(i + vec3(0.0, 1.0, 1.0)), sky_hash13(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}
float sky_fbm(vec3 p_in, int oct){
	vec3 p = p_in;
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 6; i++) {
		if (i >= oct) break;
		v += a * sky_vnoise(p); p = p * 2.07 + 13.7; a *= 0.5;
	}
	return v;
}

// ---- relativistic aberration. A source at θ' from the direction of travel was at
//     cos θ = (cos θ' − β) / (1 − β cos θ')
// in the rest frame (at γ = 10 everything visible is within ~11° ahead), with
//     D = 1 / (γ (1 − β cos θ')).
// Stars are coloured from temperature, so T·D is exact. Bolometric intensity goes
// as D^4 (sky_beaming). Applied before the caller's screen derivatives, so the
// point-source machinery picks up the change in solid angle.
vec3 sky_aberrate(vec3 dir){
	float b = length(uBeta);
	if (b < 1e-6) return dir;
	vec3 bh = uBeta / b;
	float mu = dot(dir, bh);               // cos theta' in the ship frame
	// rest-frame cosine, and the component perpendicular to the boost is rescaled
	// to keep the direction a unit vector.
	float mu0 = (mu - b) / (1.0 - b * mu);
	vec3 perp = dir - bh * mu;
	float pl = length(perp);
	if (pl < 1e-9) return bh * sign(mu0 == 0.0 ? 1.0 : mu0);
	return normalize(bh * mu0 + (perp / pl) * sqrt(max(1.0 - mu0 * mu0, 0.0)));
}

// D = 1 / (gamma (1 - beta cos theta')) for the ship-frame direction `dir`.
float sky_doppler(vec3 dir){
	float b = length(uBeta);
	if (b < 1e-6) return 1.0;
	vec3 bh = uBeta / b;
	float mu = dot(dir, bh);
	float gamma = 1.0 / sqrt(max(1.0 - b * b, 1e-12));
	return 1.0 / (gamma * (1.0 - b * mu));
}

// Bolometric brightening: I' = D^4 I.
float sky_beaming(float D){ return D * D * D * D; }

// ---- Planck ----------------------------------------------------------------
// Stellar.BB_LUT (Planck × CIE 1931 → linear sRGB, peak 1, log T 800–42 000 K), kept
// local to avoid a name collision with the lens marcher's copy.
const vec3 SKY_BB_LUT[48] = vec3[48](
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
vec3 sky_blackbody(float T_in, float D){
	// A blackbody at T seen through D is a blackbody at T·D.
	float T = clamp(T_in * D, 800.0, 42000.0);
	float u = log(T * (1.0 / 800.0)) * (47.0 / 3.9608131695987696);
	int i = min(int(u), 46);
	return mix(SKY_BB_LUT[i], SKY_BB_LUT[i + 1], u - float(i));
}

// ln(exp(u) - 1), stable over the ~14 decades of u the bands demand. At 0.3 keV
// off a 6000 K star u is about 1750, and exp(u) is inf on the first line.
float sky_lnExpm1(float u){
	if (u > 20.0) return u;
	if (u < 1e-4) return log(max(u, SKY_1E_30));
	return log(exp(u) - 1.0);
}

// A star's flux in this band relative to the visible:
//     F_nu / F_vis = (nu/nu_vis)^3 · (exp(theta_vis/T) − 1) / (exp(theta/T) − 1)
// The ν³ prefactor doesn't cancel for a point source; it removes stars from the radio.
float sky_starBandLog(float T_in, float logNuRatio3){
	if (uVisibleBand > 0.5) return 1.0;
	float invT = 1.0 / max(T_in, 1.0);
	float ln = logNuRatio3
	         + sky_lnExpm1(uThetaVis * invT)
	         - sky_lnExpm1(uTheta * invT);
	return exp(clamp(ln, -80.0, 12.0));
}
float sky_starBand(float T_in){
	if (uVisibleBand > 0.5) return 1.0;
	return sky_starBandLog(T_in, log(uNuRatio3));
}

// Emission helper: in the visible a component contributes its true colour, in
// every other band a scalar radiance that the false-colour palette will map.
vec3 sky_emit(vec3 col, float bandWeight, float amp){
	return uVisibleBand > 0.5 ? col * amp : vec3(amp * bandWeight);
}

// ---- galactic frame: sin(b) along the plane normal, longitude from the centre
// toward uGalEast.
float sky_sinb(vec3 d){ return dot(d, uGalNormal); }
float sky_lon(vec3 d){ return atan(dot(d, uGalEast), dot(d, uGalCenter)); }

// Disc surface brightness from inside: thin and thick exponential discs in
// latitude, brightening toward the centre in longitude. Their peak sum bounds
// the acceptance gate for compact sources and remnants.
const float SKY_THICK_STRENGTH = 0.45;

float sky_bandProfile(vec3 d){
	float b = abs(sky_sinb(d));
	float thin = exp(-b / max(uBandScaleH, 1e-3));
	// A broad halo around the ridge, or the band reads as a painted stripe.
	float thick = exp(-b / max(uBandScaleH * 5.0, 1e-3)) * SKY_THICK_STRENGTH;
	float l = sky_lon(d);
	float toward = 0.35 + 0.65 * exp(-abs(l) / 1.15);
	return (thin + thick) * toward;
}

// The gas profile: a much smaller scale height than the stars, for everything that
// traces gas (synchrotron, 21 cm, dust, the π⁰ ridge). On the stellar profile the
// radio sky becomes a flat wash under the log stretch.
float sky_gasProfile(vec3 d){
	float b = abs(sky_sinb(d));
	float core = exp(-b / max(uBandScaleH * 0.9, 1e-3));
	float halo = exp(-b / max(uBandScaleH * 4.5, 1e-3)) * 0.07;
	float l = sky_lon(d);
	return (core + halo) * (0.4 + 0.6 * exp(-abs(l) / 1.2));
}

// The bulge: a flattened spheroid around the centre direction, wider in
// longitude than in latitude, as a bar seen from inside the disc must be.
float sky_bulgeProfile(vec3 d){
	float b = sky_sinb(d);
	float l = sky_lon(d);
	float q = (l * l) / (uBulgeSize * uBulgeSize)
	        + (b * b) / (uBulgeSize * uBulgeSize * 0.16);
	return exp(-q);
}

// Two-armed spiral modulation in longitude. Cheap, and it keeps the H II
// regions and the young stars from being spread evenly along the band.
float sky_arms(vec3 d){
	return 0.55 + 0.45 * sin(2.0 * sky_lon(d) + 1.1);
}

// ---- dust: optical depth along the ray. Its scale height is ~1/3 of the stars',
// so the lane is a clean dark stripe; the fBm makes dark nebulae.
float sky_dustTau(vec3 d){
	float b = abs(sky_sinb(d));
	float lane = exp(-b / max(uBandScaleH * 0.34, 1e-3));
	// ("patch" is a reserved word in GLSL — tessellation. It compiles nowhere.)
	float veil = sky_fbm(d * 5.5, 4);
	veil = pow(clamp(veil * 1.55 - 0.25, 0.0, 1.0), 1.6);
	float clumps = pow(clamp(sky_fbm(d * 17.0 + 41.0, 3) * 1.7 - 0.45, 0.0, 1.0), 2.0);
	// τ of order 1, not 5, or the lane cancels the band where it is brightest.
	return uDust * lane * (0.55 * veil + 1.15 * clumps) * 0.95;
}

// Extinction as a multiplier: chromatic in the visible (reddening), one coefficient
// elsewhere.
vec3 sky_extinction(float tau){
	if (uVisibleBand > 0.5) return exp(-tau * vec3(0.78, 1.0, 1.38));
	return vec3(exp(-tau * uExtCoef));
}

// ---- cube cells: direction → face and face coordinates in [-1, 1]. No pole
// collapse, no seam.
void sky_cube(vec3 d, out float face, out vec2 fc){
	vec3 a = abs(d);
	if (a.x >= a.y && a.x >= a.z) { face = d.x > 0.0 ? 0.0 : 1.0; fc = vec2(d.y, d.z) / a.x; }
	else if (a.y >= a.z)          { face = d.y > 0.0 ? 2.0 : 3.0; fc = vec2(d.z, d.x) / a.y; }
	else                          { face = d.z > 0.0 ? 4.0 : 5.0; fc = vec2(d.x, d.y) / a.z; }
}
vec3 sky_uncube(float face, vec2 fc){
	if (face < 0.5) return normalize(vec3( 1.0, fc.x, fc.y));
	if (face < 1.5) return normalize(vec3(-1.0, fc.x, fc.y));
	if (face < 2.5) return normalize(vec3(fc.y,  1.0, fc.x));
	if (face < 3.5) return normalize(vec3(fc.y, -1.0, fc.x));
	if (face < 4.5) return normalize(vec3(fc.x, fc.y,  1.0));
	return normalize(vec3(fc.x, fc.y, -1.0));
}

// Equiangular warp (tan(g·π/4)): solid angle per cell within 1.30, the residual
// corrected in the existence probability.
vec2 sky_toGrid(vec2 fc){ return atan(fc) * (4.0 / SKY_PI); }
vec2 sky_fromGrid(vec2 g){ return tan(g * (SKY_PI / 4.0)); }

// Residual solid angle per unit grid area, normalised to 1 at the face centre.
float sky_cellWeight(vec2 fc){
	float s = 1.0 + fc.x * fc.x + fc.y * fc.y;
	return (1.0 + fc.x * fc.x) * (1.0 + fc.y * fc.y) / (s * sqrt(s));
}

// Neighbour offsets (x0, y0, x1, y1) whose sources can lie within `reach` radians
// of a ray at fractional cell position f. The equiangular map spans at least π/6
// radians per grid unit (its smallest singular value, at a face corner); 0.9 covers
// chord and tangent-projection slack. Skipped cells only held rejected sources.
ivec4 sky_neighbours(vec2 f, float cells, float reach){
	if (uSkyExhaustive) return ivec4(-1, -1, 1, 1);
	float span = reach * cells * (3.0 / SKY_PI) / 0.9;
	return ivec4(f.x < span ? -1 : 0, f.y < span ? -1 : 0,
	             1.0 - f.x < span ? 1 : 0, 1.0 - f.y < span ? 1 : 0);
}

// ---- stellar temperature, weighted for a magnitude-limited sample (mostly B/A
// stars and distant giants), not the IMF.
float sky_starTemp(float u_in, float tier){
	// Bright tiers skew hotter still: at a fixed apparent magnitude the brightest
	// entries are drawn from a larger volume, so the bias compounds.
	float u = clamp(u_in - 0.10 * (2.0 - min(tier, 2.0)) * 0.5, 0.0, 0.9999);
	if (u < 0.020) return mix(20000.0, SKY_STAR_MAX_TEMP, u / 0.020);  // O / early B
	if (u < 0.300) return mix( 9000.0, 20000.0, (u - 0.020) / 0.280);  // B / A
	if (u < 0.550) return mix( 6500.0,  9000.0, (u - 0.300) / 0.250);  // A / F
	if (u < 0.720) return mix( 5200.0,  6500.0, (u - 0.550) / 0.170);  // F / G
	if (u < 0.880) return mix( 3900.0,  5200.0, (u - 0.720) / 0.160);  // K
	return              mix( 3000.0,  3900.0, (u - 0.880) / 0.120);    // M giants
}

// ---- point layer. The PSF lives in the image plane: the star's offset is solved
// in pixels, J p = (sdir − dir) by least squares (2x2 normal equations), and the
// PSF is a fixed Gaussian in p. Normalised through J, L = F·G(p)/w², so the peak
// rises as μ and a lensed star stays a point (docs/physics/sky.md). Core plus a
// faint halo, area-normalised together.
float sky_psf(vec2 p){
	float invS2 = 1.0 / (uPsfPx * uPsfPx);
	float r2s = dot(p, p) * invS2;
	float core = exp(-0.5 * r2s);
	float halo = exp((-0.5 / 9.0) * r2s) * (1.0 / 9.0);
	return (0.86 * core + 0.14 * halo) * (invS2 * (1.0 / 6.2831853));
}

// Four diffraction spikes on the brightest stars: an instrument signature, straight
// and screen-aligned since they live in pixel space.
float sky_spike(vec2 p){
	if (uSpikes < 0.01) return 0.0;
	float s = uPsfPx * 1.3;
	float invS2 = 1.0 / (s * s);
	float inv13S = 1.0 / (s * 13.0);
	float arm = exp(-0.5 * p.y * p.y * invS2 - abs(p.x) * inv13S)
	          + exp(-0.5 * p.x * p.x * invS2 - abs(p.y) * inv13S);
	return arm * uSpikes * (0.016 / 6.2831853) / (uPsfPx * uPsfPx);
}

// Squared grid-coordinate distance upper bound for a given chord-distance bound.
// Each cube face on the unit sphere is geodesically convex with singular value >= pi/6
// rad/grid-unit, so |dg| <= (6/pi) * theta; 0.82 covers chord-to-arc and projection slack.
const float SKY_GRID_BOUND2 = (6.0 / SKY_PI) * (6.0 / SKY_PI) / (0.82 * 0.82);

// Fine and coarse grid-coordinate radii covered by uSkyCellMask (must match sky_accel_build.glsl).
const float SKY_MASK_R = 0.010;
const float SKY_MASK_R2 = SKY_MASK_R * SKY_MASK_R;
const float SKY_MASK_R_COARSE = 0.12;
const float SKY_MASK_R2_COARSE = SKY_MASK_R_COARSE * SKY_MASK_R_COARSE;

void sky_clusterCell(vec3 dir, float face, vec2 g, vec2 cell, vec2 cc,
                     bool isOpen, float invCells, float baseRad, float seed,
                     inout float boost, inout float bias){
	if (!uSkyExhaustive && (abs(cc.x - cell.x) > 1.0 || abs(cc.y - cell.y) > 1.0)) return;
	vec3 h = sky_hash33(vec3(cc + 0.5, seed));
	if (h.x > 0.16) return;

	float rad = baseRad * (0.5 + h.x * 3.0);
	float rad2 = rad * rad;
	vec2 sg = (cc + h.yz) * invCells * 2.0 - 1.0;
	vec2 dg = sg - g;
	if (!uSkyExhaustive && dot(dg, dg) > 50.0 * rad2 * SKY_GRID_BOUND2) return;
	vec3 cdir = sky_uncube(face, sky_fromGrid(sg));
	vec3 dd = dir - cdir;
	float d2 = dot(dd, dd);
	// Beyond 50 rad^2, 14*exp(-25) < 2e-10, below fp32 ulp of (1.0 + boost).
	if (!uSkyExhaustive && d2 > 50.0 * rad2) return;
	// open clusters live in the disc; globulars deliberately do not
	float gate = isOpen ? sky_bandProfile(cdir) : 1.0;
	float w = exp(-0.5 * d2 / rad2) * gate;
	boost += w * (isOpen ? 7.0 : 14.0);
	// globulars are metal-poor and old: push the temperature draw toward
	// the K/M end. Open clusters are the reverse, and much more so.
	bias += w * (isOpen ? -0.34 : 0.28);
}

// ---- clusters: open (young, blue, loose, in the plane) and globular (old, red,
// tight, in the halo). Returns (density multiplier, temperature bias) for the star loop.
vec2 sky_clusterField(vec3 dir, float face, vec2 g){
	float boost = 0.0;
	float bias = 0.0;
	if (!uSkyExhaustive && uSkyMaskReady) {
		ivec2 tile = ivec2(clamp(floor((g * 0.5 + 0.5) * 128.0), vec2(0.0), vec2(127.0)));
		ivec2 fOff = ivec2(int(mod(face, 3.0)), int(floor(face / 3.0))) * 128;
		ivec2 basePx = ivec2((fOff.x + tile.x) * 2, fOff.y + tile.y);
		uvec4 cg = uvec4(round(texelFetch(uSkyClusterTex, basePx, 0) * 255.0));
		uvec4 co = uvec4(round(texelFetch(uSkyClusterTex, basePx + ivec2(1, 0), 0) * 255.0));
		if (cg.x == 0u && co.x == 0u) return vec2(0.0);
		if (cg.x > 0u) {
			float seed = face * 31.0;
			vec2 cell = floor((g * 0.5 + 0.5) * 7.0);
			if (cg.x == 255u) {
				for (int oy = -1; oy <= 1; oy++) {
					for (int ox = -1; ox <= 1; ox++) {
						vec2 cc = cell + vec2(float(ox), float(oy));
						if (cc.x < 0.0 || cc.y < 0.0 || cc.x >= 7.0 || cc.y >= 7.0) continue;
						sky_clusterCell(dir, face, g, cell, cc, false, 1.0 / 7.0, 0.020, seed, boost, bias);
					}
				}
			} else {
				uint k0 = cg.x - 1u;
				sky_clusterCell(dir, face, g, cell, vec2(float(k0 % 7u), float(k0 / 7u)), false, 1.0 / 7.0, 0.020, seed, boost, bias);
				if (cg.y > 0u) {
					uint k1 = cg.y - 1u;
					sky_clusterCell(dir, face, g, cell, vec2(float(k1 % 7u), float(k1 / 7u)), false, 1.0 / 7.0, 0.020, seed, boost, bias);
					if (cg.z > 0u) {
						uint k2 = cg.z - 1u;
						sky_clusterCell(dir, face, g, cell, vec2(float(k2 % 7u), float(k2 / 7u)), false, 1.0 / 7.0, 0.020, seed, boost, bias);
						if (cg.w > 0u) {
							uint k3 = cg.w - 1u;
							sky_clusterCell(dir, face, g, cell, vec2(float(k3 % 7u), float(k3 / 7u)), false, 1.0 / 7.0, 0.020, seed, boost, bias);
						}
					}
				}
			}
		}
		if (co.x > 0u) {
			float seed = face * 31.0 + 91.7;
			vec2 cell = floor((g * 0.5 + 0.5) * 11.0);
			if (co.x == 255u) {
				for (int oy = -1; oy <= 1; oy++) {
					for (int ox = -1; ox <= 1; ox++) {
						vec2 cc = cell + vec2(float(ox), float(oy));
						if (cc.x < 0.0 || cc.y < 0.0 || cc.x >= 11.0 || cc.y >= 11.0) continue;
						sky_clusterCell(dir, face, g, cell, cc, true, 1.0 / 11.0, 0.035, seed, boost, bias);
					}
				}
			} else {
				uint k0 = co.x - 1u;
				sky_clusterCell(dir, face, g, cell, vec2(float(k0 % 11u), float(k0 / 11u)), true, 1.0 / 11.0, 0.035, seed, boost, bias);
				if (co.y > 0u) {
					uint k1 = co.y - 1u;
					sky_clusterCell(dir, face, g, cell, vec2(float(k1 % 11u), float(k1 / 11u)), true, 1.0 / 11.0, 0.035, seed, boost, bias);
					if (co.z > 0u) {
						uint k2 = co.z - 1u;
						sky_clusterCell(dir, face, g, cell, vec2(float(k2 % 11u), float(k2 / 11u)), true, 1.0 / 11.0, 0.035, seed, boost, bias);
						if (co.w > 0u) {
							uint k3 = co.w - 1u;
							sky_clusterCell(dir, face, g, cell, vec2(float(k3 % 11u), float(k3 / 11u)), true, 1.0 / 11.0, 0.035, seed, boost, bias);
						}
					}
				}
			}
		}
		return vec2(boost, bias);
	}
	for (int i = 0; i < 2; i++) {
		bool isOpen = i == 1;                     // 0 = globular, 1 = open
		float open = float(i);
		float cells = isOpen ? 11.0 : 7.0;
		float invCells = isOpen ? (1.0 / 11.0) : (1.0 / 7.0);
		float baseRad = isOpen ? 0.035 : 0.020;
		float seed = face * 31.0 + open * 91.7;
		vec2 cell = floor((g * 0.5 + 0.5) * cells);

		for (int oy = -1; oy <= 1; oy++) {
			for (int ox = -1; ox <= 1; ox++) {
				vec2 cc = cell + vec2(float(ox), float(oy));
				if (cc.x < 0.0 || cc.y < 0.0 || cc.x >= cells || cc.y >= cells) continue;
				sky_clusterCell(dir, face, g, cell, cc, isOpen, invCells, baseRad, seed, boost, bias);
			}
		}
	}
	return vec2(boost, bias);
}

// ---- extended and compact populations. Galaxies are isotropic and seen through
// the whole dust column (the zone of avoidance, and its absence in the IR).
// Extended, so evaluated in source angle; the width clamp to the pixel filter
// makes an unresolved one behave as a point.
float sky_galaxies(vec3 dir, float face, vec2 fc, vec2 g, float w2){
	float acc = 0.0;
	float cells = 9.0;
	float pixSig = uPsfPx * sqrt(w2);
	vec2 cellPos = (g * 0.5 + 0.5) * cells;
	vec2 cell = floor(cellPos);
	// The widest galaxy (2.82e-3 rad) bounds the r2 > 30 sig2 reject below.
	float maxRad = sqrt(30.0) * max(2.82e-3, pixSig);
	ivec4 nb = sky_neighbours(cellPos - cell, cells, maxRad);
	float gridMax2 = maxRad * maxRad * SKY_GRID_BOUND2;
	float acceptLim = 0.30 * uGalaxies;

	for (int oy = nb.y; oy <= nb.w; oy++) {
		for (int ox = nb.x; ox <= nb.z; ox++) {
			vec2 cc = cell + vec2(float(ox), float(oy));
			if (cc.x < 0.0 || cc.y < 0.0 || cc.x >= cells || cc.y >= cells) continue;
			vec3 h  = sky_hash33(vec3(cc + 0.5, face * 17.0 + 3.7));
			if (h.x > acceptLim) continue;
			vec2 sg = (cc + h.yz) * (2.0 / 9.0) - 1.0;
			vec2 dg = sg - g;
			if (!uSkyExhaustive && dot(dg, dg) > gridMax2) continue;
			vec3 h2 = sky_hash33(vec3(cc + 0.5, face * 17.0 + 57.1));

			vec3 gdir = sky_uncube(face, sky_fromGrid(sg));
			// a few big ones, many small
			float ang = 2.2e-4 + 2.6e-3 * (h2.x * h2.x * h2.x);
			float sig = max(ang, pixSig);
			float sig2 = sig * sig;
			vec3 dd = dir - gdir;
			float r2 = dot(dd, dd);
			if (r2 > 30.0 * sig2) continue;
			float flux = uStarFlux * 0.15 * (0.25 + h2.y);
			acc += flux * exp(-0.5 * r2 / sig2) / (6.2831853 * sig2);
		}
	}
	return acc;
}

// Compact non-thermal sources (pulsars, XRBs, blazars), in pixel space like stars.
// "plane" gates onto the disc; blazars are extragalactic, so 0.
float sky_compact(vec3 dir, vec3 ddx, vec3 ddy, float ga, float gb, float gc,
                  float gdet, float w2, float reach, float face, vec2 fc, vec2 g, float cells, float seed,
                  float plane, float accept, float flux){
	float acc = 0.0;
	vec2 cellPos = (g * 0.5 + 0.5) * cells;
	vec2 cell = floor(cellPos);
	ivec4 nb = sky_neighbours(cellPos - cell, cells, reach);
	float maxAccept = accept * (1.0 + SKY_THICK_STRENGTH * plane);
	float deltaMax2 = 400.0 * w2 * uPsfPx * uPsfPx;
	float gridMax2 = reach * reach * SKY_GRID_BOUND2;
	float invGdet = 1.0 / gdet;
	float invCells2 = 2.0 / cells;
	float invW2 = 1.0 / w2;

	for (int oy = nb.y; oy <= nb.w; oy++) {
		for (int ox = nb.x; ox <= nb.z; ox++) {
			vec2 cc = cell + vec2(float(ox), float(oy));
			if (cc.x < 0.0 || cc.y < 0.0 || cc.x >= cells || cc.y >= cells) continue;
			vec3 h = sky_hash33(vec3(cc + 0.5, face * 23.0 + seed));
			if (h.x > maxAccept) continue;
			vec2 sg = (cc + h.yz) * invCells2 - 1.0;
			vec2 dg = sg - g;
			if (!uSkyExhaustive && dot(dg, dg) > gridMax2) continue;
			vec3 sdir = sky_uncube(face, sky_fromGrid(sg));
			vec3 delta = sdir - dir;
			if (dot(delta, delta) > deltaMax2) continue;
			if (plane > 0.5 && h.x > accept * sky_bandProfile(sdir)) continue;

			float pu = dot(ddx, delta);
			float pv = dot(ddy, delta);
			vec2 p = vec2(gc * pu - gb * pv, ga * pv - gb * pu) * invGdet;
			if (dot(p, p) > 64.0) continue;

			// Same flux normalisation as a star: the 1/w2 is what makes these
			// brighten under lensing instead of just moving.
			acc += point_flux(flux * (0.3 + 2.4 * h.x / max(accept, 1e-4)) * invW2) * sky_psf(p);
		}
	}
	return acc;
}

// Supernova remnants: annuli (limb-brightened shells), in source angle.
float sky_snr(vec3 dir, float face, vec2 fc, vec2 g, float w2){
	float shellAcc = 0.0;
	float cells = 6.0;
	float pixSig = uPsfPx * sqrt(w2);
	float maxThick = max(0.055 * 0.22, pixSig);
	vec2 cellPos = (g * 0.5 + 0.5) * cells;
	vec2 cell = floor(cellPos);
	// Beyond e^2 = 40, exp(-20) = 2e-9, well below 8-bit / HDR log stretch noise.
	ivec4 nb = sky_neighbours(cellPos - cell, cells, 0.055 + sqrt(40.0) * maxThick);

	for (int oy = nb.y; oy <= nb.w; oy++) {
		for (int ox = nb.x; ox <= nb.z; ox++) {
			vec2 cc = cell + vec2(float(ox), float(oy));
			if (cc.x < 0.0 || cc.y < 0.0 || cc.x >= cells || cc.y >= cells) continue;
			vec3 h = sky_hash33(vec3(cc + 0.5, face * 11.0 + 77.3));
			if (h.x > 0.22 * (1.0 + SKY_THICK_STRENGTH)) continue;
			float rad = 0.010 + 0.045 * h.x * (1.0 / 0.22);
			float thick = max(rad * 0.22, pixSig);
			float maxD = rad + sqrt(40.0) * thick;
			vec2 sg = (cc + h.yz) * (2.0 / 6.0) - 1.0;
			vec2 dg = sg - g;
			if (!uSkyExhaustive && dot(dg, dg) > maxD * maxD * SKY_GRID_BOUND2) continue;
			vec3 sdir = sky_uncube(face, sky_fromGrid(sg));
			float d = length(dir - sdir);
			float e = (d - rad) / thick;
			float e2 = e * e;
			if (!uSkyExhaustive && e2 > 40.0) continue;
			if (h.x > 0.22 * sky_bandProfile(sdir)) continue;

			shellAcc += exp(-0.5 * e2);
		}
	}
	if (shellAcc <= 0.0) return 0.0;
	return shellAcc * (0.6 + 0.8 * sky_fbm(dir * 40.0, 3)) * 0.55;
}

// ---- footprint-independent layers. Diffuse emission and dust ignore the pixel
// Jacobian (docs/physics/sky.md), so they depend on rest-frame direction alone and
// render/sky_cache.gd may sample them from a per-direction cache.

// Dust optical depth, only where something in this band consumes it (not radio or gamma).
float sky_tau(vec3 dir){
	float wEps = uVisibleBand > 0.5 ? SKY_W_EPS_VIS : SKY_W_EPS_LOG;
	if (uVisibleBand > 0.5 || uExtCoef > wEps || uwDustEm > wEps
	    || uwRefl > wEps || uwXrayBg > wEps) return sky_dustTau(dir);
	return 0.0;
}

// Adds the diffuse emission to `total` term by term, behind dust extinction `ext`.
vec3 sky_diffuseAdd(vec3 total_in, vec3 dir, float tau, vec3 ext){
	vec3 total = total_in;
	float wEps = uVisibleBand > 0.5 ? SKY_W_EPS_VIS : SKY_W_EPS_LOG;
	float band  = sky_bandProfile(dir);
	float bulge = sky_bulgeProfile(dir);

	// ---- unresolved starlight: the galactic band itself, behind the same dust.
	float glow = uGlow * band * 0.30;
	total += sky_emit(vec3(0.62, 0.66, 0.85), uwGlow, glow) * ext;

	// The bulge is older and redder than the disc, and it sits behind more dust.
	float bul = uBulge * bulge * 0.22;
	total += sky_emit(vec3(1.00, 0.78, 0.52), uwBulge, bul) * ext * ext;

	// ---- nebulae. H II regions follow the arms; red from H-alpha; absent in X-ray
	// and gamma.
	if (uwHii > wEps) {
		float arms = sky_arms(dir);
		float hiiN = pow(clamp(sky_fbm(dir * 7.3 + 5.0, 4) * 1.9 - 0.62, 0.0, 1.0), 2.1);
		float hii  = uHii * hiiN * band * arms * 0.42;
		total += sky_emit(vec3(1.00, 0.20, 0.26), uwHii, hii) * ext;
	}

	// Reflection nebulae: scattered starlight, blue, only where dust and a hot star meet.
	if (uwRefl > wEps) {
		float reflN = pow(clamp(sky_fbm(dir * 9.1 + 71.0, 3) * 1.8 - 0.70, 0.0, 1.0), 2.0);
		float refl  = uRefl * reflN * clamp(tau, 0.0, 1.4) * band * 0.26;
		total += sky_emit(vec3(0.34, 0.50, 1.00), uwRefl, refl) * ext;
	}

	// ---- non-thermal sky. The remap's log stretch spans ~0.002–0.7, so profiles are
	// sharpened and floors kept small, or the band collapses into a flat wash.
	// The gas column feeds synchrotron and 21 cm.
	float gas = 0.0;
	if (uwSynch > wEps || uwH21 > wEps) gas = sky_gasProfile(dir);

	// Synchrotron: the plane plus a thin North Polar Spur arc.
	if (uwSynch > wEps) {
		float sloop = exp(-pow(abs(length(dir - normalize(uGalNormal * 0.55 + uGalCenter * 0.83)) - 0.62) * 13.0, 2.0));
		float synch = (gas * 2.6 + sloop * 0.30 + 0.0015) * (0.55 + 0.90 * sky_fbm(dir * 3.1, 3));
		total += sky_emit(vec3(0.0), uwSynch, synch * 0.26);
	}

	// Neutral hydrogen, 21 cm: diffuse, filamentary, and everywhere along the plane.
	if (uwH21 > wEps) {
		float h21 = gas * (0.45 + 1.05 * sky_fbm(dir * 6.0 + 31.0, 4));
		total += sky_emit(vec3(0.0), uwH21, h21 * 0.30);
	}

	// The CMB: a uniform floor plus the observer's dipole, kept below the galactic dust.
	// The fBm stands in for 10⁻⁵ anisotropies, exaggerated just enough to avoid a flat fill.
	if (uwCmb > wEps) {
		float dipole = 1.0 + 0.16 * dot(dir, uGalEast);
		float aniso  = 1.0 + 0.22 * (sky_fbm(dir * 12.0 + 3.0, 3) - 0.5);
		total += sky_emit(vec3(0.0), uwCmb, dipole * aniso * 0.06);
	}

	// Thermal dust emission uses the same τ that darkens the visible, so IR lanes land
	// on the dark ones.
	if (uwDustEm > wEps) total += sky_emit(vec3(0.0), uwDustEm, tau * 0.65);

	// π⁰ decay: a thin ridge on the gas column; the gamma sky is nearly empty elsewhere.
	if (uwPion > wEps) {
		float ridge = exp(-abs(sky_sinb(dir)) / max(uBandScaleH * 0.40, 1e-3));
		total += sky_emit(vec3(0.0), uwPion, ridge * 0.45 + 0.0012);
	}

	// Soft X-ray background, shadowed by cold gas (as in ROSAT).
	if (uwXrayBg > wEps) {
		float xbg = (0.55 + 0.35 * sky_fbm(dir * 2.6 + 9.0, 3)) * exp(-tau * 1.4);
		total += sky_emit(vec3(0.0), uwXrayBg, xbg * 0.12);
	}

	return total;
}

// Texel centres sit on face edges, so bilinear filtering never crosses a face.
vec2 sky_cacheUV(float face, vec2 g){
	float n = uSkyCacheFace;
	vec2 origin = vec2(mod(face, 3.0), floor(face / 3.0)) * n;
	return (origin + 0.5 + (g * 0.5 + 0.5) * (n - 1.0)) / vec2(3.0 * n, 2.0 * n);
}


// skyRadianceD / skyRadiance
//   dir      outgoing ray direction, normalised (after lensing)
//   ddx,ddy  its screen derivatives: their cross product is the pixel's source
//            solid angle, and the pair carries the anisotropy
//   D        the observer's Doppler factor (sky_doppler), 1.0 with no boost
vec3 skyRadianceD(vec3 dir, vec3 ddx_in, vec3 ddy_in, float D){
	if (uSkyGain <= 0.0) return vec3(0.0);
	// The intergalactic environment leaves visible emission to the scene's galaxies.
	if (uVisibleBand > 0.5 && uStarDensity == 0.0 && uGlow == 0.0 && uBulge == 0.0
	    && uHii == 0.0 && uRefl == 0.0 && uGalaxies == 0.0) return vec3(0.0);
	vec3 total = vec3(0.0);
	vec3 ddx = ddx_in;
	vec3 ddy = ddy_in;

	// Cull threshold for this band's component weights - see SKY_W_EPS_VIS.
	float wEps = uVisibleBand > 0.5 ? SKY_W_EPS_VIS : SKY_W_EPS_LOG;

	// Source solid angle per pixel, clamped by scaling the basis so J stays consistent.
	// The lower cap bounds magnification at ~1000×; the upper stops rays that wind the
	// photon sphere (where the derivative is noise) from blowing up the ring.
	float w2 = max(length(cross(ddx, ddy)), SKY_1E_16);
	float pix2 = max(uPixAngle * uPixAngle, SKY_1E_16);
	float s = 1.0;
	if (w2 < pix2 * 1.0e-3) s = sqrt(pix2 * 1.0e-3 / w2);
	if (w2 > pix2 * 144.0)  s = sqrt(pix2 * 144.0 / w2);
	ddx *= s; ddy *= s; w2 *= s * s;

	// Normal equations for the least-squares pixel offset, hoisted out of the
	// star loop: p = (JtJ)^-1 Jt delta.
	float ga = dot(ddx, ddx);
	float gb = dot(ddx, ddy);
	float gc = dot(ddy, ddy);
	float gdet = max(ga * gc - gb * gb, SKY_1E_24);

	// Characteristic source-plane radius of the PSF, used only to decide which
	// tiers are still resolvable as points.
	float sigma = uPsfPx * sqrt(w2);

	// The cube cell decomposition, once: every population walks up to a 3x3
	// neighbourhood on the same face and differs only in cell count.
	float face;
	vec2 fc;
	sky_cube(dir, face, fc);
	vec2 g = sky_toGrid(fc);                      // [-1,1] on this face

	bool cached = uSkyCacheFace > 0.5 && w2 >= pix2 * SKY_CACHE_MIN_W2;
	vec4 diffuse = cached ? textureLod(uSkyCache, sky_cacheUV(face, g), 0.0) : vec4(0.0);
	float tau = cached ? diffuse.a : sky_tau(dir);
	vec3 ext = sky_extinction(tau);

	// A source farther than `reach` fails the footprint reject. The pixel-offset
	// reject gives a tighter bound, |p| >= |P delta| / sigma_max(J), when J is
	// invertible and its plane is nearly tangent (so |P delta| tracks the angle).
	float reach = 20.0 * uPsfPx * sqrt(w2);
	vec3 jn = cross(ddx, ddy);
	if (ga * gc - gb * gb > SKY_1E_24 && abs(dot(jn, dir)) > 0.99 * length(jn)) {
		float lmax = 0.5 * (ga + gc) + sqrt(0.25 * (ga - gc) * (ga - gc) + gb * gb);
		reach = min(reach, 8.0 * sqrt(lmax));
	}

	float gridReach2 = reach * reach * SKY_GRID_BOUND2;
	bool maskAvail = !uSkyExhaustive && uSkyMaskReady;
	bool useCellMask = maskAvail && gridReach2 <= SKY_MASK_R2;
	bool useCoarseMask = maskAvail && !useCellMask && gridReach2 <= SKY_MASK_R2_COARSE;
	bool needMask = useCellMask || useCoarseMask
		|| (maskAvail && ((uwGalaxies > wEps && uGalaxies > 0.0 && sigma <= 2.82e-3)
			|| (uwSnr > wEps && sigma <= 0.055 * 0.22)));
	uvec4 cm = uvec4(0xFFu, 0xFFu, 0u, 0u);
	if (needMask) {
		ivec2 mTile = ivec2(clamp(floor((g * 0.5 + 0.5) * 512.0), vec2(0.0), vec2(511.0)));
		ivec2 mOff = ivec2(int(mod(face, 3.0)), int(floor(face / 3.0))) * 512;
		cm = uvec4(round(texelFetch(uSkyCellMask, mOff + mTile, 0) * 255.0));
	}

	// In X-ray and gamma every procedural star (T <= 34000 K) reaches
	// sky_starBand's e^-80 floor. Even after the 1e-16 footprint floor,
	// PSF and beaming up to 32^4, that energy is below the HDR precision.
	// When uFirstTier >= SKY_TIERS (e.g. visible-band Hipparcos scenes), no procedural
	// tiers execute, so skip sky_clusterField and sky_bandProfile completely.
	if (uFirstTier < SKY_TIERS && uStarDensity > 0.0 && uStarGain > 0.0
	    && (uSkyExhaustive || uVisibleBand > 0.5 || uTheta < 100.0 * SKY_STAR_MAX_TEMP || D > 32.0)) {
		uint firstMask = (~((1u << uint(max(uFirstTier, 0))) - 1u)) & 0x3Fu;
		uint starBits = useCellMask ? (cm.x & firstMask)
			: (useCoarseMask ? ((((cm.y >> 3u) & 7u) | 0x38u) & firstMask) : firstMask);
		// Tier 5 (128 cells) is the first to crossfade into diffuse at sigma > 0.7 * pi/256 = 0.00859.
		if (starBits != 0u || sigma >= 0.0085) {
		// ---- stars, crowding toward the plane. Density stays live: interpolating it
		// would move the acceptance threshold and add or remove individual stars.
		float invGdet = 1.0 / gdet;
		float invW2 = 1.0 / w2;
		float deltaMax2 = 400.0 * w2 * uPsfPx * uPsfPx;
		const float TIER_CELLS[6] = float[6](4.0, 8.0, 16.0, 32.0, 64.0, 128.0);
		const float TIER_FLUX[6]  = float[6](1.0, 0.398, 0.158404, 0.063044792, 0.025091827, 0.009986547);
		vec2 clus = sky_clusterField(dir, face, g);
		float density = uStarDensity * (1.0 + uPlaneConc * sky_bandProfile(dir) + clus.x);
		// The equiangular cell weight peaks at the face centre. Leave room for fp32 rounding.
		float maxAccept = density * 0.62 * 1.000001;
		if (useCellMask) {
			if (maxAccept < float(cm.z) * (1.0 / 255.0)) starBits &= ~32u;
			if (maxAccept < float(cm.w) * (1.0 / 255.0)) starBits &= ~16u;
		}
		float logNuRatio3 = uVisibleBand > 0.5 ? 0.0 : log(uNuRatio3);
		for (int t = 0; t < SKY_TIERS; t++) {
			if (t < uFirstTier) continue;
			float tier  = float(t);
			float cells = TIER_CELLS[t];                // cells per face edge
			float invCells2 = 2.0 / cells;
			// Angular size of one cell. Tier k has 4x the cells and 1/2.512 the flux of
			// tier k-1: one magnitude bin per tier, N(<m) ~ 10^(0.6m) for free.
			float cellAng = (SKY_PI * 0.5) / cells;
			float flux    = uStarFlux * TIER_FLUX[t];

			// Points while the cell is wider than the PSF, otherwise mean surface brightness.
			// The crossfade conserves flux, and since w shrinks under magnification the ring
			// resolves deeper into the luminosity function. (Reversed edges: see sky_hermite.)
			float diffuseMix = sky_hermite(cellAng * 2.2, cellAng * 0.7, sigma);
			diffuseMix = 1.0 - diffuseMix;

			if (diffuseMix < 0.999 && (starBits & (1u << uint(t))) != 0u) {
				vec2 cellPos = (g * 0.5 + 0.5) * cells;
				vec2 cell = floor(cellPos);
				ivec4 nb = sky_neighbours(cellPos - cell, cells, reach);
				float keyZ = face * 64.0 + tier * 7.31;
				float pointGain = uStarGain * (1.0 - diffuseMix) * invW2;
				bool hasSpike = t == 0;
				for (int oy = nb.y; oy <= nb.w; oy++) {
					for (int ox = nb.x; ox <= nb.z; ox++) {
						vec2 cc = cell + vec2(float(ox), float(oy));
						// Off-face cells belong to the neighbouring face.
						if (cc.x < 0.0 || cc.y < 0.0 || cc.x >= cells || cc.y >= cells) continue;

						vec3 key = vec3(cc + 0.5, keyZ);
						vec3 h   = sky_hash33(key);
						vec2 sg  = (cc + h.xy) * invCells2 - 1.0;     // grid coords of the star
						vec2 dg  = sg - g;
						if (!uSkyExhaustive && dot(dg, dg) > gridReach2) continue;
						vec3 h2  = sky_hash33(key + 19.73);
						if (h2.x > maxAccept) continue;

						vec2 sfc = sky_fromGrid(sg);
						// Clamped: a cell holds one star, so an acceptance above 1 would make the
						// resolved and unresolved branches disagree (by ~100× in a globular).
						float pAccept = min(density * sky_cellWeight(sfc) * 0.62, 1.0);
						if (h2.x > pAccept) continue;

						vec3 sdir = sky_uncube(face, sfc);
						vec3 delta = sdir - dir;
						// Cheap reject before the projection: nothing further than a few
						// footprints away can land inside the kernel.
						if (dot(delta, delta) > deltaMax2) continue;

						// Least-squares offset in pixels.
						float pu = dot(ddx, delta);
						float pv = dot(ddy, delta);
						vec2 p = vec2(gc * pu - gb * pv, ga * pv - gb * pu) * invGdet;
						if (dot(p, p) > 64.0) continue;

						// half a magnitude of scatter within the bin, so the tiers do not
						// read as five discrete brightness classes
						float f = flux * exp2(-1.3287712379549449 * (h.z - 0.5));
						// the cluster bias is what makes an open cluster read blue and a
						// globular read amber, rather than both being a local density bump
						float T = sky_starTemp(clamp(h2.y + clus.y, 0.0, 0.9999), tier);

						// Dividing by w2 is what turns the shrinking footprint into flux
						// amplification: peak radiance rises as mu up to point_flux's knee.
						float psf = sky_psf(p) + (hasSpike ? sky_spike(p) : 0.0);
						float amp = point_flux(f * sky_starBandLog(T, logNuRatio3) * pointGain) * psf;

						total += sky_emit(sky_blackbody(T, D), 1.0, amp);
					}
				}
			}

			// the unresolved remainder of this tier, as surface brightness
			if (diffuseMix > 0.001) {
				float cellOmega = (4.0 * SKY_PI / 6.0) / (cells * cells);
				float meanT = sky_starTemp(0.45, tier);
				// Same clamped acceptance; cellWeight at the ray's cell is close enough.
				float pMean = min(density * sky_cellWeight(fc) * 0.62, 1.0);
				float amp = diffuseMix * pMean * flux / cellOmega
				          * sky_starBandLog(meanT, logNuRatio3) * uStarGain;
				total += sky_emit(sky_blackbody(meanT, D), 1.0, amp);
			}
		}
		}
	}

	total *= ext;
	total = cached ? total + diffuse.rgb : sky_diffuseAdd(total, dir, tau, ext);

	// ---- galaxies and compact sources, behind the full dust column.
	if (uwGalaxies > wEps && uGalaxies > 0.0 && (!maskAvail || sigma > 2.82e-3 || (cm.x & 64u) != 0u)) {
		float gal = sky_galaxies(dir, face, fc, g, w2) * uGalaxies;
		total += sky_emit(vec3(0.86, 0.83, 0.78), uwGalaxies, gal) * ext;
	}

	if (uwSnr > wEps && (!maskAvail || sigma > 0.055 * 0.22 || (cm.x & 128u) != 0u))
		total += sky_emit(vec3(0.0), uwSnr, sky_snr(dir, face, fc, g, w2));

	// Densities for a gamma ridge plus scattered points, and a handful of X-ray
	// binaries. Three 3x3 neighbourhoods: the most expensive part, skipped in the visible.
	float cf = uStarFlux * 0.030;
	if (uwPulsar > wEps && (!useCellMask || (cm.y & 1u) != 0u))
		total += sky_emit(vec3(0.0), uwPulsar,
			sky_compact(dir, ddx, ddy, ga, gb, gc, gdet, w2, reach, face, fc, g, 13.0,  5.0, 1.0, 0.16, cf * 0.6));
	if (uwXrb > wEps && ((!useCellMask && !useCoarseMask) || (useCellMask ? (cm.y & 2u) : (cm.y & 64u)) != 0u))
		total += sky_emit(vec3(0.0), uwXrb,
			sky_compact(dir, ddx, ddy, ga, gb, gc, gdet, w2, reach, face, fc, g,  9.0, 61.0, 1.0, 0.13, cf * 0.9));
	if (uwBlazar > wEps && ((!useCellMask && !useCoarseMask) || (useCellMask ? (cm.y & 4u) : (cm.y & 128u)) != 0u))
		total += sky_emit(vec3(0.0), uwBlazar,
			sky_compact(dir, ddx, ddy, ga, gb, gc, gdet, w2, reach, face, fc, g, 11.0, 29.0, 0.0, 0.05, cf * 0.7));

	return total * uSkyGain;
}

// The unboosted sky (D = 1), for the lens resolve.
vec3 skyRadiance(vec3 dir, vec3 ddx, vec3 ddy){
	return skyRadianceD(dir, ddx, ddy, 1.0);
}

#[compute]
#version 450
// One-time static spatial index for the procedural sky (shaders/sky/sky.gdshaderinc).
// Every sky population hashes strictly from fixed cube-face grid coordinates, independent
// of band, galactic frame, density or camera. Precomputing conservative per-tile overlap
// indices once at startup lets skyRadianceD skip empty layers and cluster cells with
// zero change to the analytic evaluation.
layout(local_size_x = 8, local_size_y = 8) in;

// 1536x1024 (3x2 faces of 512x512):
//   r  bits 0..5: star tiers 0..5 within SKY_MASK_R (fine)
//      bit 6: sky_galaxies candidate; bit 7: sky_snr candidate
//   g  bits 0..2: pulsar, xrb, blazar within SKY_MASK_R (fine)
//      bits 3..5: star tiers 0..2 within SKY_MASK_R_COARSE (for lensed / coarse views)
//      bits 6..7: xrb, blazar within SKY_MASK_R_COARSE
//   b  conservative lower bound on tier-5 h2.x within SKY_MASK_R (floored to 1/255)
//   a  conservative lower bound on tier-4 h2.x within SKY_MASK_R (floored to 1/255)
layout(rgba8, set = 0, binding = 0) uniform restrict writeonly image2D gCellMask;

// 768x256 (3x2 faces of 128x128 tiles, 2 RGBA8 texels per tile):
//   texel (2*tx, ty):     1-based cell indices (1..49) of up to four globular clusters overlapping the tile
//   texel (2*tx + 1, ty): 1-based cell indices (1..121) of up to four open clusters overlapping the tile
//   255 in .x marks overflow (>4 overlapping clusters) and falls back to the 3x3 loop.
layout(rgba8, set = 0, binding = 1) uniform restrict writeonly image2D gCluster;

const float SKY_PI = 3.141592653589793;
const float SKY_THICK_STRENGTH = 0.45;
const float SKY_GRID_BOUND2 = (6.0 / SKY_PI) * (6.0 / SKY_PI) / (0.82 * 0.82);
// Fine and coarse grid-coordinate radii (must match sky.gdshaderinc).
const float SKY_MASK_R = 0.010;
const float SKY_MASK_R2_BUILD = SKY_MASK_R * SKY_MASK_R * 1.02;
const float SKY_MASK_R_COARSE = 0.12;
const float SKY_MASK_R2_COARSE_BUILD = SKY_MASK_R_COARSE * SKY_MASK_R_COARSE * 1.02;

// Evaluates sky_hash33 and returns a conservative upper bound on how far each
// component can shift between compute and fragment shader compilers (FMA / constant
// folding differences in p_in * c amplify through dot(..., + 33.33) and the final
// quadratic fract). Returns 1.0 whenever the intermediate fract could wrap.
float sky_hash33_bounded(vec3 p_in, out vec3 h) {
	vec3 raw = p_in * vec3(0.1031, 0.1030, 0.0973);
	vec3 p = fract(raw);
	vec3 dp = abs(raw) * 2.4e-7 + 1e-7;
	bool rawWrap = any(lessThan(min(p, 1.0 - p), dp + 2e-5));
	float d = dot(p, p.yxz + 33.33);
	vec3 q = p + d;
	h = fract((q.xxy + q.yxx) * q.zyx);
	if (rawWrap) return 1.0;
	float dd = (dp.x + dp.y + dp.z) * 35.0 + abs(d) * 2.4e-7;
	float qmax = max(q.x, max(q.y, q.z));
	return clamp(dd * 4.1 * qmax + qmax * qmax * 1e-6, 5e-4, 1.0);
}

// Minimum squared distance from the tile [gMin, gMax] to the uncertainty box of a
// hashed cell position (cc + hxy +/- eps). If hxy +/- eps crosses 0 or 1, fract()
// can wrap across the cell, so that axis expands to the full cell span [0, 1].
float cell_box_dist2(vec2 cc, vec2 hxy, float eps, float invCells2, vec2 gMin, vec2 gMax) {
	vec2 lo = (cc + hxy - eps) * invCells2 - 1.0;
	vec2 hi = (cc + hxy + eps) * invCells2 - 1.0;
	if (hxy.x - eps <= 0.0 || hxy.x + eps >= 1.0) {
		lo.x = cc.x * invCells2 - 1.0;
		hi.x = (cc.x + 1.0) * invCells2 - 1.0;
	}
	if (hxy.y - eps <= 0.0 || hxy.y + eps >= 1.0) {
		lo.y = cc.y * invCells2 - 1.0;
		hi.y = (cc.y + 1.0) * invCells2 - 1.0;
	}
	vec2 dg = max(vec2(0.0), max(gMin - hi, lo - gMax));
	return dot(dg, dg);
}

vec3 sky_uncube_grid(float face, vec2 g) {
	vec2 fc = tan(g * (SKY_PI * 0.25));
	if (face < 0.5) return normalize(vec3( 1.0, fc.x, fc.y));
	if (face < 1.5) return normalize(vec3(-1.0, fc.x, fc.y));
	if (face < 2.5) return normalize(vec3(fc.y,  1.0, fc.x));
	if (face < 3.5) return normalize(vec3(fc.y, -1.0, fc.x));
	if (face < 4.5) return normalize(vec3(fc.x, fc.y,  1.0));
	return normalize(vec3(fc.x, fc.y, -1.0));
}

bool cluster_overlaps_tile(float face, vec2 cc, vec2 hyz, float eps, float invCells2,
                           float rad, vec2 gMin, vec2 gMax, vec3 dirMid, float rTile) {
	// If hash uncertainty can wrap across [0, 1], fall back to the conservative grid-box bound.
	if (hyz.x - eps <= 0.0 || hyz.x + eps >= 1.0 || hyz.y - eps <= 0.0 || hyz.y + eps >= 1.0) {
		return cell_box_dist2(cc, hyz, eps, invCells2, gMin, gMax) <= 50.0 * rad * rad * SKY_GRID_BOUND2 * 1.02;
	}
	vec3 cdir = sky_uncube_grid(face, (cc + hyz) * invCells2 - 1.0);
	// Max singular value of sky_uncube(sky_fromGrid(g)) on [-1,1]^2 is pi/4.
	float rShift = (SKY_PI * 0.25) * 1.5 * eps * invCells2 + 1e-4;
	return length(dirMid - cdir) <= sqrt(50.0) * rad + rTile + rShift;
}

void push_cluster4(inout uvec4 slots, uint idx) {
	if (slots.x == 255u) return;
	if (slots.x == 0u) slots.x = idx;
	else if (slots.y == 0u) slots.y = idx;
	else if (slots.z == 0u) slots.z = idx;
	else if (slots.w == 0u) slots.w = idx;
	else slots = uvec4(255u, 0u, 0u, 0u);
}

void build_cluster_tile(ivec2 cpx, float face, int ctx, int cty) {
	vec2 gMin = vec2(float(ctx), float(cty)) * (2.0 / 128.0) - 1.0;
	vec2 gMax = vec2(float(ctx + 1), float(cty + 1)) * (2.0 / 128.0) - 1.0;
	vec3 dirMid = sky_uncube_grid(face, 0.5 * (gMin + gMax));
	float rTile = max(
		max(length(sky_uncube_grid(face, vec2(gMin.x, gMin.y)) - dirMid),
		    length(sky_uncube_grid(face, vec2(gMax.x, gMin.y)) - dirMid)),
		max(length(sky_uncube_grid(face, vec2(gMin.x, gMax.y)) - dirMid),
		    length(sky_uncube_grid(face, vec2(gMax.x, gMax.y)) - dirMid))) + 1e-4;

	uvec4 glob = uvec4(0u);
	uvec4 open = uvec4(0u);
	// Globular clusters (7x7 per face, baseRad 0.020)
	{
		float cells = 7.0;
		float invCells2 = 2.0 / 7.0;
		float seed = face * 31.0;
		ivec2 cLo = max(ivec2(floor((gMin * 0.5 + 0.5) * cells)) - 1, ivec2(0));
		ivec2 cHi = min(ivec2(floor((gMax * 0.5 + 0.5) * cells)) + 1, ivec2(6));
		for (int cy = cLo.y; cy <= cHi.y; cy++) {
			for (int cx = cLo.x; cx <= cHi.x; cx++) {
				vec2 cc = vec2(float(cx), float(cy));
				vec3 h;
				float eps = sky_hash33_bounded(vec3(cc + 0.5, seed), h);
				if (h.x - eps > 0.16 && h.x + eps < 1.0) continue;
				float hxMax = (h.x + eps >= 1.0) ? 0.16 : min(h.x + eps, 0.16);
				float rad = 0.020 * (0.5 + hxMax * 3.0);
				if (cluster_overlaps_tile(face, cc, h.yz, eps, invCells2, rad, gMin, gMax, dirMid, rTile)) {
					push_cluster4(glob, uint(cy * 7 + cx + 1));
				}
			}
		}
	}
	// Open clusters (11x11 per face, baseRad 0.035)
	{
		float cells = 11.0;
		float invCells2 = 2.0 / 11.0;
		float seed = face * 31.0 + 91.7;
		ivec2 cLo = max(ivec2(floor((gMin * 0.5 + 0.5) * cells)) - 1, ivec2(0));
		ivec2 cHi = min(ivec2(floor((gMax * 0.5 + 0.5) * cells)) + 1, ivec2(10));
		for (int cy = cLo.y; cy <= cHi.y; cy++) {
			for (int cx = cLo.x; cx <= cHi.x; cx++) {
				vec2 cc = vec2(float(cx), float(cy));
				vec3 h;
				float eps = sky_hash33_bounded(vec3(cc + 0.5, seed), h);
				if (h.x - eps > 0.16 && h.x + eps < 1.0) continue;
				float hxMax = (h.x + eps >= 1.0) ? 0.16 : min(h.x + eps, 0.16);
				float rad = 0.035 * (0.5 + hxMax * 3.0);
				if (cluster_overlaps_tile(face, cc, h.yz, eps, invCells2, rad, gMin, gMax, dirMid, rTile)) {
					push_cluster4(open, uint(cy * 11 + cx + 1));
				}
			}
		}
	}
	ivec2 outPx = ivec2(cpx.x * 2, cpx.y);
	imageStore(gCluster, outPx, vec4(glob) * (1.0 / 255.0));
	imageStore(gCluster, outPx + ivec2(1, 0), vec4(open) * (1.0 / 255.0));
}

// Returns bit 0 if within SKY_MASK_R, bit 1 if within SKY_MASK_R_COARSE.
uint compact_hits(vec2 gMin, vec2 gMax, float face, float cells, float seed, float maxAcc, bool checkCoarse) {
	int ci = int(cells) - 1;
	float invCells2 = 2.0 / cells;
	ivec2 cLo = max(ivec2(floor((gMin * 0.5 + 0.5) * cells)) - 1, ivec2(0));
	ivec2 cHi = min(ivec2(floor((gMax * 0.5 + 0.5) * cells)) + 1, ivec2(ci));
	uint res = 0u;
	for (int cy = cLo.y; cy <= cHi.y; cy++) {
		for (int cx = cLo.x; cx <= cHi.x; cx++) {
			vec2 cc = vec2(float(cx), float(cy));
			vec3 h;
			float eps = sky_hash33_bounded(vec3(cc + 0.5, face * 23.0 + seed), h);
			if (h.x - eps > maxAcc && h.x + eps < 1.0) continue;
			float d2 = cell_box_dist2(cc, h.yz, eps, invCells2, gMin, gMax);
			if (d2 <= SKY_MASK_R2_BUILD) res |= 3u;
			else if (checkCoarse && d2 <= SKY_MASK_R2_COARSE_BUILD) res |= 2u;
		}
	}
	return res;
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= 1536 || px.y >= 1024) return;
	int fx = px.x / 512;
	int fy = px.y / 512;
	float face = float(fy * 3 + fx);
	int tx = px.x - fx * 512;
	int ty = px.y - fy * 512;

	if ((tx & 3) == 0 && (ty & 3) == 0) {
		build_cluster_tile(ivec2(fx * 128 + (tx >> 2), fy * 128 + (ty >> 2)), face, tx >> 2, ty >> 2);
	}

	vec2 gMin = vec2(float(tx), float(ty)) * (2.0 / 512.0) - 1.0;
	vec2 gMax = vec2(float(tx + 1), float(ty + 1)) * (2.0 / 512.0) - 1.0;

	uint rBits = 0u;
	uint gBits = 0u;
	float minH4 = 1.0;
	float minH5 = 1.0;

	const float TIER_CELLS[6] = float[6](4.0, 8.0, 16.0, 32.0, 64.0, 128.0);
	for (int t = 0; t < 6; t++) {
		float cells = TIER_CELLS[t];
		int ci = int(cells) - 1;
		float invCells2 = 2.0 / cells;
		float keyZ = face * 64.0 + float(t) * 7.31;
		ivec2 cLo = max(ivec2(floor((gMin * 0.5 + 0.5) * cells)) - 1, ivec2(0));
		ivec2 cHi = min(ivec2(floor((gMax * 0.5 + 0.5) * cells)) + 1, ivec2(ci));
		for (int cy = cLo.y; cy <= cHi.y; cy++) {
			for (int cx = cLo.x; cx <= cHi.x; cx++) {
				vec2 cc = vec2(float(cx), float(cy));
				vec3 key = vec3(cc + 0.5, keyZ);
				vec3 h;
				float eps = sky_hash33_bounded(key, h);
				float d2 = cell_box_dist2(cc, h.xy, eps, invCells2, gMin, gMax);
				if (t < 3 && d2 <= SKY_MASK_R2_COARSE_BUILD) {
					gBits |= (1u << uint(t + 3));
				}
				if (d2 <= SKY_MASK_R2_BUILD) {
					rBits |= (1u << uint(t));
					if (t == 4) {
						vec3 h2;
						float eps2 = sky_hash33_bounded(key + 19.73, h2);
						float lo = (h2.x - eps2 <= 0.0 || h2.x + eps2 >= 1.0) ? 0.0 : (h2.x - eps2);
						minH4 = min(minH4, lo);
					} else if (t == 5) {
						vec3 h2;
						float eps2 = sky_hash33_bounded(key + 19.73, h2);
						float lo = (h2.x - eps2 <= 0.0 || h2.x + eps2 >= 1.0) ? 0.0 : (h2.x - eps2);
						minH5 = min(minH5, lo);
					}
				}
			}
		}
	}

	// Galaxies (9x9, valid whenever pixSig <= 2.82e-3)
	{
		float cells = 9.0;
		float maxRad = sqrt(30.0) * 2.82e-3;
		float galR2 = maxRad * maxRad * SKY_GRID_BOUND2 * 1.02;
		ivec2 cLo = max(ivec2(floor((gMin * 0.5 + 0.5) * cells)) - 1, ivec2(0));
		ivec2 cHi = min(ivec2(floor((gMax * 0.5 + 0.5) * cells)) + 1, ivec2(8));
		bool hit = false;
		for (int cy = cLo.y; cy <= cHi.y && !hit; cy++) {
			for (int cx = cLo.x; cx <= cHi.x; cx++) {
				vec2 cc = vec2(float(cx), float(cy));
				vec3 h;
				float eps = sky_hash33_bounded(vec3(cc + 0.5, face * 17.0 + 3.7), h);
				if (cell_box_dist2(cc, h.yz, eps, 2.0 / 9.0, gMin, gMax) <= galR2) { hit = true; break; }
			}
		}
		if (hit) rBits |= 64u;
	}

	// Supernova remnants (6x6, valid whenever pixSig <= 0.055 * 0.22)
	{
		float cells = 6.0;
		float maxAcc = 0.22 * (1.0 + SKY_THICK_STRENGTH);
		ivec2 cLo = max(ivec2(floor((gMin * 0.5 + 0.5) * cells)) - 1, ivec2(0));
		ivec2 cHi = min(ivec2(floor((gMax * 0.5 + 0.5) * cells)) + 1, ivec2(5));
		bool hit = false;
		for (int cy = cLo.y; cy <= cHi.y && !hit; cy++) {
			for (int cx = cLo.x; cx <= cHi.x; cx++) {
				vec2 cc = vec2(float(cx), float(cy));
				vec3 h;
				float eps = sky_hash33_bounded(vec3(cc + 0.5, face * 11.0 + 77.3), h);
				if (h.x - eps > maxAcc && h.x + eps < 1.0) continue;
				float hxMax = (h.x + eps >= 1.0) ? maxAcc : min(h.x + eps, maxAcc);
				float rad = 0.010 + 0.045 * hxMax * (1.0 / 0.22);
				float thick = max(rad * 0.22, 0.055 * 0.22);
				float maxD = rad + sqrt(40.0) * thick;
				if (cell_box_dist2(cc, h.yz, eps, 2.0 / 6.0, gMin, gMax) <= maxD * maxD * SKY_GRID_BOUND2 * 1.02) { hit = true; break; }
			}
		}
		if (hit) rBits |= 128u;
	}

	if ((compact_hits(gMin, gMax, face, 13.0,  5.0, 0.16 * (1.0 + SKY_THICK_STRENGTH), false) & 1u) != 0u) gBits |= 1u;
	uint xrb = compact_hits(gMin, gMax, face,  9.0, 61.0, 0.13 * (1.0 + SKY_THICK_STRENGTH), true);
	if ((xrb & 1u) != 0u) gBits |= 2u;
	if ((xrb & 2u) != 0u) gBits |= 64u;
	uint blz = compact_hits(gMin, gMax, face, 11.0, 29.0, 0.05, true);
	if ((blz & 1u) != 0u) gBits |= 4u;
	if ((blz & 2u) != 0u) gBits |= 128u;

	float bH5 = (rBits & 32u) != 0u ? max(floor(minH5 * 255.0) - 1.0, 0.0) * (1.0 / 255.0) : 1.0;
	float bH4 = (rBits & 16u) != 0u ? max(floor(minH4 * 255.0) - 1.0, 0.0) * (1.0 / 255.0) : 1.0;
	imageStore(gCellMask, px, vec4(float(rBits) * (1.0 / 255.0), float(gBits) * (1.0 / 255.0), bH5, bH4));
}

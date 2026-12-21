// A finite spherical Gaussian per association. The quad bounds rays through
// the sphere. INSTANCE_CUSTOM holds total light and physical sigma in kpc.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, skip_vertex_transform;

#include "res://shaders/common/temp_pass.gdshaderinc"
#define NO_LOCAL_GRID
#define NO_ISM
#include "res://shaders/galaxy/gal_model.gdshaderinc"
#include "res://shaders/galaxy/gal_volume.gdshaderinc"

uniform vec3 uCamLocal;
uniform float uPix;
uniform float uGain;
uniform vec3 uExt;
varying vec3 vRay;
varying flat vec3 vCentre;
varying flat vec3 vPeak;
varying flat float vRatio;

// Optical depth to the centre of the association. Concentrate samples in the
// thin layer even for an older group well above the midplane.
float foreground(vec3 p, vec3 d, float dist, float size) {
	if (uMedium == 0) return 0.0;
	float layer = uMedium == SMC || uMedium == LMC ? 4.0 : 0.52;
	if (uMedium == SOMBRERO) layer = 0.06;
	// Clip the group-to-eye segment to the medium. The stellar arm map
	// can end well inside the survey, especially on long chords through M31.
	float extent = max(uEdge, uSurveyRadius);
	vec3 bounds = vec3(extent, layer, extent);
	float t0 = 0.0;
	float t1 = dist;
	for (int axis = 0; axis < 3; axis++) {
		if (abs(d[axis]) < 1e-7) {
			if (abs(p[axis]) > bounds[axis]) return 0.0;
			continue;
		}
		float boundary = sign(d[axis]) * bounds[axis];
		t0 = max(t0, (-boundary - p[axis]) / d[axis]);
		t1 = min(t1, (boundary - p[axis]) / d[axis]);
	}
	if (t1 <= t0) return 0.0;
	// Keep eight samples through the thin layer and at least two across
	// a 2 kpc dust band on grazing rays. Anchor long steps to the group.
	float span = t1 - t0;
	int steps = max(8, int(ceil(span)));
	float dt = min(span / 8.0, 1.0);
	float tau = 0.0;
	for (int i = 0; i < steps; i++) {
		float start = float(i) * dt;
		float ds = min(dt, span - start);
		vec3 q = p + d * (t0 + start + 0.5 * ds);
		float k = (uMedium == WHIRLPOOL || uMedium == MW || uMedium == SOMBRERO) ? gal_dust(q) : 0.0;
		vec3 arm = uMedium == MW ? gal_arm_map3(q) : vec3(0.0);
		medium_light(q, length(q.xz), arm, 0.0, 0.0, max(size, ds * 0.42), vec3(0.0), vec3(0.0), k);
		tau += k * ds;
	}
	return tau;
}

void vertex() {
	vec3 centre = MODELVIEW_MATRIX[3].xyz;
	float dist = max(length(centre), 1e-6);
	vec3 offset = transpose(mat3(MODELVIEW_MATRIX)) * centre;
	float sigma = max(INSTANCE_CUSTOM.w, 0.59 * uPix * dist);
	float tau = foreground(uCamLocal + offset, -offset / dist, dist, sigma);
	// Finite groups span several clouds. A fraction of the foreground is porous.
	vec3 trans = exp(-(0.28 + 0.60 * smoothstep(0.6, 3.5, tau)) * tau * uExt);
	float resolve = smoothstep(2.0, 6.0, dist / sigma);
	vPeak = INSTANCE_CUSTOM.rgb * (resolve * uGain / (6.2831853 * sigma * sigma)) * trans;
	vCentre = centre / sigma;
	vRatio = min(7.0, sigma / (0.59 * uPix * dist));
	vRay = centre + vec3(VERTEX.xy * (3.25 * sigma), 0.0);
	VERTEX = vRay;
}

void fragment() {
	if (is_temp_pass(CAMERA_VISIBLE_LAYERS)) discard;
	vec3 impact = cross(normalize(vRay), vCentre);
	float x = -0.5 * dot(impact, impact);
	float k = vRatio * vRatio;
	ALBEDO = vPeak * mix(exp(x), k * exp(k * x), 0.036);
}

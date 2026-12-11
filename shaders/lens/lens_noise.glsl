#[compute]
#version 450
// One-shot 64^3 periodic two-octave smoothstep fBm volume for the volumetric
// accretion disc (period 16 coarse cells, 32 fine cells; 4 texels/coarse cell,
// 2 texels/fine cell). Hardware trilinear sampling replaces smoothstep ALU and
// halves 3D texture fetches while keeping the 256 KB volume L2-resident on Apple Silicon.
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
layout(r8, set = 0, binding = 0) uniform restrict writeonly image3D gNoise;

const float LENS_NOISE_PERIOD = 16.0;

float hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vnoise_tile(vec3 x, float period) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	vec3 i0 = mod(i, period);
	vec3 i1 = mod(i + 1.0, period);
	float c000 = hash31(vec3(i0.x, i0.y, i0.z));
	float c100 = hash31(vec3(i1.x, i0.y, i0.z));
	float c010 = hash31(vec3(i0.x, i1.y, i0.z));
	float c110 = hash31(vec3(i1.x, i1.y, i0.z));
	float c001 = hash31(vec3(i0.x, i0.y, i1.z));
	float c101 = hash31(vec3(i1.x, i0.y, i1.z));
	float c011 = hash31(vec3(i0.x, i1.y, i1.z));
	float c111 = hash31(vec3(i1.x, i1.y, i1.z));
	float x00 = mix(c000, c100, f.x);
	float x10 = mix(c010, c110, f.x);
	float x01 = mix(c001, c101, f.x);
	float x11 = mix(c011, c111, f.x);
	return mix(mix(x00, x10, f.y), mix(x01, x11, f.y), f.z);
}

void main() {
	ivec3 p = ivec3(gl_GlobalInvocationID.xyz);
	if (p.x >= 64 || p.y >= 64 || p.z >= 64) return;
	// Texel center (p + 0.5) / 64 maps directly to noise coord x = (p + 0.5) / 4.
	vec3 x = (vec3(p) + 0.5) * (LENS_NOISE_PERIOD / 64.0);
	float v0 = vnoise_tile(x, LENS_NOISE_PERIOD);
	float v1 = vnoise_tile(x * 2.0 + 17.3, LENS_NOISE_PERIOD * 2.0);
	float v = (2.0 / 3.0) * v0 + (1.0 / 3.0) * v1;
	imageStore(gNoise, p, vec4(v, 0.0, 0.0, 0.0));
}

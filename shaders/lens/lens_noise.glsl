#[compute]
#version 450
// One-shot 64^3 3D lattice noise table for lens_march.glsl's volumetric disc, so
// vnoise evaluates smoothstep trilinear filtering in one hardware TMU fetch.
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
layout(r8, set = 0, binding = 0) uniform restrict writeonly image3D gNoise;

float hash31(vec3 p){
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

void main(){
	ivec3 p = ivec3(gl_GlobalInvocationID.xyz);
	if(p.x >= 64 || p.y >= 64 || p.z >= 64) return;
	// Match signed lattice coordinates [-32,31] x [-32,31] x [-8,55] with the analytic hash.
	vec3 coord = vec3(
		float(p.x >= 32 ? p.x - 64 : p.x),
		float(p.y >= 32 ? p.y - 64 : p.y),
		float(p.z >= 56 ? p.z - 64 : p.z)
	);
	imageStore(gNoise, p, vec4(hash31(coord), 0.0, 0.0, 0.0));
}

#[compute]
#version 450
// Pre-transparent luminance of the scene pass, sampled by background_temp.gdshader so
// non-visible lensed frames skip re-evaluating the procedural sky away from the
// disc-vs-sky luminance crossover.
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D tScene;
layout(r16f, set = 0, binding = 1) uniform restrict writeonly image2D outLum;

void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy);
	ivec2 sz = imageSize(outLum);
	if (p.x >= sz.x || p.y >= sz.y) return;
	vec3 rgb = texelFetch(tScene, p, 0).rgb;
	// Clamp below FP16 max (65504) so bright lensed discs never store +inf; background_temp
	// falls back to live skyRadiance at >= 64000.
	float lum = min(dot(rgb, vec3(0.2126, 0.7152, 0.0722)), 65000.0);
	imageStore(outLum, p, vec4(lum, 0.0, 0.0, 0.0));
}

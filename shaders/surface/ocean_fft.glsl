#[compute]
#version 450
// OceanField on the GPU, one cascade at a time: fused spectrum + row inverse FFT (mode 0) and
// fused column inverse FFT + disp/deriv assembly (mode 1). Must stay OceanField.snapshot's
// arithmetic: oceancheck_gpu reads the result back against the CPU. docs/physics/ocean.md#on-the-gpu.

// One workgroup is one line of the lattice, one invocation one texel along it.
layout(local_size_x = 128, local_size_y = 1, local_size_z = 1) in;

// h̃₀(k) and h̃₀(−k), each re, im.
layout(rgba32f, set = 0, binding = 0) uniform restrict readonly image2D h0;
// ω, kx, kz.
layout(rgba32f, set = 0, binding = 1) uniform restrict readonly image2D wk;
// Two complex fields per texel: (Dx + iDz, h + i∂Dx/∂z) and (∂h/∂x + i∂h/∂z, ∂Dx/∂x + i∂Dz/∂z).
layout(rgba32f, set = 0, binding = 2) uniform restrict image2D fa;
layout(rgba32f, set = 0, binding = 3) uniform restrict image2D fb;
// What is drawn: (Dx, h, Dz, ∂Dx/∂z) and (∂h/∂x, ∂h/∂z, ∂Dx/∂x, ∂Dz/∂z).
layout(rgba32f, set = 0, binding = 4) uniform restrict writeonly image2D disp;
layout(rgba16f, set = 0, binding = 5) uniform restrict writeonly image2D deriv;

layout(push_constant, std430) uniform Params {
	float mode;      // 0 fused spectrum + row FFT, 1 fused column FFT + assemble
	float n;
	float t;
	float dt;
	float pad0;
	float pad1;
	float pad2;
	float pad3;
} p;

shared vec4 sa[128];
shared vec4 sb[128];

vec4 cmul2(vec4 a, vec2 w) {
	return vec4(a.x * w.x - a.y * w.y, a.x * w.y + a.y * w.x, a.z * w.x - a.w * w.y, a.z * w.y + a.w * w.x);
}

uint bitrev(uint i, uint bits) {
	return bitfieldReverse(i) >> (32u - bits);
}

void spectrum_eval(ivec2 at, out vec4 a, out vec4 b) {
	vec4 h = imageLoad(h0, at);
	vec4 w = imageLoad(wk, at);
	float ph = w.x * p.t;
	float c = cos(ph);
	float s = sin(ph);
	float hr = h.x * c + h.y * s + h.z * c + h.w * s;
	float hi = h.y * c - h.x * s + h.z * s - h.w * c;
	float kx = w.y;
	float kz = w.z;
	float k = sqrt(kx * kx + kz * kz);
	a = vec4(0.0);
	b = vec4(0.0);
	if (k > 0.0) {
		float inv_k = 1.0 / k;
		float ux = kx * inv_k;
		float uz = kz * inv_k;
		float m = kx * uz;
		float ax = kx * ux;
		float az = kz * uz;
		a = vec4(-ux * hi - uz * hr, ux * hr - uz * hi, hr + m * hi, hi - m * hr);
		b = vec4(-kx * hi - kz * hr, kx * hr - kz * hi, -ax * hr + az * hi, -ax * hi - az * hr);
	}
}

// Cooley–Tukey inverse DFT in shared memory over sa[0..nn-1], sb[0..nn-1].
// Each active invocation owns a unique (ia, ib) pair per stage, so a single post-write barrier suffices.
void fft_shared(uint x, uint nn) {
	bool live = x < (nn >> 1u);
	for (uint size = 2u; size <= nn; size <<= 1u) {
		if (live) {
			uint half_ = size >> 1u;
			uint grp = x / half_;
			uint kk = x - grp * half_;
			uint ia = grp * size + kk;
			uint ib = ia + half_;
			float ang = 6.283185307179586 * float(kk) / float(size);
			vec2 w = vec2(cos(ang), sin(ang));
			vec4 ua = sa[ia], va = cmul2(sa[ib], w);
			vec4 ub = sb[ia], vb = cmul2(sb[ib], w);
			sa[ia] = ua + va; sa[ib] = ua - va;
			sb[ia] = ub + vb; sb[ib] = ub - vb;
		}
		memoryBarrierShared();
		barrier();
	}
}

void main() {
	uint line = gl_WorkGroupID.x;
	uint x = gl_LocalInvocationID.x;
	uint nn = uint(p.n);
	uint bits = uint(round(log2(p.n)));
	int mode = int(p.mode + 0.5);
	if (mode == 0) {
		// Fused spectrum synthesis (in bit-reversed order) + row inverse FFT.
		if (x < nn) {
			vec4 a, b;
			spectrum_eval(ivec2(int(bitrev(x, bits)), int(line)), a, b);
			sa[x] = a;
			sb[x] = b;
		}
		memoryBarrierShared();
		barrier();
		fft_shared(x, nn);
		if (x < nn) {
			ivec2 at = ivec2(int(x), int(line));
			imageStore(fa, at, sa[x]);
			imageStore(fb, at, sb[x]);
		}
	} else {
		// Fused column inverse FFT + disp/deriv assembly.
		if (x < nn) {
			ivec2 at = ivec2(int(line), int(bitrev(x, bits)));
			sa[x] = imageLoad(fa, at);
			sb[x] = imageLoad(fb, at);
		}
		memoryBarrierShared();
		barrier();
		fft_shared(x, nn);
		if (x < nn) {
			ivec2 at = ivec2(int(line), int(x));
			vec4 a = sa[x];
			imageStore(disp, at, vec4(a.x, a.z, a.y, a.w));
			imageStore(deriv, at, sb[x]);
		}
	}
}

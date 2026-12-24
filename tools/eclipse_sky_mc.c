// How dark the sky gets under the Moon's shadow: a backward Monte Carlo in a spherical shell of air,
// for the constants SolarEclipse and shaders/flight/sky_lut.glsl take (docs/physics/eclipses.md).
//
//   cc -O3 -o /tmp/eclipse_sky_mc tools/eclipse_sky_mc.c -lm && /tmp/eclipse_sky_mc [photons]
//
// Photons leave the eye, scatter off air, haze and ground, and at each stop are lit by what the
// Moon leaves of the Sun there (the local estimate), beside what the whole Sun would have given.
// The atmosphere is tools/build_sky_ms.py's Earth. Orders are kept apart: the first is what the
// shader marches exactly, the rest is what its table and kernel stand in for.
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

#define R0 6.371e6
#define TOP 96000.0
#define HR 8000.0
#define HM 1200.0
#define ALBEDO 0.3
#define G 0.8
static const double BR[3] = {5.802e-6, 13.558e-6, 33.1e-6}, BM = 3.996e-6, BMX = 4.44e-6;
static const double BO[3] = {0.650e-6, 1.881e-6, 0.085e-6};
// Limb darkening of the Sun (sim/limbdark.gd at 5772 K).
static const double UA[3] = {0.333, 0.432, 0.633}, UB[3] = {0.326, 0.298, 0.184};

typedef struct { double x, y, z; } V;
static V add(V a, V b, double k) { return (V){a.x + b.x * k, a.y + b.y * k, a.z + b.z * k}; }
static double dot(V a, V b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
static double len(V a) { return sqrt(dot(a, a)); }
static V unit(V a) { double l = len(a); return (V){a.x / l, a.y / l, a.z / l}; }
static V cross(V a, V b) { return (V){a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x}; }

static uint64_t st[2] = {0x9E3779B97F4A7C15ull, 0xD1B54A32D192ED03ull};
static double rnd(void) {
	uint64_t a = st[0], b = st[1];
	st[0] = b; a ^= a << 23; st[1] = a ^ b ^ (a >> 17) ^ (b >> 26);
	return ((st[1] + b) >> 11) * (1.0 / 9007199254740992.0);
}

static void dens(double z, double *d) {
	if (z < 0) z = 0;
	d[0] = exp(-z / HR); d[1] = exp(-z / HM);
	d[2] = 1.0 - fabs(z - 25000.0) / 15000.0; if (d[2] < 0) d[2] = 0;
}

// Transmission to space from height z at the cosine mu, tabulated.
#define NZ 200
#define NM 800
static float TAU[3][NZ + 1][NM + 1];
static void build_tau(void) {
	for (int i = 0; i <= NZ; i++) for (int j = 0; j <= NM; j++) {
		double z = TOP * pow((double)i / NZ, 2), mu = -0.25 + 1.25 * j / NM, r = R0 + z, b = r * mu;
		double cg = r * r - R0 * R0;
		double acc[3] = {0, 0, 0};
		if (mu < 0 && b * b > cg) { for (int c = 0; c < 3; c++) TAU[c][i][j] = 1e3; continue; }
		double t1 = -b + sqrt(b * b + (R0 + TOP) * (R0 + TOP) - r * r), prev = 0;
		for (int k = 1; k <= 200; k++) {
			double t = t1 * pow(k / 200.0, 2), tm = 0.5 * (t + prev), d[3];
			dens(sqrt(r * r + tm * tm + 2 * b * tm) - R0, d);
			for (int q = 0; q < 3; q++) acc[q] += d[q] * (t - prev);
			prev = t;
		}
		for (int c = 0; c < 3; c++) TAU[c][i][j] = BR[c] * acc[0] + BMX * acc[1] + BO[c] * acc[2];
	}
}
static double sun_t(int c, double z, double mu) {
	double u = sqrt(fmin(fmax(z / TOP, 0), 1)) * NZ, v = (mu + 0.25) / 1.25 * NM;
	if (v < 0) return 0;
	int i = (int)fmin(u, NZ - 1), j = (int)fmin(v, NM - 1);
	double a = u - i, b = v - j;
	double t = (TAU[c][i][j] * (1 - a) + TAU[c][i + 1][j] * a) * (1 - b) + (TAU[c][i][j + 1] * (1 - a) + TAU[c][i + 1][j + 1] * a) * b;
	return exp(-t);
}

// What is left of the Sun's light with the Moon (k Sun radii wide) x radii off its centre.
#define NF 4000
static double FT[3][NF + 1], K;
static double visible(int c, double x) {
	double s = 0, w = 0;
	for (int i = 0; i < 2000; i++) {
		double r = (i + 0.5) / 2000.0, mu = sqrt(1 - r * r), I = (1 - UA[c] * (1 - mu) - UB[c] * (1 - mu) * (1 - mu)) * r;
		double cov = 0;
		if (x + r <= K) cov = 1; else if (fabs(x - r) >= K) cov = r > x + K || x > r ? 0 : 0;
		else cov = acos((r * r + x * x - K * K) / (2 * r * x)) / M_PI;
		s += I * (1 - cov); w += I;
	}
	return s / w;
}
static double F(int c, double x) {
	double u = x / (1 + K) * NF;
	if (u >= NF) return 1;
	int i = (int)u;
	return FT[c][i] + (FT[c][i + 1] - FT[c][i]) * (u - i);
}

static V SUN, E1, E2; static double OFF, RSM; // the shadow axis passes OFF m from the eye along E1
static double lit(int c, V p) {
	V q = add(p, (V){0, R0, 0}, -1);
	double a = dot(q, E1) - OFF, b = dot(q, E2);
	return F(c, sqrt(a * a + b * b) / RSM);
}

static V about(V d, double mu, double ph) {
	V a = fabs(d.y) < 0.9 ? (V){0, 1, 0} : (V){1, 0, 0};
	V u = unit(cross(a, d)), w = cross(d, u);
	double s = sqrt(fmax(0, 1 - mu * mu));
	return unit(add(add((V){d.x * mu, d.y * mu, d.z * mu}, u, s * cos(ph)), w, s * sin(ph)));
}
static double hg(double mu) { double d = 1 + G * G - 2 * G * mu; return (1 - G * G) / (4 * M_PI * d * sqrt(d)); }

// Radiance per unit solar irradiance: out[0] first order, out[1] the rest, with the Moon; out[2], out[3] without.
static void trace(int c, V dir, long n, double *out, double *err) {
	double sum[4] = {0}, sq = 0, MAJ = BR[c] + BMX + BO[c];
	for (long i = 0; i < n; i++) {
		V p = {0, R0 + 2.0, 0}, d = dir;
		double w = 1, got[4] = {0};
		for (int ord = 0; ord < 60; ord++) {
			// The first flight is forced to collide inside the air, weighted by its chance.
			double z; int ground = 0, gone = 0; double dn[3], ext = 0;
			for (;;) {
				double s = -log(1 - rnd()) / MAJ;
				double b = dot(p, d), cg = dot(p, p) - R0 * R0, dg = b * b - cg;
				double tg = (b < 0 && dg > 0) ? -b - sqrt(dg) : 1e30;
				if (s >= tg) { p = add(p, d, tg); ground = 1; break; }
				p = add(p, d, s);
				z = len(p) - R0;
				if (z > TOP) { gone = 1; break; }
				dens(z, dn);
				ext = BR[c] * dn[0] + BMX * dn[1] + BO[c] * dn[2];
				if (rnd() * MAJ < ext) break;
			}
			if (gone) break;
			V up = unit(p); double mus = dot(up, SUN);
			if (ground) {
				w *= ALBEDO;
				double e = mus > 0 ? w * mus / M_PI * sun_t(c, 0, mus) : 0;
				got[ord ? 1 : 0] += e * lit(c, p); got[ord ? 3 : 2] += e;
				d = about(up, sqrt(rnd()), 2 * M_PI * rnd());
				p = add(p, up, 0.5);
			} else {
				double sr = BR[c] * dn[0], sm = BM * dn[1];
				w *= (sr + sm) / ext;
				double mu = dot(d, SUN), pr = 3 / (16 * M_PI) * (1 + mu * mu);
				double e = w * (sr * pr + sm * hg(mu)) / (sr + sm) * sun_t(c, z, mus);
				got[ord ? 1 : 0] += e * lit(c, p); got[ord ? 3 : 2] += e;
				double m;
				if (rnd() * (sr + sm) < sr) { do m = 2 * rnd() - 1; while (rnd() * 2 > 1 + m * m); }
				else { double t = (1 - G * G) / (1 - G + 2 * G * rnd()); m = (1 + G * G - t * t) / (2 * G); }
				d = about(d, m, 2 * M_PI * rnd());
			}
			if (w < 0.02) { if (rnd() > 0.5) break; w *= 2; }
		}
		for (int k = 0; k < 4; k++) sum[k] += got[k];
		sq += (got[0] + got[1]) * (got[0] + got[1]);
	}
	for (int k = 0; k < 4; k++) out[k] = sum[k] / n;
	double m = out[0] + out[1];
	*err = m > 0 ? sqrt(fmax(sq / n - m * m, 0) / n) / m : 0;
}

int main(int ac, char **av) {
	long n = ac > 1 ? atol(av[1]) : 1000000;
	build_tau();
	// [Sun's altitude (deg), umbra's radius (m, across the axis), the axis's distance from the eye (m)]
	double cases[][3] = {{44, 112e3, 0}, {44, 112e3, 90e3}, {44, 60e3, 0}, {44, 30e3, 0}, {14, 72e3, 0}, {70, 112e3, 0}, {44, 112e3, 140e3}, {44, 112e3, 300e3}};
	double views[][2] = {{90, 0}, {30, 0}, {30, 90}, {30, 180}, {8, 0}, {8, 90}, {8, 180}, {2, 90}};
	int only = ac > 2 ? atoi(av[2]) : -1;
	for (int k = 0; k < 8; k++) {
		if (only >= 0 && k != only) continue;
		double a = cases[k][0] * M_PI / 180, dm = 3.62e8, rs = 0.004601;
		SUN = (V){cos(a), sin(a), 0};
		E1 = (V){sin(a), -cos(a), 0}; E2 = (V){0, 0, 1};
		K = 1 + cases[k][1] / dm / rs; RSM = rs * dm; OFF = cases[k][2];
		for (int c = 0; c < 3; c++) for (int i = 0; i <= NF; i++) FT[c][i] = visible(c, (1 + K) * i / NF);
		printf("sun %g, umbra %g km, axis %g km off: eye sees F %.3g %.3g %.3g\n", cases[k][0], cases[k][1] / 1e3, OFF / 1e3, F(0, OFF / RSM), F(1, OFF / RSM), F(2, OFF / RSM));
		for (int v = 0; v < 8; v++) {
			double el = views[v][0] * M_PI / 180, az = views[v][1] * M_PI / 180;
			V d = {cos(el) * cos(az), sin(el), cos(el) * sin(az)};
			printf("  el %2g az %3g ", views[v][0], views[v][1]);
			for (int c = 0; c < 3; c++) {
				double o[4], e; trace(c, d, n, o, &e);
				printf(" | %c %.2e of %.2e: %.2e (±%2.0f%%) 1st %.2e rest %.2e", "RGB"[c], o[0] + o[1], o[2] + o[3], (o[0] + o[1]) / (o[2] + o[3]), 100 * e, o[0] / o[2], o[1] / o[3]);
			}
			printf("\n");
		}
		fflush(stdout);
	}
	return 0;
}

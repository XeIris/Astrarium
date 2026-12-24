class_name KerrRay
extends RefCounted

# Null geodesics of a Kerr hole seen from infinity, in closed form: G = c = M = 1, impact
# parameters (alpha, beta) in M with beta along the projected spin. In Mino time τ the polar
# motion is an elliptic integral, and u = 1/r obeys (du/dτ)² = a quartic, solved by Biermann
# and Weierstrass's formula whatever its roots are. docs/physics/vlbi.md, "The rays".

const GL_X := [-0.9739065285171717, -0.8650633666889845, -0.6794095682990244, -0.4333953941292472, -0.1488743389816312,
	0.1488743389816312, 0.4333953941292472, 0.6794095682990244, 0.8650633666889845, 0.9739065285171717]
const GL_W := [0.0666713443086881, 0.1494513491505806, 0.2190863625159820, 0.2692667193099963, 0.2955242247147529,
	0.2955242247147529, 0.2692667193099963, 0.2190863625159820, 0.1494513491505806, 0.0666713443086881]

static func horizon(a: float) -> float:
	return 1.0 + sqrt(1.0 - a * a)

## The innermost stable prograde circular orbit.
static func isco(a: float) -> float:
	var z1 := 1.0 + pow(1.0 - a * a, 1.0 / 3.0) * (pow(1.0 + a, 1.0 / 3.0) + pow(1.0 - a, 1.0 / 3.0))
	var z2 := sqrt(3.0 * a * a + z1 * z1)
	return 3.0 + z2 - sqrt((3.0 - z1) * (3.0 + z1 + 2.0 * z2))

## The critical curve (the shadow's edge): [alpha, beta] at `n` photon-orbit radii, upper half.
static func critical_curve(a: float, inc: float, n: int) -> Array:
	var out := []
	var lo := 2.0 * (1.0 + cos(2.0 / 3.0 * acos(-a)))
	var hi := 2.0 * (1.0 + cos(2.0 / 3.0 * acos(a)))
	for i in n:
		# Cosine spacing, since both ends of the curve meet the alpha axis square on.
		var r := lerpf(lo, hi, 0.5 - 0.5 * cos(PI * (i + 0.5) / n))
		var d := r * r - 2.0 * r + a * a
		var lam := a + r / a * (r - 2.0 * d / (r - 1.0))
		var eta := r * r * r / (a * a) * (4.0 * d / pow(r - 1.0, 2.0) - r)
		var b2 := eta + pow(a * cos(inc), 2.0) - pow(lam / tan(inc), 2.0)
		if b2 >= 0.0: out.append([-lam / sin(inc), sqrt(b2)])
	return out

## The complete elliptic integral K at parameter `m` < 1 (negative allowed).
static func ell_k(m: float) -> float:
	var x := 1.0
	var y := sqrt(1.0 - m)
	for i in 12:
		if absf(x - y) < 1e-15 * x: break
		var z := 0.5 * (x + y)
		y = sqrt(x * y)
		x = z
	return PI / (x + y)

## The incomplete F(asin(s) | m) by Carlson's R_F.
static func ell_f(s: float, m: float) -> float:
	var x := 1.0 - s * s
	var y := 1.0 - m * s * s
	var z := 1.0
	for i in 40:
		var l := sqrt(x * y) + sqrt(y * z) + sqrt(z * x)
		x = 0.25 * (x + l)
		y = 0.25 * (y + l)
		z = 0.25 * (z + l)
		if maxf(absf(x - y), absf(y - z)) < 1e-5 * z: break
	var av := (x + y + z) / 3.0
	var dx := 1.0 - x / av
	var dy := 1.0 - y / av
	var dz := -dx - dy
	var e2 := dx * dy - dz * dz
	return s / sqrt(av) * (1.0 - e2 / 10.0 + dx * dy * dz / 14.0 + e2 * e2 / 24.0)

## The incomplete Π(n; asin(s) | m), as Carlson's R_F and R_J; s = 1 is the complete one.
static func ell_pi(n: float, s: float, m: float) -> float:
	var s2 := s * s
	return ell_f(s, m) + n / 3.0 * s * s2 * _rj(1.0 - s2, 1.0 - m * s2, 1.0, 1.0 - n * s2)

static func _rc(x: float, y: float) -> float:
	var d := y - x
	if absf(d) < 1e-9 * y: return 1.0 / sqrt(y)
	if d > 0.0: return atan(sqrt(d / x)) / sqrt(d) if x > 0.0 else PI * 0.5 / sqrt(d)
	return log((sqrt(x) + sqrt(-d)) / sqrt(y)) / sqrt(-d)

static func _rj(x: float, y: float, z: float, p: float) -> float:
	var sum := 0.0
	var k := 1.0
	var av := 1.0
	for i in 40:
		var sx := sqrt(x)
		var sy := sqrt(y)
		var sz := sqrt(z)
		var l := sx * (sy + sz) + sy * sz
		sum += k * _rc(pow(p * (sx + sy + sz) + sx * sy * sz, 2.0), p * pow(p + l, 2.0))
		k *= 0.25
		x = 0.25 * (x + l)
		y = 0.25 * (y + l)
		z = 0.25 * (z + l)
		p = 0.25 * (p + l)
		av = 0.2 * (x + y + z + 2.0 * p)
		if maxf(maxf(absf(av - x), absf(av - y)), maxf(absf(av - z), absf(av - p))) < 1e-3 * av: break
	var dx := 1.0 - x / av
	var dy := 1.0 - y / av
	var dz := 1.0 - z / av
	var dp := 1.0 - p / av
	var e2 := dx * dy + dx * dz + dy * dz - 3.0 * dp * dp
	var e3 := dx * dy * dz + 2.0 * dp * (e2 + 2.0 * dp * dp)
	return 3.0 * sum + k / (av * sqrt(av)) * (1.0 - 3.0 / 14.0 * e2 + e3 / 6.0 + 9.0 / 88.0 * e2 * e2)

## Weierstrass's ℘ and ℘′ at `z` > 0: the series near zero, then the curve's doubling law.
static func wp(z: float, g2: float, g3: float, out: PackedFloat64Array) -> void:
	var scale := maxf(pow(absf(g2), 0.25), pow(absf(g3), 1.0 / 6.0)) * z
	var n := maxi(ceili(log(maxf(scale, 1e-9) / 0.35) / log(2.0)), 0)
	var h := z / float(1 << n)
	var h2 := h * h
	var x := 1.0 / h2 + h2 * (g2 / 20.0 + h2 * (g3 / 28.0 + h2 * (g2 * g2 / 1200.0 + h2 * 3.0 * g2 * g3 / 6160.0)))
	var y := (-2.0 / h2 + h2 * (g2 / 10.0 + h2 * (g3 / 7.0 + h2 * (g2 * g2 / 200.0 + h2 * 3.0 * g2 * g3 / 770.0)))) / h
	for i in n:
		var k := (12.0 * x * x - g2) / (2.0 * y)
		var x3 := 0.25 * k * k - 2.0 * x
		y = -(y + k * (x3 - x))
		x = x3
	out[0] = x
	out[1] = y

## The crossings of the equator by the ray that arrives at (alpha, beta) for an observer at
## inclination `inc`, nearest the observer first: up to `most` of [r, φ, k_r, λ], with φ from
## the observer's meridian and k_r the photon's covariant radial momentum per unit energy.
static func crossings(a: float, inc: float, alpha: float, beta: float, most := 3) -> Array:
	var out := []
	var c0 := cos(inc)
	var lam := -alpha * sin(inc)
	var eta := (alpha * alpha - a * a) * c0 * c0 + beta * beta
	if eta <= 0.0: return out     # a vortical ray never reaches the equator
	var rh := horizon(a)
	var q := eta + (lam - a) * (lam - a)
	# cos θ: P(c) = η + (a² − η − λ²)c² − a²c⁴.
	var dth := 0.5 * (1.0 - (eta + lam * lam) / (a * a))
	var root := sqrt(dth * dth + eta / (a * a))
	var up := dth + root
	var um := dth - root
	var par := up / um
	var kk := ell_k(par)
	var fo := ell_f(clampf(c0 / sqrt(up), -1.0, 1.0), par)
	var rate := a * sqrt(-um)
	var sb := 1.0 if beta >= 0.0 else -1.0
	var m := 0
	while (2.0 * m * kk - sb * fo) <= 1e-12: m += 1
	# u = 1/r: U(u) = 1 + (a² − λ² − η)u² + 2q u³ − a²η u⁴, from u = 0 with u′ = +1.
	var u2 := a * a - lam * lam - eta
	var ug2 := -a * a * eta + u2 * u2 / 12.0
	var ug3 := -a * a * eta * u2 / 6.0 - u2 * u2 * u2 / 216.0 - q * q / 4.0
	# The polar part of φ: ∫ dτ / sin²θ, per half turn and for the first piece.
	var pk := ell_pi(up, 1.0, par)
	var po := ell_pi(up, clampf(c0 / sqrt(up), -1.0, 1.0), par)
	var w := PackedFloat64Array([0.0, 0.0])
	var t0 := 0.0
	var radial := 0.0
	for n in most:
		var t1 := (2.0 * (m + n) * kk - sb * fo) / rate
		var half := 0.5 * (t1 - t0)
		var sum := 0.0
		for i in 10:
			var t: float = t0 + half * (1.0 + float(GL_X[i]))
			wp(t, ug2, ug3, w)
			var dw := w[0] - u2 / 12.0
			var u := (-w[1] + 0.5 * q) / (2.0 * dw * dw + 0.5 * a * a * eta)
			if u <= 0.0 or u * rh >= 1.0: return out
			var r := 1.0 / u
			sum += float(GL_W[i]) * (a * (r * r + a * a - a * lam) / (r * r - 2.0 * r + a * a) - a)
		radial += sum * half
		wp(t1, ug2, ug3, w)
		var d1 := w[0] - u2 / 12.0
		var u1 := (-w[1] + 0.5 * q) / (2.0 * d1 * d1 + 0.5 * a * a * eta)
		if u1 <= 0.0 or u1 * rh >= 1.0: return out
		wp(t1 * 1.0001, ug2, ug3, w)
		d1 = w[0] - u2 / 12.0
		var outgoing := (-w[1] + 0.5 * q) / (2.0 * d1 * d1 + 0.5 * a * a * eta) > u1
		var r1 := 1.0 / u1
		var rr := pow(r1 * r1 + a * a - a * lam, 2.0) - (r1 * r1 - 2.0 * r1 + a * a) * q
		out.append([r1, -radial - lam * (2.0 * (m + n) * pk - sb * po) / rate, (1.0 if outgoing else -1.0) * sqrt(maxf(rr, 0.0)) / (r1 * r1 - 2.0 * r1 + a * a), lam])
		t0 = t1
	return out

## The equatorial flow at `r`: [u^t, u^φ, u^r], a share `kep` of the way from free fall to
## Keplerian rotation, plunging inside the innermost stable orbit (Pu et al. 2016).
static func flow(a: float, r: float, kep: float) -> PackedFloat64Array:
	var ri := isco(a)
	var d := r * r - 2.0 * r + a * a
	var ok := 1.0 / (pow(r, 1.5) + a)
	var uk := 0.0
	if r < ri:
		var lam := (ri * ri - 2.0 * a * sqrt(ri) + a * a) / (pow(ri, 1.5) - 2.0 * sqrt(ri) + a)
		var h := (2.0 * r - a * lam) / d
		ok = (lam + a * h) / (r * r + 2.0 * r * (1.0 + h))
		uk = -sqrt(2.0 / (3.0 * ri)) * pow(ri / r - 1.0, 1.5)
	var big := pow(r * r + a * a, 2.0) - a * a * d
	var off := 2.0 * a * r / big
	var uff := -sqrt(2.0 * r * (r * r + a * a)) / (r * r)
	var om := off + kep * (ok - off)
	var ur := uff + kep * (uk - uff)
	var gtt := -(1.0 - 2.0 / r)
	var gtp := -2.0 * a / r
	var gpp := big / (r * r)
	var k0 := -(gtt + 2.0 * gtp * om + gpp * om * om)
	if k0 <= 0.0: return PackedFloat64Array()
	var ut := sqrt((1.0 + r * r / d * ur * ur) / k0)
	return PackedFloat64Array([ut, om * ut, ur])

## Observed over emitted frequency for a photon `hit` (a crossings() row) leaving that flow.
static func redshift(a: float, hit: Array, kep: float) -> float:
	var u := flow(a, hit[0], kep)
	if u.is_empty(): return 0.0
	return 1.0 / maxf(u[0] - float(hit[3]) * u[1] - float(hit[2]) * u[2], 1e-6)

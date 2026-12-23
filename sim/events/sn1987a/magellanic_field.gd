class_name MagellanicField
extends RefCounted

# The Large Magellanic Cloud for a wide photograph: its glow (a disc, the bar and the
# Tarantula's nebula), about fourteen thousand stars drawn to its published counts, the brightest
# clusters, and the stars at Sk −69 202 itself. The glow and the clusters' magnitudes are
# rounded values, the drawn stars are a model. docs/physics/sn1987a.md#the-plate.

const DISC := [80.9, -69.4, 21.8, 1.7]        # RA, Dec (°), B mag/″² in the middle, scale length (°)
const BAR := [80.9, -69.75, 21.3, 1.15, 0.36, 112.0]       # …, half-length and half-width (°), position angle
const TARANTULA := [84.676, -69.101]
## [RA°, Dec°, V, size ″]: clusters and nebulae that stand out on a small plate; from memory.
const CLUSTERS := [
	[84.68, -69.10, 7.3, 25.0], [73.96, -66.41, 9.4, 60.0], [77.19, -68.76, 9.0, 20.0], [78.41, -65.46, 9.7, 20.0], [82.19, -66.24, 10.7, 20.0],
	[76.28, -69.40, 10.2, 15.0], [85.53, -69.21, 9.6, 15.0], [76.06, -66.43, 9.7, 20.0], [82.67, -67.29, 9.6, 20.0], [79.65, -69.24, 9.7, 45.0],
	[80.50, -67.97, 9.3, 50.0], [85.0, -69.65, 9.9, 60.0], [83.0, -67.6, 9.9, 60.0], [74.2, -69.1, 10.4, 60.0], [81.5, -68.9, 10.3, 45.0],
]
static var _made: Array = []

## [RA, Dec, B, V(, true when it is a real star)].
static func stars() -> Array:
	if not _made.is_empty(): return _made
	var rng := RandomNumberGenerator.new()
	rng.seed = 6920
	var out := []
	var n := 1200.0 * pow(10.0, 0.55 * (15.6 - 13.7))
	for i in int(n):
		var v := 13.7 + log(maxf(rng.randf(), 1e-6) * n / 1200.0) / log(10.0) / 0.55
		var p: Vector2
		var u := rng.randf()
		if u < 0.5: p = _disc(rng)
		elif u < 0.8: p = _bar(rng)
		else:
			# Young stars come in associations.
			var c: Array = CLUSTERS[rng.randi() % CLUSTERS.size()]
			var r := absf(rng.randfn()) * 0.22
			var a := rng.randf() * TAU
			p = Vector2(float(c[0]) + r * cos(a) / cos(deg_to_rad(float(c[1]))), float(c[1]) + r * sin(a))
		if v < 9.5: continue
		out.append([p.x, p.y, v + (rng.randfn(0.0, 0.12) if rng.randf() < 0.75 else rng.randfn(1.5, 0.3)), v])
	for c: Array in CLUSTERS:
		# A cluster is a knot of stars sharing its light.
		for k in 12:
			var a := rng.randf() * TAU
			var r := float(c[3]) * sqrt(rng.randf()) / 3600.0
			out.append([float(c[0]) + r * cos(a) / cos(deg_to_rad(float(c[1]))), float(c[1]) + r * sin(a), float(c[2]) + 2.7, float(c[2]) + 2.65])
	# Beside the supernova: Sk −69 203, 138.5″ north, and stars 2 and 3 of the triple.
	var cd := cos(deg_to_rad(SnData.DEC))
	for s: Array in [[138.5, 2.63, 12.30, 12.29], [2.91, 318.0, 14.92, 14.96], [1.63, 118.0, 15.94, 15.82]]:
		var a := deg_to_rad(float(s[1]))
		out.append([SnData.RA + float(s[0]) * sin(a) / 3600.0 / cd, SnData.DEC + float(s[0]) * cos(a) / 3600.0, s[2], s[3], true])
	_made = out
	return out

static func _disc(rng: RandomNumberGenerator) -> Vector2:
	# r e^(−r/h): the sum of two exponentials.
	var r := -float(DISC[3]) * 0.8 * (log(maxf(rng.randf(), 1e-9)) + log(maxf(rng.randf(), 1e-9)))
	var a := rng.randf() * TAU
	return Vector2(float(DISC[0]) + r * cos(a) / cos(deg_to_rad(float(DISC[1]))), float(DISC[1]) + r * sin(a))

static func _bar(rng: RandomNumberGenerator) -> Vector2:
	var pa := deg_to_rad(float(BAR[5]))
	var u := rng.randfn() * float(BAR[3])
	var v := rng.randfn() * float(BAR[4])
	return Vector2(float(BAR[0]) + (u * sin(pa) + v * cos(pa)) / cos(deg_to_rad(float(BAR[1]))), float(BAR[1]) + u * cos(pa) - v * sin(pa))

## Its unresolved light over a plate's window, in B = 0 stars per ″².
static func glow(plate: AstroPlate, mid: Vector2, px: float, w: int, h: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var c := plate.direction()
	if c.dot(EarthFrame.radec_vec(deg_to_rad(float(DISC[0])), deg_to_rad(float(DISC[1])))) < 0.94:
		out.resize(w * h)
		return out
	# Smooth light needs few points: every 8th pixel, or as fine as the nebula asks close up.
	var step := clampi(int(60.0 / px), 1, 8) if px < 30.0 else 2
	var gw := w / step + 2
	var gh := h / step + 2
	var g := PackedFloat32Array()
	g.resize(gw * gh)
	var at := func(ra: float, dec: float) -> Vector2: return plate.project(EarthFrame.radec_vec(deg_to_rad(ra), deg_to_rad(dec)))
	var disc: Vector2 = at.call(DISC[0], DISC[1])
	var bar: Vector2 = at.call(BAR[0], BAR[1])
	var neb: Vector2 = at.call(TARANTULA[0], TARANTULA[1])
	var pa := deg_to_rad(float(BAR[5]))
	var f0 := pow(10.0, -0.4 * float(DISC[2]))
	var f1 := pow(10.0, -0.4 * float(BAR[2]))
	var f2 := pow(10.0, -0.4 * 18.6)
	var wisps := FastNoiseLite.new()
	wisps.seed = 30
	wisps.frequency = 1.0 / 260.0
	wisps.fractal_octaves = 5
	wisps.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	for j in gh:
		for i in gw:
			var p := mid + Vector2((i * step - w * 0.5) * px, (h * 0.5 - j * step) * px)
			var s := f0 * exp(-(p - disc).length() / (float(DISC[3]) * 3600.0))
			var q := p - bar
			# x runs west, so position angle (north through east) turns the other way.
			var along := (-q.x * sin(pa) + q.y * cos(pa)) / (float(BAR[3]) * 3600.0)
			var across := (-q.x * cos(pa) - q.y * sin(pa)) / (float(BAR[4]) * 3600.0)
			s += f1 * exp(-0.5 * (along * along + across * across))
			var r := (p - neb).length()
			if r < 3000.0:
				# The Tarantula's arms: bright where the noise is near a ridge.
				var ridge := 1.0 - absf(wisps.get_noise_2d(p.x, p.y)) * 2.2
				var arms := pow(maxf(ridge, 0.0), 5.0)
				s += f2 * (0.25 + 1.6 * arms) / pow(1.0 + pow(r / 190.0, 2.0), 1.15)
			for k in CLUSTERS.size():
				if k == 0: continue
				var m: Array = CLUSTERS[k]
				if float(m[3]) < 45.0: continue
				var d: Vector2 = p - (at.call(m[0], m[1]) as Vector2)
				var r2 := d.length_squared() / pow(float(m[3]) * 2.6, 2.0)
				if r2 < 16.0: s += pow(10.0, -0.4 * (float(m[2]) + 0.4)) / (TAU * pow(float(m[3]) * 2.6, 2.0)) * exp(-0.5 * r2) * (0.6 + 1.2 * absf(wisps.get_noise_2d(p.x * 1.5, p.y * 1.5)))
			g[j * gw + i] = s
	out.resize(w * h)
	for j in h:
		var fy := float(j) / step
		var j0 := int(fy)
		fy -= j0
		for i in w:
			var fx := float(i) / step
			var i0 := int(fx)
			fx -= i0
			var k := j0 * gw + i0
			out[j * w + i] = lerpf(lerpf(g[k], g[k + 1], fx), lerpf(g[k + gw], g[k + gw + 1], fx), fy)
	return out

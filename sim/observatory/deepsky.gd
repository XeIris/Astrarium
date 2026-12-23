class_name DeepSky
extends RefCounted

# Galaxies for the Imager's optical frames: one smooth elliptical Sérsic profile each, of the
# published brightness and size. There are no spiral arms, dust lanes or clumps, because none of
# those were measured from anything here. Static; safe on a worker. docs/physics/kilonova.md#galaxies-in-a-frame.

## Name (and others it goes by, after "="), J2000 RA and Dec (°), total B, B − V, the 25 B mag/arcsec² isophote's
## long and short axes (′), position angle (° from north through east), Sérsic index (4 for an elliptical, 1 for a disc).
const BRIGHT := [
	["M31=NGC 224=Andromeda", 10.6847, 41.2691, 4.36, 0.92, 190.5, 61.7, 35, 2.0], ["M32=NGC 221", 10.6743, 40.8652, 9.03, 0.95, 8.7, 6.5, 170, 4.0],
	["M110=NGC 205", 10.0920, 41.6853, 8.92, 0.85, 21.9, 11.0, 170, 1.5], ["M33=NGC 598", 23.4621, 30.6599, 6.27, 0.55, 70.8, 41.7, 23, 1.0],
	["M51=NGC 5194", 202.4696, 47.1952, 8.96, 0.60, 11.2, 6.9, 163, 1.0], ["NGC 5195", 202.4983, 47.2661, 10.45, 0.90, 5.8, 4.6, 79, 2.0],
	["M81=NGC 3031", 148.8882, 69.0653, 7.89, 0.95, 26.9, 14.1, 157, 2.0], ["M82=NGC 3034", 148.9685, 69.6797, 9.30, 0.89, 11.2, 4.3, 65, 1.0],
	["M87=NGC 4486=Vir A", 187.7059, 12.3911, 9.59, 0.96, 8.3, 6.6, 170, 4.0], ["M104=NGC 4594=Sombrero", 189.9976, -11.6231, 8.98, 0.98, 8.7, 3.5, 90, 2.0],
	["NGC 253=Sculptor Galaxy", 11.8880, -25.2882, 8.04, 0.85, 27.5, 6.8, 52, 1.0], ["Cen A=NGC 5128", 201.3651, -43.0191, 7.84, 1.00, 25.7, 20.0, 35, 4.0],
	["M101=NGC 5457", 210.8023, 54.3490, 8.31, 0.45, 28.8, 26.9, 0, 1.0], ["M83=NGC 5236", 204.2538, -29.8654, 8.20, 0.66, 12.9, 11.5, 0, 1.0],
	["M49=NGC 4472", 187.4449, 8.0004, 9.37, 0.96, 10.2, 8.3, 155, 4.0], ["M60=NGC 4649", 190.9167, 11.5526, 9.81, 0.97, 7.4, 6.0, 105, 4.0],
	["M84=NGC 4374", 186.2655, 12.8870, 10.49, 0.98, 6.5, 5.6, 135, 4.0], ["M86=NGC 4406", 186.5490, 12.9462, 9.83, 0.93, 8.9, 5.8, 130, 4.0],
	["M59=NGC 4621", 190.5095, 11.6469, 10.57, 0.93, 5.4, 3.7, 165, 4.0], ["M89=NGC 4552", 188.9159, 12.5563, 10.73, 0.98, 5.1, 4.7, 0, 4.0],
	["M85=NGC 4382", 186.3502, 18.1911, 10.00, 0.89, 7.1, 5.5, 0, 3.0], ["M77=NGC 1068", 40.6696, -0.0133, 9.61, 0.74, 7.1, 6.0, 70, 2.0],
	["M74=NGC 628", 24.1739, 15.7837, 9.95, 0.56, 10.5, 9.5, 25, 1.0], ["M64=NGC 4826", 194.1821, 21.6827, 9.36, 0.84, 10.0, 5.4, 115, 1.5],
	["M63=NGC 5055", 198.9555, 42.0293, 9.31, 0.72, 12.6, 7.2, 105, 1.0], ["M94=NGC 4736", 192.7211, 41.1202, 8.99, 0.75, 11.2, 9.1, 105, 2.0],
	["M65=NGC 3623", 169.7331, 13.0922, 10.25, 0.92, 9.8, 2.9, 174, 1.0], ["M66=NGC 3627", 170.0626, 12.9915, 9.65, 0.73, 9.1, 4.2, 173, 1.0],
	["M95=NGC 3351", 160.9905, 11.7037, 10.53, 0.80, 7.4, 5.0, 13, 1.0], ["M96=NGC 3368", 161.6906, 11.8198, 10.11, 0.86, 7.6, 5.2, 5, 1.5],
	["M105=NGC 3379", 161.9566, 12.5816, 10.24, 0.96, 5.4, 4.8, 71, 4.0], ["M106=NGC 4258", 184.7396, 47.3040, 9.10, 0.69, 18.6, 7.2, 150, 1.0],
	["M108=NGC 3556", 167.8790, 55.6741, 10.69, 0.66, 8.7, 2.2, 80, 1.0], ["M109=NGC 3992", 179.3999, 53.3745, 10.60, 0.77, 7.6, 4.7, 68, 1.0],
	["M100=NGC 4321", 185.7287, 15.8223, 10.05, 0.70, 7.4, 6.3, 30, 1.0], ["M99=NGC 4254", 184.7067, 14.4164, 10.44, 0.57, 5.4, 4.7, 0, 1.0],
	["M98=NGC 4192", 183.4512, 14.9005, 10.95, 0.81, 9.8, 2.8, 155, 1.0], ["M58=NGC 4579", 189.4315, 11.8181, 10.48, 0.82, 5.9, 4.7, 95, 1.5],
	["M61=NGC 4303", 185.4789, 4.4737, 10.18, 0.53, 6.5, 5.8, 0, 1.0], ["M88=NGC 4501", 187.9967, 14.4204, 10.36, 0.73, 6.9, 3.7, 140, 1.0],
	["M90=NGC 4569", 189.2075, 13.1629, 10.26, 0.72, 9.5, 4.4, 23, 1.0], ["M91=NGC 4548", 188.8601, 14.4963, 10.96, 0.81, 5.4, 4.3, 150, 1.0],
	["M102=NGC 5866", 226.6229, 55.7633, 10.74, 0.85, 4.7, 1.9, 128, 3.0], ["NGC 891", 35.6392, 42.3491, 10.81, 0.88, 13.5, 2.5, 22, 1.0],
	["NGC 2403", 114.2142, 65.6026, 8.93, 0.47, 21.9, 12.3, 127, 1.0], ["NGC 2903", 143.0421, 21.5009, 9.68, 0.67, 12.6, 6.0, 17, 1.0],
	["NGC 3115", 151.3083, -7.7186, 9.87, 0.97, 7.2, 2.5, 43, 4.0], ["NGC 3628", 170.0709, 13.5895, 10.28, 0.80, 14.8, 3.0, 104, 1.0],
	["NGC 4565", 189.0866, 25.9877, 10.42, 0.84, 15.9, 1.9, 136, 1.0], ["NGC 4631", 190.5334, 32.5415, 9.75, 0.56, 15.5, 2.7, 86, 1.0],
	["NGC 4945", 196.3645, -49.4682, 9.30, 0.95, 20.0, 3.8, 43, 1.0], ["NGC 55", 3.7233, -39.1966, 8.42, 0.55, 32.4, 5.6, 108, 1.0],
	["NGC 300", 13.7228, -37.6844, 8.72, 0.59, 21.9, 15.5, 111, 1.0], ["NGC 1316=Fornax A", 50.6738, -37.2082, 9.42, 0.89, 12.0, 8.5, 50, 4.0],
	["NGC 1365", 53.4015, -36.1404, 10.32, 0.69, 11.2, 6.2, 32, 1.0], ["NGC 1399", 54.6212, -35.4507, 10.55, 0.96, 6.9, 6.5, 0, 4.0],
	["NGC 6744", 287.4421, -63.8575, 9.14, 0.70, 20.0, 12.9, 15, 1.0], ["NGC 6946", 308.7180, 60.1539, 9.61, 0.80, 11.5, 9.8, 60, 1.0],
	["NGC 7331", 339.2671, 34.4156, 10.35, 0.87, 10.5, 3.7, 171, 1.5], ["LMC=Large Magellanic Cloud", 80.894, -69.756, 0.91, 0.51, 645.0, 550.0, 170, 1.0],
	["SMC=Small Magellanic Cloud", 13.187, -72.829, 2.70, 0.45, 320.0, 185.0, 45, 1.0],
]
## Ellipticals and lenticulars among the neighbourhood of GW170817; the rest are drawn as discs.
const EARLY := ["NGC 4830", "NGC 4756", "NGC 4763", "NGC 4970", "NGC 4724", "NGC 4726", "NGC 5193", "NGC 5140", "NGC 5048", "IC 4296", "IC 4197", "IC 4180", "PGC 043966", "ESO 575-G029", "ESO 508-G019"]
const AS := PI / 648000.0
const TABLE := 400

static var _rows: Array = []
static var _shapes := {}
static var _lock := Mutex.new()

## Every galaxy as {name, names, dir, b, v (magnitudes), re (half-light radius along the long axis, ″), q, pa (rad), n,
## stand_in (its size and shape are guesses from its brightness)}.
static func rows() -> Array:
	_lock.lock()
	var got := _rows
	_lock.unlock()
	if not got.is_empty(): return got
	var out := []
	for g: Array in BRIGHT:
		var q: float = g[6] / g[5]
		out.append({"name": String(g[0]).get_slice("=", 0), "names": Array(String(g[0]).split("=")), "dir": EarthFrame.radec_vec(deg_to_rad(g[1]), deg_to_rad(g[2])),
			"b": g[3], "v": g[3] - g[4], "re": _re_from_d25(g[3], g[5] * 30.0, q, g[8]), "q": q, "pa": deg_to_rad(g[7]), "n": g[8], "stand_in": false})
	for g: Array in KnData.GALAXIES: out.append(_neighbour(g))
	_lock.lock()
	_rows = out
	_lock.unlock()
	return out

static func _neighbour(g: Array) -> Dictionary:
	var n: String = g[0]
	var out := {"name": n, "names": [n], "dir": EarthFrame.radec_vec(deg_to_rad(g[1]), deg_to_rad(g[2]))}
	if n == KnData.HOST:
		# The list's place is rounded to a third of an arcsecond; the new star's offset is known better than that.
		out.dir = KnData.host_dir()
		# Blanchard et al. (2017) and Palmese et al. (2017): published, unlike its neighbours'.
		out.merge({"b": 13.3, "v": 12.55, "r": 12.43, "i": 12.0, "re": 16.2, "q": 0.84, "pa": deg_to_rad(-11.0), "n": 3.9, "stand_in": false})
		return out
	var early := EARLY.has(n)
	var b: float = g[6]
	if b <= 0.0: b = 14.2 if n.begins_with("NGC") or n.begins_with("IC") else 14.8 if n.begins_with("ESO") else 15.8
	var h := absi(hash(n))
	var q := (0.7 + 0.25 * (h % 97) / 96.0) if early else (0.55 + 0.4 * (h % 97) / 96.0)
	# An elliptical like NGC 4993 has 21.2 B mag/″² inside its half-light radius; a disc's middle is Freeman's 21.65.
	var re := sqrt(pow(10.0, 0.4 * (21.2 - b - 0.7526)) / (PI * q)) if early else 1.678 * sqrt(pow(10.0, 0.4 * (21.65 - b)) / (TAU * q))
	out.merge({"b": b, "v": b - (0.92 if early else 0.65), "re": re, "q": q, "pa": PI * ((h / 97) % 180) / 180.0, "n": 4.0 if early else 1.0, "stand_in": true})
	return out

static func find(text: String) -> Dictionary:
	var t := text.strip_edges().to_lower().replace(" ", "")
	for g: Dictionary in rows():
		for n: String in g.names:
			if n.to_lower().replace(" ", "") == t: return g
	return {}

## Magnitude in a band: B and V are the catalogue's, the rest follow from B − V by Jester et al.
## (2005)'s star colours with r − i taken as half of g − r (an estimate), AB.
static func mag(g: Dictionary, band: String) -> float:
	if band == "B": return g.b
	var gr: float = (float(g.b) - float(g.v) - 0.22) / 0.98
	var vg: float = g.v + 0.59 * gr + 0.01
	match band:
		"g": return vg
		"r", "R": return g.get("r", vg - gr)
		"i", "I": return g.get("i", vg - 1.5 * gr)
		"u", "U": return vg + 1.0 + gr
		"z", "Y": return vg - 1.8 * gr
	return g.v

## Quasars, points to every telescope here: J2000 degrees, V and B − V, rounded. 3C 279 and OJ 287 vary by magnitudes.
const QUASARS := [[187.27792, 2.05239, 12.9, 0.21], [194.04653, -5.78931, 16.0, 0.3], [133.70365, 20.10851, 14.8, 0.45], [263.26127, -13.08043, 18.0, 0.5], [291.21273, -29.24170, 17.5, 0.4]]

static func quasars(c: DVec3, radius: float) -> Array:
	return QUASARS.map(func(q): return [EarthFrame.radec_vec(deg_to_rad(q[0]), deg_to_rad(q[1])), q[2], q[3]]).filter(func(q): return (q[0] as DVec3).dot(c) > cos(radius))

## Magnitude in an instrument's own filter: the Swope's are mag()'s, the others' by a star of the galaxy's colour.
static func through(g: Dictionary, row: Dictionary) -> float:
	if not row.has("filter"): return g.v
	return mag(g, String(row.band_name)) if row.get("ab", false) else BandColour.through(BandColour.star(g.v, g.b - g.v), row)

## Those whose light may reach a circle of `radius` (rad) about `c`.
static func near(c: DVec3, radius: float) -> Array:
	return rows().filter(func(g): return (g.dir as DVec3).dot(c) >= cos(minf(radius + reach(g) * AS, PI)))

## How far out a galaxy is drawn, ″: the profile goes on for ever, its light does not.
static func reach(g: Dictionary) -> float:
	return g.re * (12.0 if g.n > 2.5 else 10.0 if g.n > 1.2 else 6.0)

# THE PROFILE

## b(n), the half-light radius's coefficient (Ciotti & Bertin 1999).
static func b_of(n: float) -> float:
	return 2.0 * n - 1.0 / 3.0 + 0.009876 / n

## Light per unit area at x half-light radii, normalised to 1 over the plane, on TABLE steps even in √x: {f, k}.
static func shape(n: float) -> Dictionary:
	_lock.lock()
	var got: Dictionary = _shapes.get(n, {})
	_lock.unlock()
	if not got.is_empty(): return got
	var b := b_of(n)
	var xm := 14.0
	var f := PackedFloat64Array()
	for i in TABLE + 1:
		var x := pow(sqrt(xm) * i / TABLE, 2.0)
		f.append(exp(-b * pow(x, 1.0 / n)))
	# ∫ 2πx e^(−b x^(1/n)) dx, by quadrature even in √x.
	var total := 0.0
	var m := 20000
	for i in m:
		var s := (i + 0.5) / m * 12.0
		var x := s * s
		total += TAU * x * exp(-b * pow(x, 1.0 / n)) * 2.0 * s * 12.0 / m
	for i in f.size(): f[i] /= total
	got = {"f": f, "k": TABLE / sqrt(xm)}
	_lock.lock()
	_shapes[n] = got
	_lock.unlock()
	return got

static func value(s: Dictionary, x: float) -> float:
	var f: PackedFloat64Array = s.f
	var u: float = sqrt(x) * s.k
	var i := int(u)
	return lerpf(f[i], f[i + 1], u - i) if i < TABLE else 0.0

## The half-light radius (″) that puts surface brightness 25 at `a` ″ along the long axis of a galaxy of magnitude `m`.
static func _re_from_d25(m: float, a: float, q: float, n: float) -> float:
	var s := shape(n)
	var sb := func(re: float) -> float: return m - 2.5 * U.log10(maxf(value(s, a / re), 1e-30) / (re * re * q))
	# Two sizes can do it; the galaxy is the compact one, below the size whose light at `a` is brightest.
	var top := a / 12.0
	var re := top
	while re < a * 1.5:
		if sb.call(re) < sb.call(top): top = re
		re *= 1.05
	if sb.call(top) > 25.0: return top
	var lo := a / 13.5
	var hi := top
	for i in 40:
		var mid := sqrt(lo * hi)
		if sb.call(mid) > 25.0: lo = mid
		else: hi = mid
	return sqrt(lo * hi)

## Add the galaxies near `c` to a frame of w² pixels of `p` rad, `rate` giving electrons for a magnitude in `row`'s filter.
## Returns how many were drawn.
static func paint(e: PackedFloat32Array, w: int, c: DVec3, east: DVec3, north: DVec3, p: float, row: Dictionary, rate: Callable) -> int:
	var half := w * 0.5
	var drawn := 0
	for g: Dictionary in near(c, half * p * 1.4143):
		var k: float = (g.dir as DVec3).dot(c)
		if k <= 0.0: continue
		var cx: float = half - (g.dir as DVec3).dot(east) / k / p
		var cy: float = half - (g.dir as DVec3).dot(north) / k / p
		var re: float = g.re * AS / p
		var s := shape(g.n)
		var unit: float = rate.call(through(g, row)) / (re * re * g.q)
		var far: float = reach(g) * AS / p
		# Its light there, taken off everywhere, so that it ends in nothing and not in an edge.
		var rim := value(s, reach(g) / float(g.re))
		# Long axis at the position angle: north is up, east is left.
		var ux := -sin(g.pa)
		var uy := -cos(g.pa)
		drawn += 1
		for j in range(maxi(floori(cy - far), 0), mini(ceili(cy + far), w - 1) + 1):
			for i in range(maxi(floori(cx - far), 0), mini(ceili(cx + far), w - 1) + 1):
				var dx := i + 0.5 - cx
				var dy := j + 0.5 - cy
				var d := dx * dx + dy * dy
				if d > far * far: continue
				# The middle of an elliptical is far sharper than a pixel.
				var ss := 12 if d < 4.0 else 4 if d < 36.0 else 1
				var sum := 0.0
				for b in ss:
					var y := dy + (b + 0.5) / ss - 0.5
					for a in ss:
						var x := dx + (a + 0.5) / ss - 0.5
						var l := x * ux + y * uy
						var m := x * uy - y * ux
						sum += maxf(value(s, sqrt(l * l + m * m / (g.q * g.q)) / re) - rim, 0.0)
				e[j * w + i] += unit * sum / (ss * ss)
	return drawn

class_name Sl9Measure
extends RefCounted

# What the player reads off the frames: the planet's place in each, a plume's height, a site's
# position and its ring, then the fits. Everything here uses the frame's pixels, the header's
# geometry and published constants (distance, figure, spin, gravity), never the model's own
# numbers. docs/physics/sl9.md.

static func _px(f: Dictionary, x: float, y: float) -> float:
	var w: int = f.w
	var fx := clampf(x - 0.5, 0.0, w - 1.001)
	var fy := clampf(y - 0.5, 0.0, w - 1.001)
	var i := int(fx)
	var j := int(fy)
	var e: PackedFloat32Array = f.e
	return lerpf(lerpf(e[j * w + i], e[j * w + i + 1], fx - i), lerpf(e[(j + 1) * w + i], e[(j + 1) * w + i + 1], fx - i), fy - j) - float(f.sky_e) - float(f.dark_e)

## Where the brightness first falls under `part` of its value 14 px further in, going outward
## along `u` through the limb point `p`; NAN when it never does.
static func _edge(read: Callable, p: Vector2, u: Vector2, part: float) -> float:
	var inside := 0.0
	for k in 5: inside += float(read.call(p - u * (14.0 + k))) / 5.0
	if inside <= 0.0: return NAN
	var last: float = read.call(p - u * 14.0)
	var s := -13.5
	while s < 9.0:
		var v: float = read.call(p + u * s)
		if v < inside * part: return s - 0.5 * (inside * part - v) / maxf(last - v, 1e-6)
		last = v
		s += 0.5
	return NAN

static func _median(a: Array) -> float:
	var b := a.duplicate()
	b.sort()
	return b[b.size() / 2]

## Find Jupiter in a frame by its edge: the header's geometry moved to fit, with the fit's rms
## (px) and the number of edge points. Falls back on the header with too little edge.
static func register(f: Dictionary) -> Dictionary:
	var g: JupiterGeom = f.geom
	var row := Telescopes.with_filter(Telescopes.INSTRUMENTS[f.chip], f.filter)
	var k: float = JupiterDisc.look(row).k
	var w: int = f.w
	var sig: float = maxf(float(f.fwhm) / 2.3548 / float(f.pixel), 0.45)
	# The same edge on a featureless planet at the header's place, blurred by three samples.
	var bare := func(q: Vector2) -> float:
		var s := 0.0
		for a in [[0.0, 0.0, 2.0], [1.22, 0.0, 1.0], [-1.22, 0.0, 1.0], [0.0, 1.22, 1.0], [0.0, -1.22, 1.0]]:
			var h := g.hit(q.x + a[0] * sig, q.y + a[1] * sig)
			if h == null: continue
			var nn := JupiterGeom.normal(h)
			var m0 := nn.dot(g.s)
			var m := nn.dot(g.o)
			if m0 > 0.0 and m > 0.0: s += a[2] * pow(m0, k) * pow(m, k - 1.0)
		return s / 6.0
	var real := func(q: Vector2) -> float: return _px(f, q.x, q.y)
	var rows := []
	for n in 300:
		var a := n * TAU / 300.0
		var u := Vector2(cos(a), sin(a))
		# Out from the centre until the planet ends.
		var lo := 0.85 * g.r_px
		var hi := 1.05 * g.r_px
		for i in 18:
			var m := (lo + hi) * 0.5
			var h := g.hit(g.cx + u.x * m, g.cy + u.y * m)
			if h != null and JupiterGeom.normal(h).dot(g.s) > 0.0: lo = m
			else: hi = m
		var p := Vector2(g.cx, g.cy) + u * lo
		if p.x < 22.0 or p.y < 22.0 or p.x > w - 22.0 or p.y > w - 22.0: continue
		var want := _edge(bare, p, u, 0.3)
		var got := _edge(real, p, u, 0.3)
		if is_nan(want) or is_nan(got) or absf(got - want) > 7.0: continue
		rows.append([u, got - want])
	var out := {"geom": g, "rms": NAN, "points": rows.size(), "shift": Vector2.ZERO}
	if rows.size() < 12: return out
	# A scar on the limb spoils a stretch of it: start from the medians and drop what is far out.
	var mean_u := Vector2.ZERO
	for r: Array in rows: mean_u += r[0]
	mean_u = mean_u.normalized()
	var sh := mean_u * _median(rows.map(func(r: Array) -> float: return float(r[1]) / maxf((r[0] as Vector2).dot(mean_u), 0.3)))
	for pass_n in 4:
		var from := sh
		var cut := clampf(4.0 * _median(rows.map(func(r: Array) -> float: return absf(float(r[1]) - (r[0] as Vector2).dot(from)))), 0.25, 2.5)
		var sxx := 0.0; var sxy := 0.0; var syy := 0.0; var bx := 0.0; var by := 0.0
		var ss := 0.0
		var used := 0
		for r: Array in rows:
			var u: Vector2 = r[0]
			if absf(float(r[1]) - u.dot(sh)) > cut: continue
			sxx += u.x * u.x; sxy += u.x * u.y; syy += u.y * u.y
			bx += u.x * float(r[1]); by += u.y * float(r[1])
			used += 1
		# Half a pixel's worth of trust in the header, so a short arc cannot slide along itself.
		var hold := 0.5
		sxx += hold; syy += hold
		var det := sxx * syy - sxy * sxy
		if used < 12: return out
		sh = Vector2((bx * syy - by * sxy) / det, (by * sxx - bx * sxy) / det)
		for r: Array in rows:
			var q := float(r[1]) - (r[0] as Vector2).dot(sh)
			if absf(q) <= cut: ss += q * q
		out.rms = sqrt(ss / maxf(used - 2, 1.0))
	var fit := JupiterGeom.new()
	fit.ax = g.ax; fit.o = g.o; fit.s = g.s; fit.e = g.e; fit.n = g.n; fit.r_px = g.r_px
	fit.cx = g.cx + sh.x
	fit.cy = g.cy + sh.y
	out.geom = fit
	out.shift = sh
	return out

## The height above the clouds that a point (px) stands for, over the site at (lat, lon) in
## degrees: its distance from the site along the projected vertical, km. The vertical leans only
## a few degrees out of the sky's plane, so this is the height itself to a percent.
static func height_at(g: JupiterGeom, lat: float, lon_w: float, p: Vector2) -> float:
	var a := g.px_of(JupiterGeom.point(deg_to_rad(lat), deg_to_rad(-lon_w)))
	var b := g.px_of(JupiterGeom.point(deg_to_rad(lat), deg_to_rad(-lon_w), 1000.0))
	return (p - a).dot((b - a).normalized()) * Sl9Data.RE / g.r_px

## The plume's top in a frame, km. Along lines parallel to the site's vertical, the brightness
## near the edge of a thin ball goes as the square root of the depth, so its square runs straight
## to zero at the edge; the edges of neighbouring lines trace the ball's round top. What the
## telescope's blur adds is found by the same steps on a model edge, and taken off.
## `click` (px) picks the plume; without it all the sky beside the site is searched.
static func plume(f: Dictionary, g: JupiterGeom, click := Vector2(NAN, NAN)) -> Dictionary:
	var s := Sl9Data.frag(f.key)
	var lat: float = s.lat
	var lon: float = s.lon_w
	var a := g.px_of(JupiterGeom.point(deg_to_rad(lat), deg_to_rad(-lon)))
	var b := g.px_of(JupiterGeom.point(deg_to_rad(lat), deg_to_rad(-lon), 1000.0))
	var u := (b - a).normalized()
	var side := Vector2(-u.y, u.x)
	var km := Sl9Data.RE / g.r_px
	var noise := sqrt(float(f.sky_e) + float(f.dark_e) + float(f.read) * float(f.read))
	var mid := roundi((click - a).dot(side)) if is_finite(click.x) else 0
	var reach := 10 if is_finite(click.x) else 26
	var edges := []
	for off in range(mid - reach, mid + reach + 1):
		var prof := PackedFloat64Array()
		var top := 0
		for n in 80:
			var q := a + u * (n * 0.5) + side * off
			var h := g.hit(q.x, q.y)
			# Off the planet, or in its night: nothing there but the plume.
			prof.append(_px(f, q.x, q.y) if h == null or JupiterGeom.normal(h).dot(g.s) < -0.02 else 0.0)
			if prof[n] > prof[top]: top = n
		if prof[top] < 5.0 * noise: continue
		var edge := _root_edge(prof, top, noise)
		if is_finite(edge): edges.append([float(off), edge, prof[top], _fall(prof, top)])
	# A plume is thousands of km wide. Particle hits and noise cross seven of these lines at most.
	if edges.size() < 10: return {}
	# The round top: a parabola through the edges, twice, dropping what a cosmic ray moved.
	var fit := []
	var use := edges
	for pass_n in 3:
		fit = _parabola(use)
		if fit.is_empty(): return {}
		var res := use.map(func(q: Array) -> float: return absf(float(q[1]) - (fit[0] + fit[1] * float(q[0]) + fit[2] * float(q[0]) * float(q[0]))))
		var cut := maxf(3.0 * _median(res), 0.4)
		var keep := []
		for i in use.size():
			if res[i] <= cut: keep.append(use[i])
		if keep.size() < 5: break
		use = keep
	var x := clampf(-fit[1] / (2.0 * fit[2]) if fit[2] < -1e-4 else float(use[use.size() / 2][0]), float(use[0][0]), float(use[use.size() - 1][0]))
	var edge: float = fit[0] + fit[1] * x + fit[2] * x * x
	var peak := 0.0
	for q: Array in use: peak = maxf(peak, q[2])
	# Only what rises out of Jupiter's shadow is lit, and that height is geometry.
	var dark := JupiterGeom.clear_height(deg_to_rad(lat), deg_to_rad(-lon), g.s) / km
	edge = _true_edge(edge, _median(use.map(func(q: Array) -> float: return q[3])), maxf(float(f.fwhm) / 2.3548 / float(f.pixel), 0.4), clampf(1.0 / maxf(-2.0 * fit[2], 0.01), 8.0, 45.0), dark, noise / peak)
	var snr := peak / noise
	# A third of a pixel for finding the planet, and the edge's own scatter.
	var sig := km * sqrt(0.12 + pow(3.0 / snr, 2.0) + pow(0.6 / sqrt(use.size()), 2.0))
	return {"km": edge * km, "sigma": sig, "at": a + u * edge + side * x, "t": f.t, "snr": snr, "cos": (b - a).length() / 1000.0 * km}

## Where the square of a profile (half-pixel steps, brightest at `top`) runs out, px.
static func _root_edge(prof: PackedFloat64Array, top: int, noise: float) -> float:
	var last := prof.size() - 1
	var peak := prof[top]
	var n0 := top
	while n0 < last and prof[n0] > 0.66 * peak: n0 += 1
	var n1 := n0
	while n1 < last and prof[n1] > maxf(0.15 * peak, 2.5 * noise): n1 += 1
	var sx := 0.0; var sy := 0.0; var sxx := 0.0; var sxy := 0.0; var c := 0
	for n in range(maxi(n0 - 1, 0), n1 + 1):
		var y := prof[n] * absf(prof[n])
		sx += n; sy += y; sxx += n * n; sxy += n * y; c += 1
	if c < 3: return NAN
	var slope := (c * sxy - sx * sy) / (c * sxx - sx * sx)
	return (sx - sy / slope) / c * 0.5 if slope < 0.0 else NAN

## How far a profile takes to fall from 80% of its peak to 25%, px.
static func _fall(prof: PackedFloat64Array, top: int) -> float:
	var at := [0.0, 0.0]
	for k in 2:
		var want := prof[top] * (0.8 if k == 0 else 0.25)
		var n := top
		while n < prof.size() - 1 and prof[n + 1] > want: n += 1
		if n < prof.size() - 1: at[k] = n + clampf((prof[n] - want) / maxf(prof[n] - prof[n + 1], 1e-9), 0.0, 1.0)
	return (at[1] - at[0]) * 0.5

## The edge a ball of debris must have for `_root_edge` to read `seen`: a ball of radius `ball`
## px, lit above `dark` px, blurred by `sigma` px. How thick the debris is comes from how
## steeply the profile falls (`fall`).
static func _true_edge(seen: float, fall: float, sigma: float, ball: float, dark: float, noise: float) -> float:
	# Reading between pixels blurs by a sixth of a pixel squared.
	var s := sqrt(sigma * sigma + 1.0 / 6.0)
	var edge := seen
	for it in 4:
		var last := []
		var shift := 0.0
		for thick: float in [0.4, 1.0, 2.5, 6.0, 15.0, 40.0]:
			var m := _model_edge(edge, s, ball, dark, thick, noise)
			if m.is_empty(): continue
			if last.is_empty() or fall <= float(last[1]):
				var t := clampf((float(last[1]) - fall) / maxf(float(last[1]) - float(m[1]), 1e-6), 0.0, 1.0) if not last.is_empty() else 1.0
				shift = lerpf(float(last[0]) if not last.is_empty() else m[0], m[0], t)
			last = m
		edge = seen - shift
	return edge

## [shift of `_root_edge`, `_fall`] for one model ball.
static func _model_edge(edge: float, s: float, ball: float, dark: float, thick: float, noise: float) -> Array:
	var prof := PackedFloat64Array()
	var top := 0
	var from := edge - 25.0
	for n in 80:
		var x := from + n * 0.5
		var v := 0.0
		var w := 0.0
		for k in range(-12, 13):
			var g := exp(-0.5 * pow(k * 0.25, 2.0))
			var at := x + k * 0.25 * s
			var d := edge - at
			w += g
			if d > 0.0 and at > dark: v += g * (1.0 - exp(-thick * sqrt(d * maxf(2.0 * ball - d, 0.0)) / ball))
		prof.append(v / w)
		if prof[n] > prof[top]: top = n
	if prof[top] <= 0.0: return []
	var e := _root_edge(prof, top, noise * prof[top])
	return [from + e - edge, _fall(prof, top)] if is_finite(e) else []

## Least squares y = a + b x + c x² through [[x, y, …]].
static func _parabola(p: Array) -> Array:
	var m := [0.0, 0.0, 0.0, 0.0, 0.0]
	var r := [0.0, 0.0, 0.0]
	for q: Array in p:
		var x: float = q[0]
		var pw := 1.0
		for i in 5:
			m[i] += pw
			if i < 3: r[i] += pw * float(q[1])
			pw *= x
	var d: float = m[0] * (m[2] * m[4] - m[3] * m[3]) - m[1] * (m[1] * m[4] - m[3] * m[2]) + m[2] * (m[1] * m[3] - m[2] * m[2])
	if absf(d) < 1e-9: return []
	var a: float = r[0] * (m[2] * m[4] - m[3] * m[3]) - m[1] * (r[1] * m[4] - m[3] * r[2]) + m[2] * (r[1] * m[3] - m[2] * r[2])
	var b: float = m[0] * (r[1] * m[4] - r[2] * m[3]) - r[0] * (m[1] * m[4] - m[3] * m[2]) + m[2] * (m[1] * r[2] - r[1] * m[2])
	var c: float = m[0] * (m[2] * r[2] - m[3] * r[1]) - m[1] * (m[1] * r[2] - r[1] * m[2]) + r[0] * (m[1] * m[3] - m[2] * m[2])
	return [a / d, b / d, c / d]

## Fit h = v τ − ½ g τ² to heights [{t, km, sigma, cos}] (three or more): {v, t0, top} with
## errors. `cos` is the lean of the site's vertical from the sky's plane, which foreshortens the
## fall but not the ball's growth.
## `guess` is a first idea of the impact time, s. A frame far off the curve the rest agree on is left out (`dropped`).
static func ballistic(pts: Array, guess: float) -> Dictionary:
	var out := _throw(pts, guess)
	if pts.size() < 4 or (not out.is_empty() and float(out.chi2) < 9.0 * (pts.size() - 2)): return out
	var best := {}
	for i in pts.size():
		var t := _throw(pts.slice(0, i) + pts.slice(i + 1), guess)
		if not t.is_empty() and (best.is_empty() or float(t.chi2) < float(best.chi2)):
			best = t
			best.dropped = i
	return best if not best.is_empty() and (out.is_empty() or float(out.chi2) - float(best.chi2) > 25.0) else out

static func _throw(pts: Array, guess: float) -> Dictionary:
	if pts.size() < 2: return {}
	var g := Sl9Data.G_JUP
	var v := 11.0
	var t0 := guess
	var cov := []
	var chi := 0.0
	for it in 40:
		var a := 0.0; var b := 0.0; var c := 0.0; var p := 0.0; var q := 0.0
		chi = 0.0
		for r: Dictionary in pts:
			var s: float = float(r.t) - t0
			var w: float = 1.0 / pow(float(r.sigma), 2.0)
			var gc: float = g * float(r.get("cos", 1.0))
			var res: float = float(r.km) - (v * s - 0.5 * gc * s * s)
			var dt := -(v - gc * s)
			a += w * s * s; b += w * s * dt; c += w * dt * dt
			p += w * s * res; q += w * dt * res
			chi += w * res * res
		var det := a * c - b * b
		if det <= 1e-12 * a * c: return {}
		var dv := (p * c - q * b) / det
		var d0 := (q * a - p * b) / det
		v += clampf(dv, -3.0, 3.0)
		t0 += clampf(d0, -120.0, 120.0)
		cov = [c / det, a / det]
		if absf(dv) < 1e-6 and absf(d0) < 1e-4: break
	if v < 3.0 or v > 30.0: return {}
	var k := sqrt(maxf(chi / maxf(pts.size() - 2, 1.0), 1.0))
	return {"v": v, "v_sigma": sqrt(cov[0]) * k, "t0": t0, "t0_sigma": sqrt(cov[1]) * k, "top": v * v / (2.0 * g), "top_sigma": v / g * sqrt(cov[0]) * k, "chi2": chi, "n": pts.size()}

## Where the site's dark (in methane, bright) core lies: {lat, lon_w, at (px)}, by the centroid
## of what departs most from its surroundings near `click`, or near the header's place.
static func core(f: Dictionary, g: JupiterGeom, click := Vector2(NAN, NAN)) -> Dictionary:
	var s := Sl9Data.frag(f.key)
	var at := click if is_finite(click.x) else g.px_of(JupiterGeom.point(deg_to_rad(float(s.lat)), deg_to_rad(-float(s.lon_w))))
	var sgn := 1.0 if f.filter == "F893N" else -1.0
	for it in 6:
		var h := g.hit(at.x, at.y)
		if h == null: return {}
		var ll := JupiterGeom.lat_lon(h)
		var xs := []
		var vals := []
		for n in range(-10, 11):
			for m in range(-10, 11):
				if n * n + m * m > 100: continue
				var d := Vector2(m, n) * 150.0
				var q := offset_px(g, ll[0], ll[1], d.x, d.y)
				if not is_finite(q.x): continue
				xs.append(d)
				vals.append(sgn * _px(f, q.x, q.y))
		if vals.size() < 60: return {}
		var sorted := vals.duplicate()
		sorted.sort()
		var cut: float = lerpf(sorted[int(sorted.size() * 0.3)], sorted[sorted.size() - 3], 0.55)
		var sum := Vector2.ZERO
		var tot := 0.0
		for i in vals.size():
			var c := maxf(float(vals[i]) - cut, 0.0)
			sum += (xs[i] as Vector2) * c
			tot += c
		if tot <= 0.0: return {}
		var move := sum / tot
		at = offset_px(g, ll[0], ll[1], move.x, move.y)
		if move.length() < 12.0: break
	var h := g.hit(at.x, at.y)
	if h == null: return {}
	var ll := JupiterGeom.lat_lon(h)
	return {"lat": rad_to_deg(ll[0]), "lon_w": fposmod(-rad_to_deg(ll[1]), 360.0), "at": at}

## The pixel `x` km east and `y` km north of (lat, lon) rad on the clouds; NAN off the lit disc.
static func offset_px(g: JupiterGeom, lat: float, lon: float, x: float, y: float) -> Vector2:
	var la := lat + y / Sl9Data.R_SITE
	var lo := lon + x / (Sl9Data.R_SITE * cos(lat + y * 0.5 / Sl9Data.R_SITE))
	var p := JupiterGeom.point(la, lo)
	var nn := JupiterGeom.normal(p)
	if nn.dot(g.o) < 0.15 or nn.dot(g.s) < 0.08: return Vector2(NAN, NAN)
	return g.px_of(p)

## Radial bins and the farthest looked at round a site, km.
const BIN := 75.0
const RMAX := 9000.0

## Brightness along rays from a site's core, each divided by its own smooth trend so belts and
## the limb's darkening drop out: {rays [[azimuth (rad), values, first, last]], r (km), v}: r and
## v are the mean over all azimuths. Those within 100° of the debris' south-eastern side are left out.
static func profile(f: Dictionary, g: JupiterGeom, c: Dictionary) -> Dictionary:
	var nb := int(RMAX / BIN)
	var lat := deg_to_rad(float(c.lat))
	var lon := deg_to_rad(-float(c.lon_w))
	var rays := []
	var win := int(1300.0 / BIN)
	var b0 := int(1200.0 / BIN)
	for n in 72:
		var az := n * 5.0
		if absf(wrapf(az - Sl9Scars.AXIS, -180.0, 180.0)) < 100.0: continue
		var ray := PackedFloat64Array()
		ray.resize(nb)
		var good := 0
		for b in nb:
			var r := (b + 0.5) * BIN
			var q := offset_px(g, lat, lon, r * sin(deg_to_rad(az)), r * cos(deg_to_rad(az)))
			if not is_finite(q.x) or q.x < 2.0 or q.y < 2.0 or q.x > float(f.w) - 2.0 or q.y > float(f.w) - 2.0: break
			ray[b] = maxf(_px(f, q.x, q.y), 1.0)
			good = b + 1
		if good - win <= b0 + 10: continue
		var flat := PackedFloat64Array()
		flat.resize(nb)
		for b in range(b0, good - win):
			# The trend: the median of what lies within 1,300 km along the ray.
			var near := ray.slice(b - mini(win, b), b + win + 1)
			near.sort()
			flat[b] = ray[b] / near[near.size() / 2]
		rays.append([deg_to_rad(az), flat, b0, good - win])
	var out := {"rays": rays, "r": PackedFloat64Array(), "v": PackedFloat64Array()}
	_mean(out, 0.0, 0.0)
	return out

## The mean over azimuth about a centre moved (x, y) km east and north.
static func _mean(p: Dictionary, x: float, y: float) -> void:
	var nb := int(RMAX / BIN)
	var sum := PackedFloat64Array(); sum.resize(nb)
	var cnt := PackedFloat64Array(); cnt.resize(nb)
	for q: Array in p.rays:
		var move: float = (x * sin(q[0]) + y * cos(q[0])) / BIN
		var v: PackedFloat64Array = q[1]
		for b in nb:
			var at := b + move
			var i := floori(at)
			if i < q[2] or i + 1 >= q[3]: continue
			sum[b] += lerpf(v[i], v[i + 1], at - i)
			cnt[b] += 1.0
	var r := PackedFloat64Array()
	var o := PackedFloat64Array()
	for b in nb:
		if cnt[b] < 12.0: continue
		r.append((b + 0.5) * BIN)
		o.append(sum[b] / cnt[b])
	p.r = r
	p.v = o

## The ring near `guess` km (or the strongest round dip beyond 1,900 km): {km, sigma, depth, x, y}.
## The circle's own centre is free, (x, y) km from the core, since the core's middle is hard to
## tell from the streak beside it.
static func ring(f: Dictionary, prof: Dictionary, guess := NAN) -> Dictionary:
	var sgn := 1.0 if f.filter == "F893N" else -1.0
	var x := 0.0
	var y := 0.0
	var fit := _dip_fit(prof, sgn, guess)
	if fit.is_empty(): return {}
	var step := 160.0
	while step > 15.0:
		var moved := false
		for d: Array in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			var nx: float = x + d[0] * step
			var ny: float = y + d[1] * step
			if absf(nx) > 700.0 or absf(ny) > 700.0: continue
			_mean(prof, nx, ny)
			var t := _dip_fit(prof, sgn, fit.km)
			if t.is_empty() or float(t.depth) * sqrt(260.0 / float(t.width)) <= float(fit.depth) * sqrt(260.0 / float(fit.width)) * 1.001: continue
			fit = t; x = nx; y = ny
			moved = true
		if not moved: step *= 0.5
	_mean(prof, x, y)
	fit.x = x
	fit.y = y
	fit.t = f.t
	return fit

## A Gaussian dip on a sloping level through the mean profile: depth, level and slope are linear,
## place and width by descent.
static func _dip_fit(prof: Dictionary, sgn: float, guess: float) -> Dictionary:
	var r: PackedFloat64Array = prof.r
	var v: PackedFloat64Array = prof.v
	if r.size() < 20: return {}
	var best := -1
	for i in range(2, r.size() - 2):
		if (absf(r[i] - guess) > 700.0) if is_finite(guess) else (r[i] < 1900.0 or r[i] > 5200.0): continue
		if best < 0 or sgn * v[i] > sgn * v[best]: best = i
	if best < 0: return {}
	var at := r[best]
	var wid := 260.0
	var err := INF
	var amp := 0.0
	var step := 160.0
	while step > 4.0:
		var moved := false
		for t: Array in [[0.0, 0.0], [step, 0.0], [-step, 0.0], [0.0, step * 0.6], [0.0, -step * 0.6]]:
			var c := at + float(t[0])
			var s := clampf(wid + float(t[1]), 120.0, 520.0)
			var a := _dip(r, v, r[best], c, s)
			if a[0] < err * (1.0 - 1e-6):
				err = a[0]; amp = a[1]; at = c; wid = s
				moved = true
		if not moved: step *= 0.5
	var sigma_v := sqrt(err)
	if sgn * amp < 3.0 * sigma_v / sqrt(wid / BIN): return {}
	# Finding the middle of a dip of this depth in the scatter left, and a quarter of a pixel.
	var sig := sqrt(pow(wid * sigma_v / absf(amp) / sqrt(1.8 * wid / BIN), 2.0) + 40.0 * 40.0)
	return {"km": at, "sigma": sig, "depth": absf(amp), "width": wid}

static func _dip(r: PackedFloat64Array, v: PackedFloat64Array, mid: float, c: float, s: float) -> Array:
	var n := 0.0; var x1 := 0.0; var x2 := 0.0; var g1 := 0.0; var g2 := 0.0; var gx := 0.0
	var y1 := 0.0; var xy := 0.0; var gy := 0.0; var yy := 0.0
	for i in r.size():
		if absf(r[i] - mid) > 900.0: continue
		var g := exp(-0.5 * pow((r[i] - c) / s, 2.0))
		var x := (r[i] - mid) / 900.0
		n += 1.0; x1 += x; x2 += x * x; g1 += g; g2 += g * g; gx += g * x
		y1 += v[i]; xy += x * v[i]; gy += g * v[i]; yy += v[i] * v[i]
	# Level and slope taken out first, then the dip's depth.
	var d := n * x2 - x1 * x1
	if n < 10.0 or d <= 1e-12: return [INF, 0.0]
	var b0 := (g1 * x2 - gx * x1) / d
	var b1 := (n * gx - x1 * g1) / d
	var c0 := (y1 * x2 - xy * x1) / d
	var c1 := (n * xy - x1 * y1) / d
	var gg := g2 - b0 * g1 - b1 * gx
	if gg <= 1e-12: return [INF, 0.0]
	var amp := (gy - b0 * y1 - b1 * xy) / gg
	var rest := yy - c0 * y1 - c1 * xy - amp * amp * gg
	return [maxf(rest, 0.0) / (n - 5.0), amp]

## What the clouds and old scars round a site bend its ring's speed by, m/s: the same in every frame
## of that site, so more frames do not average it away. From simulated weeks with known speeds.
const RING_SYS := 14.0

## Radius against time since the impact for one or more sites: one speed, each site its own
## starting radius. `pts`: [{key, age (s), km, sigma}]. {v, sigma (m/s), r0 {key: km}, n, chi2,
## dropped (indices)}. A reading more than five of its own errors from the line through its
## site's others has caught some other edge, and is left out while three remain to say so.
static func ring_fit(pts: Array) -> Dictionary:
	var dropped := []
	var out := _line(pts, dropped)
	while not out.is_empty() and float(out.chi2) > 9.0 * maxf(int(out.n) - int(out.sites) - 1, 1.0):
		var best := {}
		var which := -1
		for i in pts.size():
			if dropped.has(i): continue
			var t := _line(pts, dropped + [i])
			if t.is_empty() or int(t.n) < int(t.sites) + 2: continue
			if best.is_empty() or float(t.chi2) < float(best.chi2):
				best = t
				which = i
		if best.is_empty() or float(out.chi2) - float(best.chi2) < 25.0: break
		dropped.append(which)
		out = best
	if not out.is_empty(): out.dropped = dropped
	return out

static func _line(pts: Array, skip: Array) -> Dictionary:
	var by := {}
	for i in pts.size():
		if skip.has(i): continue
		var p: Dictionary = pts[i]
		if not by.has(p.key): by[p.key] = []
		by[p.key].append(p)
	var top := 0.0
	var bot := 0.0
	var used := 0
	var sites := 0
	var mean := {}
	for k: String in by:
		var w := 0.0; var t := 0.0; var r := 0.0
		for p: Dictionary in by[k]:
			var q := 1.0 / pow(float(p.sigma), 2.0)
			w += q; t += q * float(p.age); r += q * float(p.km)
		mean[k] = [t / w, r / w]
		if (by[k] as Array).size() < 2: continue
		sites += 1
		for p: Dictionary in by[k]:
			var q := 1.0 / pow(float(p.sigma), 2.0)
			var d: float = float(p.age) - t / w
			top += q * d * (float(p.km) - r / w)
			bot += q * d * d
			used += 1
	if bot <= 0.0: return {}
	var v := top / bot
	var chi := 0.0
	var r0 := {}
	for k: String in by:
		r0[k] = float(mean[k][1]) - v * float(mean[k][0])
		if (by[k] as Array).size() < 2: continue
		for p: Dictionary in by[k]: chi += pow((float(p.km) - r0[k] - v * float(p.age)) / float(p.sigma), 2.0)
	var scale := sqrt(maxf(chi / maxf(used - sites - 1, 1.0), 1.0)) if used > sites + 1 else 1.0
	return {"v": v * 1000.0, "sigma": sqrt(pow(1000.0 / sqrt(bot) * scale, 2.0) + RING_SYS * RING_SYS / sites), "r0": r0, "n": used, "sites": sites, "chi2": chi}

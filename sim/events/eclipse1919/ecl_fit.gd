class_name EclFit
extends RefCounted

# From measured shifts to a deflection, by the paper's own equations: the camera may have moved the stars by a shift,
# a turn and a stretch in each axis (six unknowns), and gravity by an amount that falls as 1/r from the Sun (one).
#   Dx = a·x + b·y + c + α·Ex,   Dy = d·x + e·y + f + α·Ey
# docs/physics/eclipse1919.md#the-reduction.

## Weighted least squares: `rows` of coefficients, `y`, one weight. {x, cov (per unit weight), rss}, or {} if singular.
static func solve(rows: Array, y: PackedFloat64Array) -> Dictionary:
	var n: int = rows[0].size()
	var a := []
	for i in n:
		var r := PackedFloat64Array()
		r.resize(2 * n + 1)
		r[n + 1 + i] = 1.0
		a.append(r)
	for k in rows.size():
		for i in n:
			for j in n: a[i][j] += rows[k][i] * rows[k][j]
			a[i][n] += rows[k][i] * y[k]
	for i in n:
		var p := i
		for r in range(i + 1, n):
			if absf(a[r][i]) > absf(a[p][i]): p = r
		if absf(a[p][i]) < 1e-9: return {}
		var t: PackedFloat64Array = a[i]
		a[i] = a[p]
		a[p] = t
		var q: float = 1.0 / a[i][i]
		for j in 2 * n + 1: a[i][j] *= q
		for r in n:
			if r == i: continue
			var f: float = a[r][i]
			if f == 0.0: continue
			for j in 2 * n + 1: a[r][j] -= f * a[i][j]
	var x := PackedFloat64Array()
	var cov := PackedFloat64Array()
	for i in n:
		x.append(a[i][n])
		cov.append(a[i][n + 1 + i])
	var rss := 0.0
	for k in rows.size():
		var e := y[k]
		for i in n: e -= rows[k][i] * x[i]
		rss += e * e
	return {"x": x, "cov": cov, "rss": rss}

## What one reading scatters at least, ″: a few stars can agree by luck.
const OWN_FLOOR := 0.15

## One plate. `shifts` [[x, y (″ from the plate's middle), Dx, Dy (″)], …], `sun` on the same axes, `rs` ″; `scale` a known
## stretch to hold, or NAN to solve for it. {alpha (″ at the Sun's edge), k: [a, b, c, d, e, f], own (″, what one reading
## scatters here), lever (α's error for a scatter of 1″), lean (dα/dscale while the scale is held), sigma, n} or {}.
static func plate(shifts: Array, sun: Vector2, rs: float, scale := NAN) -> Dictionary:
	var rows := []
	var y := PackedFloat64Array()
	var stretch := PackedFloat64Array()
	var held := not is_nan(scale)
	for s: Array in shifts:
		var u: float = s[0] / EclData.UNIT
		var v: float = s[1] / EclData.UNIT
		var q := Vector2(s[0], s[1]) - sun
		var e := q * rs / q.length_squared()
		if held:
			# A stretch alike in both axes and a turn: with the stretch known only the turn is left.
			rows.append([-v, 1.0, 0.0, e.x]); y.append(s[2] - scale * s[0])
			rows.append([u, 0.0, 1.0, e.y]); y.append(s[3] - scale * s[1])
			stretch.append_array([-s[0], -s[1]])
		else:
			rows.append([u, v, 1.0, 0.0, 0.0, 0.0, e.x]); y.append(s[2])
			rows.append([0.0, 0.0, 0.0, u, v, 1.0, e.y]); y.append(s[3])
	if rows.is_empty() or rows.size() <= rows[0].size(): return {}
	var r := solve(rows, y)
	if r.is_empty(): return {}
	var x: PackedFloat64Array = r.x
	var free: int = rows.size() - rows[0].size()
	var own := sqrt(r.rss / free)
	var k := [x[0], x[1], x[2], x[3], x[4], x[5]] if not held else [scale * EclData.UNIT, -x[0], x[1], x[0], scale * EclData.UNIT, x[2]]
	var lever := sqrt(r.cov[-1])
	return {"alpha": x[-1], "sigma": lever * maxf(own, OWN_FLOOR), "k": k, "own": own, "lever": lever,
		"lean": solve(rows, stretch).x[-1] if held else 0.0, "n": shifts.size(), "free": free, "sun": sun, "rs": rs}

## What is left of a plate's shifts once its camera's six constants are taken out: [[x, y, dx, dy], …].
static func gravity_only(shifts: Array, fit: Dictionary) -> Array:
	var k: Array = fit.k
	return shifts.map(func(s: Array) -> Array:
		var u: float = s[0] / EclData.UNIT
		var v: float = s[1] / EclData.UNIT
		return [s[0], s[1], s[2] - k[0] * u - k[1] * v - k[2], s[3] - k[3] * u - k[4] * v - k[5]])

## Plates together: {alpha, sigma, inner, outer, n}, and each fit's sigma made anew. One reading's scatter is judged from
## all the plates, since a few stars say little of it. A held scale is uncertain by `wander` on each plate and by `known`
## on all of them alike. The error is the larger of what the plates' own errors and what their scatter give, and `known`
## besides; the plates of one camera share its other faults, which nothing here can show.
static func mean(fits: Array, wander := 0.0, known := 0.0) -> Dictionary:
	if fits.is_empty(): return {}
	var rss := 0.0
	var free := 0.0
	for f: Dictionary in fits:
		rss += float(f.own) * float(f.own) * float(f.free)
		free += float(f.free)
	var own := maxf(sqrt(rss / free), OWN_FLOOR)
	var w := 0.0
	var m := 0.0
	var lean := 0.0
	for f: Dictionary in fits:
		f.sigma = sqrt(pow(float(f.lever) * own, 2.0) + pow(float(f.lean) * wander, 2.0))
		var q := 1.0 / (float(f.sigma) * float(f.sigma))
		w += q
		m += q * float(f.alpha)
		lean += q * float(f.lean)
	m /= w
	lean /= w
	var chi := 0.0
	for f: Dictionary in fits: chi += pow((float(f.alpha) - m) / float(f.sigma), 2.0)
	var inner := 1.0 / sqrt(w)
	var outer := inner * sqrt(chi / (fits.size() - 1)) if fits.size() > 1 else inner
	return {"alpha": m, "sigma": sqrt(pow(maxf(inner, outer), 2.0) + pow(lean * known, 2.0)), "inner": inner, "outer": outer, "n": fits.size()}

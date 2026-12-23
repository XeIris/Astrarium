class_name VlbiClean
extends RefCounted

# Imaging a sparse array's visibilities the way the DIFMAP pipeline of the EHT's paper IV
# did: the dirty map, CLEAN inside the player's window, and self-calibration of each
# station's phase and then amplitude against the model so far. It is given the data and
# nothing about the source. Maps: n × n, north up, east left. docs/physics/vlbi.md, "Imaging".

const N := 64
const PIXEL := 2.0             # µas
const BEAM := 20.0             # µas, the circular restoring beam of paper IV
## Baselines shorter than this see the jet, not the ring: they calibrate and are not imaged.
const SHORT := 0.1e9
## ALMA's baselines are so much better that they would be the whole map: their weight is cut.
## Paper IV used 0.1; here 0.4 brought synthetic rings back truer (docs/physics/vlbi.md).
const ALMA_WEIGHT := 0.4
## An error floor on each visibility for self-calibration (Jy).
const FLOOR := 0.01
## The fiducial sequence, chosen on synthetic crescents and discs and not on M87: window
## radius (µas, paper IV's), rounds, components a round, loop gain, flux to stop at (Jy).
const WINDOW := 30.0
const ROUNDS := 20
const COUNT := 500
const GAIN := 0.1
const FLUX := 0.6

var d := {}                    # the imaged rows (VlbiSim.correlate's form)
var scans := 0
var w := PackedFloat64Array()  # weights in the map
var cre := PackedFloat64Array()   # the data with the gains so far taken out
var cim := PackedFloat64Array()
## Gains so far, [scan × station]: the amplitude and phase to divide by.
var gre := PackedFloat64Array()
var gim := PackedFloat64Array()
var comp := PackedFloat64Array()  # CLEAN components, Jy per pixel
var dirty := PackedFloat64Array() # the residual map, Jy per beam
var beam := PackedFloat64Array()  # (2N)², peak 1 at (N, N)
var mask := PackedByteArray()
var iterations := 0
## [flux in the model, rms of the residual in the window] after each round, for the plot.
var history: Array = []
var _cu := PackedFloat64Array()
var _su := PackedFloat64Array()
var _cv := PackedFloat64Array()
var _sv := PackedFloat64Array()

func _init(data := {}, scan_count := 0) -> void:
	set_window([[0.0, 0.0, WINDOW]])
	if not data.is_empty(): take(data, scan_count)

func take(data: Dictionary, scan_count: int) -> void:
	d = VlbiSim.pick(data, func(q): return data.flag[q] == 0 and data.u[q] * data.u[q] + data.v[q] * data.v[q] > SHORT * SHORT)
	scans = scan_count
	beam.clear()
	_weigh()
	_tables()
	restart()

func size() -> int:
	return d.u.size() if d.has("u") else 0

func restart() -> void:
	var ns := EhtArray.ORDER.size()
	gre.resize(scans * ns); gre.fill(1.0)
	gim.resize(scans * ns); gim.fill(0.0)
	comp.resize(N * N); comp.fill(0.0)
	cre = d.re.duplicate()
	cim = d.im.duplicate()
	iterations = 0
	history.clear()
	if size() > 0:
		if beam.is_empty(): _make_beam()
		residual()

## Discs a component may be put in: [[east, north, radius] µas, …].
func set_window(discs: Array) -> void:
	mask.resize(N * N)
	mask.fill(0)
	for j in N:
		for i in N:
			var e := -(i + 0.5 - N * 0.5) * PIXEL
			var n := -(j + 0.5 - N * 0.5) * PIXEL
			for c: Array in discs:
				if pow(e - float(c[0]), 2.0) + pow(n - float(c[1]), 2.0) <= float(c[2]) * float(c[2]): mask[j * N + i] = 1

## Uniform density times 1/σ (paper IV's choice), ALMA's cut.
func _weigh() -> void:
	var m := size()
	w.resize(m)
	var cell := 1.0 / (N * PIXEL * VlbiMap.UAS)
	var count := {}
	for q in m:
		for s: float in [1.0, -1.0]:
			var k := Vector2i(roundi(s * d.u[q] / cell), roundi(s * d.v[q] / cell))
			count[k] = int(count.get(k, 0)) + 1
	var sum := 0.0
	for q in m:
		w[q] = 1.0 / (float(count[Vector2i(roundi(d.u[q] / cell), roundi(d.v[q] / cell))]) * sqrt(d.sig[q] * d.sig[q] + 1e-6))
		if d.a[q] == 0: w[q] *= ALMA_WEIGHT
		sum += w[q]
	for q in m: w[q] /= maxf(sum, 1e-30)

func _tables() -> void:
	var m := size()
	var k := TAU * PIXEL * VlbiMap.UAS
	_cu.resize(m * N); _su.resize(m * N); _cv.resize(m * N); _sv.resize(m * N)
	for q in m:
		for i in N:
			var x := i + 0.5 - N * 0.5
			_cu[q * N + i] = cos(k * d.u[q] * x)
			_su[q * N + i] = sin(k * d.u[q] * x)
			_cv[q * N + i] = cos(k * d.v[q] * x)
			_sv[q * N + i] = sin(k * d.v[q] * x)

static func _parallel(count: int, job: Callable, what: String) -> void:
	var id := WorkerThreadPool.add_group_task(job, count, -1, true, what)
	WorkerThreadPool.wait_for_group_task_completion(id)

func _make_beam() -> void:
	var rows := []
	rows.resize(2 * N)
	var k := TAU * PIXEL * VlbiMap.UAS
	_parallel(2 * N, func(j: int):
		var out := PackedFloat64Array(); out.resize(2 * N)
		for q in size():
			var c := cos(k * d.v[q] * (j - N))
			var s := sin(k * d.v[q] * (j - N))
			# cos(a + b) with the column's cosine stepped, not evaluated, along the row.
			var dc := cos(k * d.u[q])
			var ds := sin(k * d.u[q])
			var x := cos(-k * d.u[q] * N)
			var y := sin(-k * d.u[q] * N)
			for i in 2 * N:
				out[i] += w[q] * (c * x - s * y)
				var t := x * dc - y * ds
				y = x * ds + y * dc
				x = t
		rows[j] = out, "VLBI beam")
	beam.clear()
	for r: PackedFloat64Array in rows: beam.append_array(r)

## The map of what the model does not explain.
func residual() -> void:
	var rr := cre.duplicate()
	var ri := cim.duplicate()
	if iterations > 0:
		var mv := model()
		for q in size():
			rr[q] -= mv[q * 2]
			ri[q] -= mv[q * 2 + 1]
	var rows := []
	rows.resize(N)
	_parallel(N, func(j: int):
		var out := PackedFloat64Array(); out.resize(N)
		for q in size():
			# Re[V exp(+2πi(ul + vm))], with l and m running against the columns and rows.
			var c := _cv[q * N + j]
			var s := _sv[q * N + j]
			var a := w[q] * (rr[q] * c + ri[q] * s)
			var b := w[q] * (ri[q] * c - rr[q] * s)
			var o := q * N
			for i in N: out[i] += a * _cu[o + i] + b * _su[o + i]
		rows[j] = out, "VLBI map")
	dirty.clear()
	for r: PackedFloat64Array in rows: dirty.append_array(r)

## The model's visibilities.
func model() -> PackedFloat64Array:
	return VlbiMap.transform(comp, N, PIXEL, d.u, d.v)

func model_flux() -> float:
	var s := 0.0
	for v in comp: s += v
	return s

func window_rms() -> float:
	var s := 0.0
	var k := 0
	for i in N * N:
		if mask[i] == 1:
			s += dirty[i] * dirty[i]
			k += 1
	return sqrt(s / maxi(k, 1))

## Högbom CLEAN: up to `count` components of `gain` times the residual's peak inside the
## window, stopping at `flux` Jy in the model. Peaks only: light is never negative, and with
## so few baselines negative components can cancel anything.
func clean(count: int, gain: float, flux := INF) -> void:
	if size() == 0: return
	var have := model_flux()
	# Only the window's own box is kept up to date here; residual() makes the whole map again.
	var idx := PackedInt32Array()
	var i0 := N
	var i1 := -1
	var j0 := N
	var j1 := -1
	for i in N * N:
		if mask[i] == 0: continue
		idx.append(i)
		i0 = mini(i0, i % N)
		i1 = maxi(i1, i % N)
		j0 = mini(j0, i / N)
		j1 = maxi(j1, i / N)
	for it in count:
		if have >= flux: break
		var top := 0.0
		var at := -1
		for i in idx:
			if dirty[i] > top:
				top = dirty[i]
				at = i
		if at < 0 or top < 1e-7: break
		var f := gain * dirty[at]
		comp[at] += f
		have += f
		iterations += 1
		var ci := at % N
		var cj := at / N
		for j in range(j0, j1 + 1):
			var o := (j - cj + N) * 2 * N + N - ci
			for i in range(i0, i1 + 1): dirty[j * N + i] -= f * beam[o + i]
	history.append([have, window_rms()])

## Solve each station's gain in each scan against the model, and take it out of the data.
## Phases only unless `amplitudes`; then their size too, as far as each station's calibration
## and pointing could really be out (limit_of).
func selfcal(amplitudes := false) -> void:
	if size() == 0 or iterations == 0: return
	var ns := EhtArray.ORDER.size()
	var mv := model()
	var at := 0
	while at < size():
		var s: int = d.scan[at]
		var end := at
		while end < size() and d.scan[end] == s: end += 1
		_solve(at, end, s * ns, mv, amplitudes)
		at = end
	for q in size():
		var a: int = d.scan[q] * ns + d.a[q]
		var b: int = d.scan[q] * ns + d.b[q]
		# V / (g_a g_b*)
		var pr := gre[a] * gre[b] + gim[a] * gim[b]
		var pi := gim[a] * gre[b] - gre[a] * gim[b]
		var k := 1.0 / maxf(pr * pr + pi * pi, 1e-12)
		cre[q] = (d.re[q] * pr + d.im[q] * pi) * k
		cim[q] = (d.im[q] * pr - d.re[q] * pi) * k
	residual()

## The most a station's amplitude may be corrected by: three times its calibration's error,
## and what its pointing can lose.
static func limit_of(key: String) -> float:
	var st: Dictionary = EhtArray.STATIONS[key]
	return 1.0 + 3.0 * float(st.gain) + 1.5 * float(st.loss)

## One scan's gains by alternating least squares, from where the last solution left them.
func _solve(from: int, to: int, o: int, mv: PackedFloat64Array, amplitudes: bool) -> void:
	var ns := EhtArray.ORDER.size()
	var limits := EhtArray.ORDER.map(limit_of)
	var nr := PackedFloat64Array()
	var ni := PackedFloat64Array()
	var dn := PackedFloat64Array()
	for it in 40:
		nr.resize(ns); nr.fill(0.0)
		ni.resize(ns); ni.fill(0.0)
		dn.resize(ns); dn.fill(0.0)
		for q in range(from, to):
			var a: int = d.a[q]
			var b: int = d.b[q]
			var wt: float = 1.0 / (d.sig[q] * d.sig[q] + FLOOR * FLOOR)
			# z = g_b* M, so V ≈ g_a z.
			var zr := gre[o + b] * mv[q * 2] + gim[o + b] * mv[q * 2 + 1]
			var zi := gre[o + b] * mv[q * 2 + 1] - gim[o + b] * mv[q * 2]
			nr[a] += wt * (d.re[q] * zr + d.im[q] * zi)
			ni[a] += wt * (d.im[q] * zr - d.re[q] * zi)
			dn[a] += wt * (zr * zr + zi * zi)
			# And V* ≈ g_b (g_a M)*.
			zr = gre[o + a] * mv[q * 2] - gim[o + a] * mv[q * 2 + 1]
			zi = -(gre[o + a] * mv[q * 2 + 1] + gim[o + a] * mv[q * 2])
			nr[b] += wt * (d.re[q] * zr - d.im[q] * zi)
			ni[b] += wt * (-d.im[q] * zr - d.re[q] * zi)
			dn[b] += wt * (zr * zr + zi * zi)
		var moved := 0.0
		for k in ns:
			if dn[k] <= 0.0: continue
			var gr := nr[k] / dn[k]
			var gi := ni[k] / dn[k]
			var mag := sqrt(gr * gr + gi * gi)
			if mag < 1e-12: continue
			var want := clampf(mag, 1.0 / limits[k], limits[k]) if amplitudes else sqrt(gre[o + k] * gre[o + k] + gim[o + k] * gim[o + k])
			gr *= want / mag
			gi *= want / mag
			moved = maxf(moved, absf(gr - gre[o + k]) + absf(gi - gim[o + k]))
			# Half a step at a time: the full one alternates between two answers.
			gre[o + k] = 0.5 * (gre[o + k] + gr)
			gim[o + k] = 0.5 * (gim[o + k] + gi)
			if not amplitudes:
				var h := sqrt(gre[o + k] * gre[o + k] + gim[o + k] * gim[o + k])
				if h > 1e-9:
					gre[o + k] *= want / h
					gim[o + k] *= want / h
		if moved < 1e-5: break

## The components seen through the restoring beam, in Jy per pixel, with the residual left
## out as paper IV does.
func restored(fwhm := BEAM) -> PackedFloat64Array:
	return VlbiMap.blur(comp, N, fwhm / PIXEL)

## The first phases, against an even disc over the window: a start that favours no shape in it.
func first_phases(flux := FLUX) -> void:
	var k := 0
	for v in mask: k += v
	for i in N * N: comp[i] = flux * mask[i] / maxi(k, 1)
	iterations = 1
	selfcal(false)
	clear()

func clear() -> void:
	comp.fill(0.0)
	iterations = 0
	residual()

## One round of the fiducial sequence: CLEAN from nothing, then calibrate on what it found,
## amplitudes joining in for the second half.
func round_of(k: int) -> void:
	if k == 0:
		restart()
		first_phases()
	else:
		selfcal(k > ROUNDS / 2)
		clear()
	clean(COUNT, GAIN, FLUX)

## Reduced χ² of the closure phases, which no gain can change: how well the model fits what
## the air left alone.
func closure_chi2() -> float:
	var mv := model()
	var md := {"scan": d.scan, "a": d.a, "b": d.b, "u": d.u, "sig": d.sig, "flag": d.flag, "re": PackedFloat64Array(), "im": PackedFloat64Array()}
	for q in size():
		md.re.append(mv[q * 2])
		md.im.append(mv[q * 2 + 1])
	var a := VlbiSim.closures(d)
	var b := VlbiSim.closures(md)
	var s := 0.0
	for k in a.size():
		var e := sqrt(float(a[k].sig) * float(a[k].sig) + 4.0)
		var x := 2.0 * sin(deg_to_rad(float(a[k].deg) - float(b[k].deg)) * 0.5) / deg_to_rad(e)
		s += x * x
	return s / maxi(a.size(), 1)

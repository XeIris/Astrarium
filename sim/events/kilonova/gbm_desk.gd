extends RefCounted

# Fermi's burst monitor at the Observatory's desk: the count rate of the three crystals that face the
# target best, in three bands, for a stretch round the desk's date. On 17 August 2017 GRB 170817A is in it; on
# other dates there is only the background. docs/physics/kilonova.md#the-instruments.

const W := 512
const INK := [Color(0.95, 0.62, 0.38), Color(0.50, 0.76, 1.0), Color(0.74, 0.62, 1.0)]

static func reach(_r: Dictionary, _alt: float, _sun_alt: float, _sun_angle: float) -> Dictionary:
	return {"ok": true, "why": ""}

static func about(desk: ObservatoryInstruments) -> String:
	var d = desk.target_dir()
	if d == null: return ""
	var up := SpaceVantage.clearance(SpaceVantage.orbit("fermi", desk.obs.civil())[0], d)
	return "The Earth is in front of the target: nothing from there gets through." if up < 0.0 else "It watches the whole sky at once. The three crystals that face the target best are read out."

## The craft's axes at a date: those solved for the burst within an hour of it, else the survey's rocking, 50° from the zenith.
static func axes(jd: float) -> Array:
	if absf(KnData.days(jd)) < 1.0 / 24.0: return Gbm.axes()
	var o := SpaceVantage.orbit("fermi", jd)
	var up := (o[0] as DVec3).normalized()
	var side := up.cross(o[1]).normalized()
	var a := deg_to_rad(50.1)
	var z := up.scaled(cos(a)).add(side.scaled(sin(a)))
	var x := up.scaled(-sin(a)).add(side.scaled(cos(a)))
	return [x, z.cross(x), z]

static func request(desk: ObservatoryInstruments, _status: Dictionary, seed: int) -> Variant:
	var jd: float = desk.obs.civil()
	if jd < 2454660.5: return "Fermi's burst monitor was switched on in July 2008."
	if SpaceVantage.in_saa("fermi", jd): return "Fermi is inside the South Atlantic Anomaly, where the monitor is switched off. It will be out in half an hour at most."
	return {"jd": jd, "len": clampf(desk.exposure, 4.0, 120.0), "dir": desk.target_dir(), "target": String(desk.target.name), "seed": seed, "stamp": "%s UTC" % TimeScales.stamp(jd + 1e-8)}

static func expose(r: Dictionary) -> Dictionary:
	var day := KnData.days(r.jd)
	var here := absf(day) < 1.0 / 24.0
	# The same date reads the same counts; far from the burst the clock is folded so that its bins stay exact.
	var t := day * KnData.DAY if here else fposmod(float(r.jd) * 86400.0, 4096.0)
	var g := Gbm.new(hash(["desk", 0 if here else floori(float(r.jd) * 86400.0 / 4096.0)]) & 0x7fffffff)
	g.from = -INF
	g.burst = here
	var ax := axes(r.jd)
	var d := Gbm.to_craft(r.dir if r.dir != null else ax[2], ax)
	var on := Gbm.NAI.duplicate()
	on.sort_custom(func(a, b): return Gbm.off_axis(a, d) < Gbm.off_axis(b, d))
	on.resize(3)
	var half: float = r.len * 0.5
	var img := Image.create_empty(W, W, false, Image.FORMAT_RGB8)
	img.fill(Color(0.02, 0.03, 0.05))
	var step := clampi(roundi(float(r.len) / 128.0 / Gbm.BIN), 1, 64)
	var lines := ["Fermi GBM · detectors %s" % ", ".join(on.map(func(n): return n.substr(1))), "%.0f s round %s" % [r.len, r.stamp]]
	for b in 3:
		var c := g.counts(on, Gbm.BANDS[b], t - half, t + half, step)
		var n: int = c.n.size()
		var mean := 0.0
		for v in c.n: mean += v / n
		var top := 6.0 * sqrt(maxf(mean, 1.0))
		for v in c.n: top = maxf(top, v - mean)
		var y0 := (b + 1) * W / 3 - 6
		var mid := y0 - 52
		for x in W:
			var v: float = c.n[mini(x * n / W, n - 1)]
			var h := roundi((v - mean) / top * 104.0)
			var y := clampi(mid - h, y0 - W / 3 + 10, y0)
			for q in range(mini(y, mid), maxi(y, mid) + 1): img.set_pixel(x, q, (INK[b] as Color).darkened(0.5))
			img.set_pixel(x, y, INK[b])
			img.set_pixel(x, y0 + 3, Color(0.2, 0.22, 0.26))
		lines.append("%s keV: %d counts/s" % [Gbm.BANDS[b].replace("-", "–"), roundi(mean / c.dt)])
	var hit := g.trigger(t - half, t + half, "50-300", 0.256, 4.5)
	lines.append("Trigger at %s UTC in detectors %s" % [TimeScales.stamp(float(r.jd) + (hit.t - t) / 86400.0), ", ".join(hit.det.map(func(q): return String(q[0]).substr(1)))] if not hit.is_empty() else "No trigger")
	lines.append("Top to bottom: 10–50, 50–300, 300–1000 keV. Other bursts, solar flares and pulsars are not in this model.")
	return {"image": img, "field": 0.0, "kind": "gamma", "instrument": "Fermi GBM", "target": r.target, "exposure": r.len, "stamp": r.stamp, "text": "\n".join(lines)}

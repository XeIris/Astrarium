class_name SwopeHunt
extends RefCounted

# The Swope 1 m at Las Campanas: a queue of pointings worked through on the campaign's clock,
# with the slews, exposures and read-outs that take, and what can be made of the frames
# afterwards. A frame is only its circumstances until someone looks; its pixels are the Imager's, the same
# each time. docs/physics/kilonova.md#the-hunt.

## Read-out of the whole chip, s (the telescope's manual); settling and guiding, set so that eight
## fields take the 20 minutes they took on the night.
const READOUT := 37.0
const SETTLE := 50.0
const SLEW := 1.5            # °/s, an estimate
const FIELD := 1782.0        # ″ on a side
const PIXEL := 0.435
## Nautical twilight's end and airmass 3 bound the search, as they did (Coulter et al. 2017).
const SUN := -12.0
const LOW := 19.5
const AS := PI / 648000.0
## The image through this dome, ″ at the zenith: an estimate; the site's own is better.
const SEEING := 1.05
## How far a night's zero point may be off, mag.
const CALIBRATION := 0.015
const MASKED := 1e6          # the noise given to a pixel that says nothing, electrons
const REF_JD := 2457935.5    # 1 July 2017, long before
const REF_SEEING := 0.9
const REF_EXPOSURE := 1500.0

var seed := 1
var plan: Array = []         # [{dir, filter, exposure, follow}]
var now := {}                # the pointing under way: + from, open, close, until, x, sky_v
var frames: Array = []
var dropped := 0
var _at: DVec3 = null
var _dusk := {}
static var _site := {}

func _init(s: int) -> void:
	seed = s

static func jd_of(t: float) -> float:
	return KnData.DAY0 + (KnData.SEC0 + t) / KnData.DAY

## Where a direction stands over Las Campanas: AstroPlate.sky_at's {alt, az, sun, x, sky_v, …}.
static func sky(t: float, d: DVec3) -> Dictionary:
	if _site.is_empty(): _site = ObservatorySites.SITES.lascampanas
	return AstroPlate.sky_at(jd_of(t), d, _site, SkyConditions.SITES.lascampanas)

## When the Sun passes −12° going down on the evening `n` days after the first, s from the merger.
func dusk(n: int) -> float:
	if _dusk.has(n): return _dusk[n]
	var lo := n * KnData.DAY + 32000.0     # 21:34 UTC
	var hi := lo + 14400.0
	for i in 18:
		var m := 0.5 * (lo + hi)
		if sky(m, KnData.dir()).sun > SUN: lo = m
		else: hi = m
	_dusk[n] = hi
	return hi

## The evening `t` belongs to: 0 from the merger until the next noon in Chile.
static func evening(t: float) -> int:
	return floori((t - 14.0 * 3600.0) / KnData.DAY) + 1

## When direction `d` sinks to the limit on evening `n`.
func lowest(n: int, d: DVec3) -> float:
	var lo := dusk(n)
	if sky(lo, d).alt < LOW: return lo
	var hi := lo + 6.0 * 3600.0
	for i in 16:
		var m := 0.5 * (lo + hi)
		if sky(m, d).alt > LOW: lo = m
		else: hi = m
	return lo

func slew(d: DVec3) -> float:
	return SETTLE + (rad_to_deg(acos(clampf(d.dot(_at), -1.0, 1.0))) / SLEW if _at != null else 20.0)

## Seconds a pointing costs from where the telescope is.
func cost(d: DVec3, exposure: float) -> float:
	return slew(d) + exposure + READOUT

func add(d: DVec3, filter := "i", exposure := 60.0, follow := false) -> void:
	plan.append({"dir": d, "filter": filter, "exposure": exposure, "follow": follow})

## Let the clock run from t0 to t1: returns the frames finished in between.
func advance(t0: float, t1: float) -> Array:
	var out := []
	var t := t0
	while t < t1:
		if not now.is_empty():
			if now.until > t1: break
			t = now.until
			var f := now
			now = {}
			f.t = 0.5 * (f.open + f.close)
			f.id = frames.size()
			f.seen = false
			f.galaxies = inside(f.dir) if not f.follow else []
			frames.append(f)
			out.append(f)
			continue
		if plan.is_empty(): break
		var n := evening(t)
		var start := maxf(t, dusk(n))
		var job: Dictionary = plan[0]
		var open := start + slew(job.dir)
		var close: float = open + job.exposure
		var s := sky(close, job.dir)
		if start >= t1: break
		if s.alt < LOW or s.sun > SUN + 1.0:
			# Follow-up waits for the next evening; a search field that has set tonight does too.
			var next := dusk(n + 1)
			if sky(next + slew(job.dir) + job.exposure, job.dir).alt < LOW:
				plan.pop_front()
				dropped += 1
				continue
			if next >= t1: break
			t = next
			continue
		plan.pop_front()
		var r := RandomNumberGenerator.new()
		r.seed = hash([seed, "night", n])
		var night := SEEING * exp(r.randfn(0.0, 0.14))
		r.seed = hash([seed, "frame", frames.size(), n])
		now = job.duplicate()
		now.merge({"from": start, "open": open, "close": close, "until": close + READOUT, "x": s.x, "alt": s.alt, "sky_v": s.sky_v, "seeing": night * exp(r.randfn(0.0, 0.06)), "evening": n, "seed": hash([seed, "pixels", frames.size()]) & 0x7fffffff})
		_at = job.dir
		t = maxf(t, start)
	return out

## The catalogue's galaxies (their rows' numbers) that a pointing holds whole.
static func inside(d: DVec3) -> Array:
	var ax := Imager.sky_axes(d)
	var lim := (0.5 * FIELD - 25.0) * AS
	var out := []
	for i in KnData.GALAXIES.size():
		var g := galaxy_dir(i)
		var k := g.dot(d)
		if k > 0.9 and absf(g.dot(ax[0]) / k) < lim and absf(g.dot(ax[1]) / k) < lim: out.append(i)
	return out

static func galaxy_dir(i: int) -> DVec3:
	var g: Array = KnData.GALAXIES[i]
	return EarthFrame.radec_vec(deg_to_rad(g[1]), deg_to_rad(g[2]))

## A pointing that holds galaxy `i` and as much of the rest's `weight` as one frame can: [direction, those in it].
static func field_for(i: int, weight: PackedFloat64Array) -> Array:
	var best := galaxy_dir(i)
	var got := inside(best)
	var top := 0.0
	for k in got: top += weight[k]
	var near := []
	for k in KnData.GALAXIES.size():
		if k != i and weight[k] > 0.0 and galaxy_dir(k).dot(galaxy_dir(i)) > cos(deg_to_rad(0.6)): near.append(k)
	near.sort_custom(func(a, b): return weight[a] > weight[b])
	# Middles of the galaxy with one, two or three of its strongest neighbours.
	near.resize(mini(near.size(), 7))
	for bits in range(1, 1 << near.size()):
		var lo := Vector2(INF, INF)
		var hi := -lo
		var ax := Imager.sky_axes(galaxy_dir(i))
		for k: int in [i] + near.filter(func(q): return bits & (1 << near.find(q))):
			var g := galaxy_dir(k)
			var p := Vector2(g.dot(ax[0]), g.dot(ax[1]))
			lo = lo.min(p)
			hi = hi.max(p)
		var c := galaxy_dir(i).add((ax[0] as DVec3).scaled(0.5 * (lo.x + hi.x))).add((ax[1] as DVec3).scaled(0.5 * (lo.y + hi.y))).normalized()
		var h := inside(c)
		if not h.has(i): continue
		var s := 0.0
		for k in h: s += weight[k]
		if s > top + 1e-12:
			top = s
			best = c
			got = h
	return [best, got]

# PIXELS (on a worker)

static func row(filter: String) -> Dictionary:
	return Telescopes.with_filter(Telescopes.INSTRUMENTS.swope, filter)

## Load what the worker reads.
static func prepare() -> void:
	SkyField.prepare()
	Transients.prepare()
	DeepSky.rows()

static func _expose(f: Dictionary, c: DVec3, w: int, bin: int) -> Dictionary:
	var jd := jd_of(f.t)
	return Imager.expose({"row": row(f.filter), "centre": c, "x": f.x, "k_v": SkyConditions.SITES.lascampanas.k_v, "sky_v": f.sky_v, "seeing": f.seeing,
		"exposure": f.exposure, "bin": bin, "w": w, "seed": hash([f.seed, snappedf(c.x, 1e-9), snappedf(c.y, 1e-9), bin]) & 0x7fffffff, "year": 2017.63, "tdb": jd, "jd": jd})

## The whole frame, 7″ to a pixel.
static func overview(f: Dictionary) -> Dictionary:
	return _expose(f, f.dir, 256, 16)

## The same place in a deep frame taken long before: no particle hits, a finer image.
static func template(filter: String, c: DVec3, w: int) -> Dictionary:
	var r := row(filter).duplicate()
	r.erase("cosmic")
	r.full = 1e9
	return Imager.expose({"row": r, "centre": c, "x": 1.1, "k_v": SkyConditions.SITES.lascampanas.k_v, "sky_v": 21.7, "seeing": REF_SEEING, "exposure": REF_EXPOSURE, "bin": 1, "w": w,
		"seed": hash(["template", filter, snappedf(c.x, 1e-9), snappedf(c.y, 1e-9)]) & 0x7fffffff, "year": 2017.5, "tdb": REF_JD, "jd": REF_JD})

## `w` pixels square about `c` in a frame, the template there blurred and scaled to match, and the difference:
## {new, ref, diff (electrons, sky taken off), noise (σ per pixel), fwhm (px), w, row, frame, c, zero}.
static func cutout(f: Dictionary, c: DVec3, w := 160) -> Dictionary:
	var a := _expose(f, c, w, 1)
	var b := template(f.filter, c, w)
	var share: float = a.transmission * f.exposure / (b.transmission * REF_EXPOSURE)
	var ref := PackedFloat32Array()
	var diff := PackedFloat32Array()
	var noise := PackedFloat32Array()
	var clean := PackedFloat32Array()
	var n := w * w
	ref.resize(n); diff.resize(n); noise.resize(n); clean.resize(n)
	var sky_b: float = b.sky_e + b.dark_e
	for i in n: ref[i] = (b.e[i] - sky_b) * share
	var wide := sqrt(maxf(pow(a.fwhm, 2.0) - pow(b.fwhm, 2.0), 0.0)) / 2.3548 / PIXEL
	Imager._blur(ref, w, wide)
	var sky_a: float = a.sky_e + a.dark_e
	var spread_ := 1.0 / maxf(4.0 * PI * wide * wide, 1.0)
	for i in n:
		clean[i] = a.e[i] - sky_a
		diff[i] = clean[i] - ref[i]
		noise[i] = sqrt(maxf(a.e[i], 1.0) + a.read * a.read + share * share * (maxf(b.e[i], 1.0) + b.read * b.read) * spread_)
	# A star that fills its pixels spills down its column, which the old picture does not show: masked, as surveys do.
	for i in n:
		if a.e[i] < 0.95 * a.full: continue
		for j in range(maxi(i / w - 2, 0), mini(i / w + 3, w)):
			for k in range(maxi(i % w - 2, 0), mini(i % w + 3, w)):
				diff[j * w + k] = 0.0
				noise[j * w + k] = MASKED
	return {"mid": _middle(ref, w), "new": clean, "ref": ref, "diff": diff, "noise": noise, "fwhm": a.fwhm / PIXEL, "w": w, "filter": f.filter, "c": c, "frame": f,
		"gain": a.transmission * f.exposure, "sky": sky_a}

## The galaxy's middle in the old picture, in pixels: the catalogue's place is only good to a third of a second of arc.
static func _middle(ref: PackedFloat32Array, w: int) -> Vector2:
	var x := w * 0.5
	var y := w * 0.5
	for it in 12:
		var s := 0.0; var sx := 0.0; var sy := 0.0
		for j in range(maxi(int(y) - 5, 0), mini(int(y) + 6, w)):
			for i in range(maxi(int(x) - 5, 0), mini(int(x) + 6, w)):
				var g := exp(-0.25 * (pow(i + 0.5 - x, 2.0) + pow(j + 0.5 - y, 2.0))) * maxf(ref[j * w + i], 0.0)
				s += g; sx += g * (i + 0.5); sy += g * (j + 0.5)
		if s <= 0.0: break
		x += sx / s - x
		y += sy / s - y
	# No middle to speak of: a frame on empty sky, or a galaxy too faint for one.
	return Vector2(x, y) if Vector2(x, y).distance_to(Vector2(w, w) * 0.5) < 3.0 else Vector2(w, w) * 0.5

## Three greyscale pictures of a cutout: the new frame and the template on one asinh stretch, the difference on a linear one of ±5σ.
static func images(k: Dictionary) -> Array:
	var w: int = k.w
	var s: float = sqrt(k.sky + 10.0)
	var top := 0.0
	for v in k.ref: top = maxf(top, v)
	top = maxf(top, 40.0 * s)
	var soft := 4.0 * s
	var norm := asinh(top / soft)
	var out := []
	for name: String in ["new", "ref", "diff"]:
		var x: PackedFloat32Array = k[name]
		var px := PackedByteArray()
		px.resize(w * w)
		for i in w * w:
			var v := 0.0
			if name == "diff": v = 0.42 + x[i] / (12.0 * maxf(s, 0.55 * k.noise[i]))
			else: v = 0.06 + 0.94 * asinh(maxf(x[i] + 1.5 * s, 0.0) / soft) / norm
			px[i] = int(255.0 * clampf(v, 0.0, 1.0))
		out.append(Image.create_from_data(w, w, false, Image.FORMAT_L8, px))
	return out

## What stands at pixel (x, y) of the difference: its place, its light in a circle one image-width in radius, and how
## wide it is against a star, and how `like` one in shape; `before` is how many times as bright what stood there already was. `fixed` holds the place, as for a source already known. {x, y, flux, err, snr, wide (1 for a star), m, m_err, dir, east, north}.
func measure(k: Dictionary, x: float, y: float, fixed := false) -> Dictionary:
	var w: int = k.w
	var d: PackedFloat32Array = k.diff
	var r: float = k.fwhm
	if not fixed:
		# To the brightest pixel nearby, then to the middle of its light.
		var bx := x
		var by := y
		var top := -INF
		for j in range(maxi(int(y - r * 1.5), 1), mini(int(y + r * 1.5) + 1, w - 1)):
			for i in range(maxi(int(x - r * 1.5), 1), mini(int(x + r * 1.5) + 1, w - 1)):
				if d[j * w + i] > top:
					top = d[j * w + i]
					bx = i + 0.5
					by = j + 0.5
		x = bx
		y = by
		for it in 6:
			var s := 0.0; var sx := 0.0; var sy := 0.0
			for j in range(maxi(int(y - r), 0), mini(int(y + r) + 1, w)):
				for i in range(maxi(int(x - r), 0), mini(int(x + r) + 1, w)):
					var g := exp(-2.7726 * (pow(i + 0.5 - x, 2.0) + pow(j + 0.5 - y, 2.0)) / (r * r)) * maxf(d[j * w + i], 0.0)
					s += g; sx += g * (i + 0.5); sy += g * (j + 0.5)
			if s <= 0.0: break
			# A Gaussian window sees half the way to the centre at each step.
			x += clampf(2.0 * (sx / s - x), -1.0, 1.0)
			y += clampf(2.0 * (sy / s - y), -1.0, 1.0)
	var flux := 0.0
	var var_ := 0.0
	var inner := 0.0
	for j in range(maxi(int(y - r) - 1, 0), mini(int(y + r) + 2, w)):
		for i in range(maxi(int(x - r) - 1, 0), mini(int(x + r) + 2, w)):
			var q := sqrt(pow(i + 0.5 - x, 2.0) + pow(j + 0.5 - y, 2.0))
			var g := clampf(r + 0.5 - q, 0.0, 1.0)
			flux += g * d[j * w + i]
			var_ += g * g * pow(k.noise[j * w + i], 2.0)
			inner += clampf(0.5 * r + 0.5 - q, 0.0, 1.0) * d[j * w + i]
	# Its shape against a star's: 1 for the same, the noise's own share of the squares taken off.
	var dg := 0.0
	var dd := 0.0
	var gg := 0.0
	for j in range(maxi(int(y - 1.6 * r), 0), mini(int(y + 1.6 * r) + 1, w)):
		for i in range(maxi(int(x - 1.6 * r), 0), mini(int(x + 1.6 * r) + 1, w)):
			var g := exp(-2.7726 * (pow(i + 0.5 - x, 2.0) + pow(j + 0.5 - y, 2.0)) / (r * r))
			var v := d[j * w + i]
			dg += v * g
			gg += g * g
			dd += v * v - pow(k.noise[j * w + i], 2.0)
	# What stood here before: the template's light in the circle over that of a ring round it.
	var old := 0.0
	var on := 0.0
	var ring := 0.0
	var out_of := 0.0
	for j in range(maxi(int(y - 3.0 * r), 0), mini(int(y + 3.0 * r) + 1, w)):
		for i in range(maxi(int(x - 3.0 * r), 0), mini(int(x + 3.0 * r) + 1, w)):
			var q := sqrt(pow(i + 0.5 - x, 2.0) + pow(j + 0.5 - y, 2.0))
			if q <= r:
				old += k.ref[j * w + i]
				on += 1.0
			elif q > 2.0 * r and q <= 3.0 * r:
				ring += k.ref[j * w + i]
				out_of += 1.0
	old -= ring * on / maxf(out_of, 1.0)
	var f: Dictionary = k.frame
	var row_ := row(f.filter)
	var psf := Imager.psf_for(row_, float(f.seeing), float(f.x))
	var ee := Optics.encircled(psf, r * PIXEL * AS)
	var half := Optics.encircled(psf, 0.5 * r * PIXEL * AS)
	var err := sqrt(var_)
	var out := {"x": x, "y": y, "flux": flux, "err": err, "snr": flux / err, "fwhm": r * PIXEL, "before": old / maxf(absf(flux), 1.0), "like": clampf(dg / sqrt(maxf(dd, 1.0) * gg), 0.0, 1.0)}
	# Light held inside half the circle, against a star's share: a particle's spike holds nearly all of it.
	out.wide = (half / ee) / clampf(inner / maxf(flux, 1.0), 0.05, 1.5) if flux > 0.0 else NAN
	var cal := RandomNumberGenerator.new()
	cal.seed = hash([seed, "zero", f.evening, f.filter])
	var off := cal.randfn(0.0, CALIBRATION)
	if flux > 0.0:
		out.m = Telescopes.zero_point(row_) - 2.5 * U.log10(flux / (ee * float(k.gain))) + off
		out.m_err = sqrt(pow(1.0857 * err / flux, 2.0) + CALIBRATION * CALIBRATION)
	out.limit = Telescopes.zero_point(row_) - 2.5 * U.log10(3.0 * err / (ee * float(k.gain)))
	var ax := Imager.sky_axes(k.c)
	out.east = (k.mid.x - x) * PIXEL
	out.north = (k.mid.y - y) * PIXEL
	out.dir = (k.c as DVec3).add((ax[0] as DVec3).scaled((w * 0.5 - x) * PIXEL * AS)).add((ax[1] as DVec3).scaled((w * 0.5 - y) * PIXEL * AS)).normalized()
	return out

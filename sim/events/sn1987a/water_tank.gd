class_name WaterTank
extends RefCounted

# A water Cherenkov detector as a shape and its phototubes, and the light one charged particle
# throws on them: a cone at 41° from a short track (a positron) or all along a long one (a
# muon). Metres, x west, y up, z north, the origin at the tank's middle. The tube counts are
# published; the grids they sit on are laid out here. docs/physics/sn1987a.md.

## cos θ = 1/(nβ), n = 1.33.
const CONE := 0.7194           # rad, 41.2°
const N_WATER := 1.33
const C_M_NS := 0.299792458
## Attenuation length of the light, m, and the share of it that arrives scattered: estimates.
const ATTENUATION := 45.0
const SCATTERED := 0.10

## Inner volumes. Kamiokande-II: radius 7.2 m, 13.1 m high; IMB: the phototubes' box.
const KII_R := 7.2
const KII_H := 13.1
const IMB_BOX := Vector3(16.9, 17.8, 22.8)
## A quarter of IMB's tubes, all next to each other, had lost their high voltage. Which quarter
## is not published.
const IMB_DEAD := 512

static var _made := {}

var key := ""
var count := 0
var at := PackedVector3Array()
var facing := PackedVector3Array()    # inward
var dead := PackedByteArray()
## Where each tube falls on the wall laid flat as seen from inside, m, and that drawing's size.
var flat := PackedVector2Array()
var flat_size := Rect2()
var dead_n := 0

static func of(det: String) -> WaterTank:
	if not _made.has(det):
		var t := WaterTank.new()
		t.key = det
		if det == "kii": t._cylinder()
		else: t._box()
		t.count = t.at.size()
		_made[det] = t
	return _made[det]

func _tube(p: Vector3, n: Vector3, f: Vector2) -> void:
	at.append(p)
	facing.append(n)
	flat.append(f)
	dead.append(0)

## 948 tubes, 48 to a row on the barrel (both published) in 13 rows, and 162 on each end: the
## rows and the ends are this layout's, shared with the model in assets/sites/sn_sites.glb.
const END_ROWS := [2, 8, 10, 12, 14, 14, 14, 14, 14, 14, 14, 12, 10, 8, 2]

func _cylinder() -> void:
	for i in 13:
		for k in 48:
			var a := deg_to_rad(7.5 * (k + 0.5))
			# Laid flat with north in the middle and, as seen from inside, west to the left.
			_tube(Vector3(KII_R * cos(a), i - 6.0, KII_R * sin(a)), Vector3(-cos(a), 0.0, -sin(a)), Vector2(wrapf(PI * 0.5 - a, -PI, PI) * KII_R, i - 6.0))
	var off := KII_H * 0.5 + KII_R + 0.5
	for s: float in [1.0, -1.0]:
		for j in END_ROWS.size():
			for m in int(END_ROWS[j]):
				var p := Vector2(0.965 * (j - 7), 0.965 * (m - (int(END_ROWS[j]) - 1) * 0.5))
				# Hinged at the barrel's north side, the way a tin is cut open.
				_tube(Vector3(p.x, s * KII_H * 0.5, p.y), Vector3(0.0, -s, 0.0), Vector2(-p.x, s * (off - p.y)))
	flat_size = Rect2(-PI * KII_R, -off - KII_R, TAU * KII_R, 2.0 * (off + KII_R))

## 2048 tubes, 24 × 16 on the floor, the lid and the long walls and 16 × 16 on the ends.
func _box() -> void:
	var h := IMB_BOX * 0.5
	# [centre, right and up as seen from inside, columns, where its middle falls on the flat]
	var faces := [
		[Vector3(-h.x, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0), 24, Vector2(0, 0)],
		[Vector3(0, 0, h.z), Vector3(-1, 0, 0), Vector3(0, 1, 0), 16, Vector2(-h.x - h.z, 0)],
		[Vector3(0, 0, -h.z), Vector3(1, 0, 0), Vector3(0, 1, 0), 16, Vector2(h.x + h.z, 0)],
		[Vector3(h.x, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0), 24, Vector2(2.0 * h.x + 2.0 * h.z, 0)],
		[Vector3(0, h.y, 0), Vector3(0, 0, -1), Vector3(1, 0, 0), 24, Vector2(0, h.y + h.x)],
		[Vector3(0, -h.y, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0), 24, Vector2(0, -h.y - h.x)],
	]
	for f: Array in faces:
		var across: Vector3 = f[1]
		var up: Vector3 = f[2]
		var wide: float = absf(across.dot(IMB_BOX))
		var tall: float = absf(up.dot(IMB_BOX))
		var inward: Vector3 = -(f[0] as Vector3).normalized()
		for j in 16:
			for i in int(f[3]):
				var u := ((i + 0.5) / float(f[3]) - 0.5) * wide
				var v := ((j + 0.5) / 16.0 - 0.5) * tall
				_tube((f[0] as Vector3) + across * u + up * v, inward, (f[4] as Vector2) + Vector2(u, v))
	# The quarter without high voltage: the south end, and what is next to it from the floor up.
	var order := range(at.size())
	order.sort_custom(func(a, b): return at[a].z + at[a].y * 0.35 < at[b].z + at[b].y * 0.35)
	for i in IMB_DEAD: dead[order[i]] = 1
	dead_n = IMB_DEAD
	flat_size = Rect2(-h.z - 2.0 * h.x, -h.y - 2.0 * h.x, 4.0 * h.x + 4.0 * h.z, 2.0 * h.y + 4.0 * h.x)

# INSIDE

## Distance from a point inside to the nearest wall.
func to_wall(p: Vector3) -> float:
	if key == "kii": return minf(KII_R - Vector2(p.x, p.z).length(), KII_H * 0.5 - absf(p.y))
	return minf(minf(IMB_BOX.x * 0.5 - absf(p.x), IMB_BOX.y * 0.5 - absf(p.y)), IMB_BOX.z * 0.5 - absf(p.z))

## Distance from inside, along unit `d`, to the wall.
func to_exit(p: Vector3, d: Vector3) -> float:
	var out := INF
	if key == "kii":
		if absf(d.y) > 1e-9: out = (KII_H * 0.5 * signf(d.y) - p.y) / d.y
		var a := d.x * d.x + d.z * d.z
		if a > 1e-12:
			var b := p.x * d.x + p.z * d.z
			var c := p.x * p.x + p.z * p.z - KII_R * KII_R
			out = minf(out, (-b + sqrt(maxf(b * b - a * c, 0.0))) / a)
		return maxf(out, 0.0)
	for i in 3:
		if absf(d[i]) > 1e-9: out = minf(out, (IMB_BOX[i] * 0.5 * signf(d[i]) - p[i]) / d[i])
	return maxf(out, 0.0)

## A point on the wall in the flat drawing.
func flat_of(p: Vector3) -> Vector2:
	if key == "kii":
		if absf(p.y) > KII_H * 0.5 - 0.01:
			var s := signf(p.y)
			return Vector2(-p.x, s * (KII_H * 0.5 + KII_R + 0.5 - p.z))
		return Vector2(wrapf(PI * 0.5 - atan2(p.z, p.x), -PI, PI) * KII_R, p.y)
	var h := IMB_BOX * 0.5
	if p.x < -h.x + 0.01: return Vector2(-p.z, p.y)
	if p.z > h.z - 0.01: return Vector2(-h.x - h.z - p.x, p.y)
	if p.z < -h.z + 0.01: return Vector2(h.x + h.z + p.x, p.y)
	if p.x > h.x - 0.01: return Vector2(2.0 * h.x + 2.0 * h.z + p.z, p.y)
	return Vector2(-p.z, h.y + h.x + p.x) if p.y > 0.0 else Vector2(-p.z, -h.y - h.x - p.x)

## Where the middle of the cone of light meets the wall, on the flat drawing: `n` points.
func cone(x: Vector3, d: Vector3, n := 180) -> PackedVector2Array:
	var u := d.cross(Vector3(1, 0, 0) if absf(d.x) < 0.8 else Vector3(0, 0, 1)).normalized()
	var v := d.cross(u)
	var out := PackedVector2Array()
	for i in n:
		var a := i / float(n) * TAU
		var w := d * cos(CONE) + (u * cos(a) + v * sin(a)) * sin(CONE)
		out.append(flat_of(x + w * to_exit(x, w)))
	return out

func point_in(rng: RandomNumberGenerator) -> Vector3:
	if key == "kii":
		var r := KII_R * sqrt(rng.randf())
		var a := rng.randf() * TAU
		return Vector3(r * sin(a), (rng.randf() - 0.5) * KII_H, r * cos(a))
	return Vector3((rng.randf() - 0.5) * IMB_BOX.x, (rng.randf() - 0.5) * IMB_BOX.y, (rng.randf() - 0.5) * IMB_BOX.z)

## A point whose nearest wall is `wall` metres away.
func point_near(wall: float, rng: RandomNumberGenerator) -> Vector3:
	var p := point_in(rng)
	for k in 40:
		# Out from the middle until the wall is that near; a point already nearer is redrawn.
		if to_wall(p) >= wall:
			var far := 1.0
			while to_wall(p * far) > wall and far < 50.0: far *= 1.3
			var lo := 1.0
			for i in 24:
				var mid := (lo + far) * 0.5
				if to_wall(p * mid) > wall: lo = mid
				else: far = mid
			return p * lo
		p = point_in(rng)
	return p

static func random_dir(rng: RandomNumberGenerator) -> Vector3:
	var z := rng.randf_range(-1.0, 1.0)
	var a := rng.randf() * TAU
	var s := sqrt(1.0 - z * z)
	return Vector3(s * cos(a), z, s * sin(a))

## `axis` tipped by `angle` (rad) to a random side.
static func tipped(axis: Vector3, angle: float, rng: RandomNumberGenerator) -> Vector3:
	var u := axis.cross(Vector3(1, 0, 0) if absf(axis.x) < 0.8 else Vector3(0, 0, 1)).normalized()
	var v := axis.cross(u)
	var a := rng.randf() * TAU
	return (axis * cos(angle) + (u * cos(a) + v * sin(a)) * sin(angle)).normalized()

# THE LIGHT

## Mean light on every tube, in arbitrary units, from a positron of `e` MeV at `x` going along
## `d`, or from a muon when `track` (m) is above zero. `ns` receives when the light arrives.
func light(x: Vector3, d: Vector3, e: float, track: float, ns: PackedFloat32Array) -> PackedFloat32Array:
	var mu := PackedFloat32Array()
	mu.resize(count)
	ns.resize(count)
	var muon := track > 0.0
	# The ring blurs as the positron scatters: about 20° at 10 MeV, a few degrees for a muon.
	var blur := deg_to_rad(sqrt(36.0 + pow(190.0 / maxf(e, 3.0), 2.0))) if not muon else deg_to_rad(4.0)
	var tan_c := tan(CONE)
	var sin_c := sin(CONE)
	for i in count:
		var r := at[i] - x
		var along := r.dot(d)
		if muon:
			var rho := maxf((r - d * along).length(), 0.3)
			# Where on the track the cone through this tube starts, and how far off the track it is.
			var s := along - rho / tan_c
			var over := maxf(maxf(-s, s - track), 0.0)
			var path := rho / sin_c
			var look := maxf(-(r - d * clampf(s, 0.0, track)).normalized().dot(facing[i]), 0.0)
			mu[i] = (exp(-over * over / 0.5) + SCATTERED * 0.35) * (0.25 + 0.75 * look) / (rho + 0.3) * exp(-path / ATTENUATION)
			ns[i] = (clampf(s, 0.0, track) + path * N_WATER) / C_M_NS
			continue
		var far := maxf(r.length(), 0.4)
		var look := maxf(-r.dot(facing[i]) / far, 0.0)
		var th := acos(clampf(along / far, -1.0, 1.0)) - CONE
		mu[i] = (exp(-0.5 * th * th / (blur * blur)) + SCATTERED) * (0.15 + 0.85 * look) / (far * far) * exp(-far / ATTENUATION)
		ns[i] = far * N_WATER / C_M_NS
	return mu

## Which tubes fired: exactly `tubes` of them, chosen by the light each one had, with a charge
## in photoelectrons that is a Poisson draw above zero.
func fire(x: Vector3, d: Vector3, e: float, track: float, tubes: int, rng: RandomNumberGenerator) -> Dictionary:
	var ns := PackedFloat32Array()
	var mu := light(x, d, e, track, ns)
	var keys := []
	for i in count:
		if dead[i] == 1 or mu[i] <= 0.0: continue
		keys.append(Vector2(-log(maxf(rng.randf(), 1e-12)) / mu[i], i))
	keys.sort()
	var n := mini(tubes, keys.size())
	# The light level at which that many tubes would have fired on average.
	var lo := 1e-6
	var hi := 1e9
	for k in 18:
		var mid := sqrt(lo * hi)
		var got := 0.0
		for q: Vector2 in keys: got += 1.0 - exp(-mu[int(q.y)] * mid)
		if got < n: lo = mid
		else: hi = mid
	var idx := PackedInt32Array()
	var pe := PackedFloat32Array()
	var when := PackedFloat32Array()
	for k in n:
		var i := int((keys[k] as Vector2).y)
		var m := mu[i] * lo
		var got := 0.0
		for tries in 50:
			got = Imager.poisson(rng, m)
			if got > 0.0: break
		# One photoelectron's charge spreads by about half of itself.
		got = maxf(got, 1.0)
		idx.append(i)
		pe.append(maxf(got + 0.5 * sqrt(got) * rng.randfn(), 0.2))
		when.append(ns[i])
	return {"idx": idx, "pe": pe, "ns": when}

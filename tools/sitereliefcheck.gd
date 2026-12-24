extends SceneTree

# The ground and layouts of the observing sites that have no surveyed tile (sim/observatory/site_relief.gd,
# docs/physics/observatory.md#reconstructed-ground):
#   Godot --headless --path . --script res://tools/sitereliefcheck.gd
# Published heights met, the same ground on every build, no spikes, no open seams between grids,
# landmarks where they stand on the horizon, and the arrays, arms and mounts as published.

const DEG := 180.0 / PI
## A site must be ready in under a second; a loaded machine gets this long, times the runner's --slack.
const SLOW_MS := 3000
var _slow := SLOW_MS * maxf(OS.get_environment("ASTRARIUM_SLACK").to_float(), 1.0)

var checks := 0
var failures := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("SITERELIEFCHECK FAIL ", what)

func _init() -> void:
	frame()
	for key: String in SiteRelief.DATA: ground(key)
	repeat()
	horizons()
	layouts()
	pointing()
	SiteRelief.release()
	finish.call_deferred()

func finish() -> void:
	# Left running on purpose: quitting must wait for it, or the engine crashes and this run fails.
	SiteRelief.prefetch("mtgraham")
	check(SiteRelief._task >= 0, "a site is prepared ahead on a worker")
	print("SITERELIEFCHECK DONE checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)

# The site's frame against published coordinates (EHT Collaboration 2019, paper II, table 2; LIGO's arms).
func frame() -> void:
	for key: String in SiteRelief.DATA:
		var s: Dictionary = ObservatorySites.SITES[key]
		var back := 0.0
		for q in [Vector2(3000, -1200), Vector2(-39000, 12000), Vector2(500, 90000), Vector2(-20, -1151)]:
			var ll := SiteRelief.place(s.lat, s.lon, q.x, q.y)
			back = maxf(back, SiteRelief.offset(s.lat, s.lon, ll.x * DEG, ll.y * DEG).distance_to(q))
		check(back < 0.5, "%s: a place and its offset agree within %.3f m" % [key, back])
	var pole := SiteRelief.offset(ObservatorySites.SITES.southpole.lat, ObservatorySites.SITES.southpole.lon, -90.0, 0.0)
	check(absf(pole.length() - 1151.0) < 2.0 and absf(pole.x) < 0.1 and pole.y < 0.0, "the pole is %.0f m due south of the SPT" % pole.length())
	for row: Array in [["chajnantor", "apex", -23.0057778, -67.7591389], ["maunakea", "jcmt", 19.8228333, -155.4770278]]:
		var s: Dictionary = ObservatorySites.SITES[row[0]]
		var want := SiteRelief.offset(s.lat, s.lon, row[2], row[3])
		for p: Dictionary in Facilities.DATA[row[0]].parts:
			if p.stage == row[1]: check(want.distance_to(Vector2(p.e, p.n)) < 12.0, "%s stands %.1f m from its published place" % [row[1], want.distance_to(Vector2(p.e, p.n))])

func ground(key: String) -> void:
	var s: Dictionary = ObservatorySites.SITES[key]
	SiteRelief.release()
	var t0 := Time.get_ticks_msec()
	var g := SiteRelief.grids(key)
	var ms := Time.get_ticks_msec() - t0
	check(ms < _slow, "%s took %d ms" % [key, ms])
	check(g.size() >= 2 and g[0].half < g[1].half, "%s has a near and a far grid" % key)
	check(absf(SiteScene.sample(g, 0.0, 0.0) - float(s.h)) < 0.5, "%s: datum %.2f m, published %.2f m" % [key, SiteScene.sample(g, 0.0, 0.0), s.h])
	var worst := 0.0
	var summits: Dictionary = SiteRelief.DATA[key].get("summits", {})
	for name: String in summits:
		var o := SiteRelief.offset(s.lat, s.lon, summits[name][0], summits[name][1])
		# A summit in the outer grid's last cells is off the ground that is drawn.
		if maxf(absf(o.x), absf(o.y)) > float(g[-1].half) - 4000.0: continue
		var miss := absf(SiteScene.sample(g, o.x, o.y) - float(summits[name][2]))
		worst = maxf(worst, miss)
		check(miss < 1.0, "%s: %s misses its height by %.1f m" % [key, name, miss])
	# A spike or a cliff: no two neighbours steeper than 63° near the site.
	var steep := 0.0
	var h: PackedFloat32Array = g[0].h
	var n: int = g[0].n
	var step := 2.0 * float(g[0].half) / (n - 1)
	var bad := false
	for j in n - 1:
		for i in n - 1:
			var y := h[j * n + i]
			bad = bad or not is_finite(y)
			steep = maxf(steep, maxf(absf(h[j * n + i + 1] - y), absf(h[(j + 1) * n + i] - y)) / step)
	check(not bad and steep < 2.0, "%s: steepest near slope %.2f" % [key, steep])
	# Where one grid gives way to the next they must agree to less than the outer one's tuck, or
	# far off to about a pixel (1.4e-3 rad): a steep cone on the line differs by what two cell sizes make of it.
	var seam := 0.0
	for k in g.size() - 1:
		var next := 2.0 * float(g[k + 1].half) / (int(g[k + 1].n) - 1)
		var r := float(g[k].half) - next
		for a in 400:
			var u := -r + 2.0 * r * a / 399.0
			for q in [Vector2(u, r), Vector2(u, -r), Vector2(r, u), Vector2(-r, u)]:
				seam = maxf(seam, absf(SiteScene.sample([g[k]], q.x, q.y) - SiteScene.sample([g[k + 1]], q.x, q.y)) / maxf(SiteScene.TUCK, 1.4e-3 * r))
	check(seam < 1.0, "%s: grids part at a seam by %.2f of what hides it" % [key, seam])
	print("SITERELIEFCHECK %s: %d ms, %d grids, %d heights within %.2f m, steepest %.2f, seam %.2f of its limit" % [key, ms, g.size(), summits.size(), worst, steep, seam])

func repeat() -> void:
	for key in ["picoveleta", "cascina"]:
		var a := SiteRelief.build(key)
		var b := SiteRelief.build(key, true)
		var same := a.size() == b.size()
		for k in a.size(): same = same and a[k].h == b[k].h
		check(same, "%s is the same on one thread as on many" % key)
	# A caller levels its own copy: the kept ground must not change with it.
	var first := SiteRelief.grids("hanford")
	(first[0].h as PackedFloat32Array).fill(0.0)
	check(SiteScene.sample(SiteRelief.grids("hanford"), 0.0, 0.0) > 100.0, "a caller's levelling stays its own")

## The skyline's altitude, degrees, toward azimuth `az` from `up` metres over the datum.
func skyline(g: Array, az: float, up: float) -> float:
	var eye := SiteScene.sample(g, 0.0, 0.0) + up
	var best := -90.0
	var r := 150.0
	while r < 150000.0:
		var y := SiteScene.sample(g, r * sin(az / DEG), r * cos(az / DEG)) - r * r / (2.0 * Rocketry.FIGURES.Earth.a)
		best = maxf(best, atan2(y - eye, r) * DEG)
		r *= 1.01
	return best

# A known peak must top the skyline in its own direction, at the altitude its height and distance give.
func horizons() -> void:
	for row: Array in [["sierranegra", "Orizaba"], ["chajnantor", "Chajnantor"], ["chajnantor", "Licancabur"], ["picoveleta", "Veleta"], ["cascina", "Serra"], ["lascampanas", "Manqui"], ["hanford", "Rattlesnake"]]:
		var s: Dictionary = ObservatorySites.SITES[row[0]]
		var g := SiteRelief.grids(row[0])
		var p: Array = SiteRelief.DATA[row[0]].summits[row[1]]
		var o := SiteRelief.offset(s.lat, s.lon, p[0], p[1])
		var az := fposmod(atan2(o.x, o.y) * DEG, 360.0)
		var d := o.length()
		var want := atan2(float(p[2]) - float(s.h) - 10.0 - d * d / (2.0 * Rocketry.FIGURES.Earth.a), d) * DEG
		var got := skyline(g, az, 10.0)
		check(absf(got - want) < 0.35, "%s from %s: skyline %.2f° at azimuth %.1f°, the peak is at %.2f°" % [row[1], row[0], got, az, want])
		check(skyline(g, az - 6.0, 10.0) < got and skyline(g, az + 6.0, 10.0) < got, "%s stands above the ground to its sides" % row[1])
		print("SITERELIEFCHECK %s from %s: azimuth %.1f°, altitude %.2f° (geometry %.2f°)" % [row[1], row[0], az, got, want])

func part(key: String, stage: String, nth := 0) -> Dictionary:
	for p: Dictionary in Facilities.DATA[key].parts:
		if p.stage == stage:
			if nth == 0: return p
			nth -= 1
	return {}

func layouts() -> void:
	# The detectors' geometry: gwosc.org/static/param/position.txt, arm azimuths from north and lengths.
	for row: Array in [["hanford", "ligo", 324.0006, 234.0006, 3994.5], ["livingston", "ligo", 252.2835, 162.2835, 3994.5], ["cascina", "virgo", 19.4326, 289.4326, 3000.0]]:
		var site := SiteScene.new(null)
		site.build(row[0])
		for arm in 2:
			var end := part(row[0], row[1] + "_end", arm)
			var az := fposmod(atan2(end.e, end.n) * DEG, 360.0)
			check(absf(az - float(row[2 + arm])) < 0.01, "%s arm %d points to %.3f°, published %.3f°" % [row[0], arm, az, row[2 + arm]])
			check(absf(Vector2(end.e, end.n).length() - float(row[4])) < 12.0, "%s arm %d is %.0f m long" % [row[0], arm, Vector2(end.e, end.n).length()])
		var seat := 0.0
		var gap := 0.0
		var level := 0.0
		for p: Dictionary in site.parts:
			if not String(p.stage).ends_with("_arm"): continue
			for k in p.nodes.size():
				var node: Node3D = p.nodes[k]
				level = maxf(level, absf(node.position.y - (p.nodes[0] as Node3D).position.y))
				if k > 0: gap = maxf(gap, absf(((p.nodes[k - 1] as Node3D).transform * Vector3(0.0, 0.0, 200.0)).distance_to(node.position)))
				var g := SiteScene.drawn_height(site._grids, -node.position.x, node.position.z, 0.0, Rocketry.FIGURES.Earth.a)
				seat = maxf(seat, absf(g - node.position.y))
		check(gap < 0.01, "%s: arm sections meet within %.3f m" % [row[0], gap])
		check(level < 0.01, "%s: the beam runs straight, not with the ground's curve (%.3f m)" % [row[0], level])
		check(seat < 0.5, "%s: the arms lie on the ground within %.2f m" % [row[0], seat])
		print("SITERELIEFCHECK %s: %d parts, arms seated within %.2f m" % [row[0], site.parts.size(), seat])
		site.group.free()
	# ALMA: no two dishes can touch, and the counts are 2017's 12 m array with its compact array.
	var stands: Array = []
	var count := {}
	for p: Dictionary in Facilities.DATA.chajnantor.parts:
		for q: Array in p.get("at", []):
			stands.append([Vector2(q[0], q[1]), 7.0 if p.stage == "alma7" else 12.0])
			count[p.stage] = int(count.get(p.stage, 0)) + 1
	var gap := INF
	for i in stands.size():
		for j in i: gap = minf(gap, (stands[i][0] as Vector2).distance_to(stands[j][0]) - 0.5 * (float(stands[i][1]) + float(stands[j][1])))
	check(gap > 1.0, "ALMA's nearest dishes are %.1f m apart" % gap)
	check(count.alma12a + count.alma12b == 43 and count.alma12c == 4 and count.alma7 == 12, "ALMA's antennas: %s" % count)
	check((part("maunakea", "sma").at as Array).size() == 8, "the SMA has eight antennas")
	# From the SMA's own standing place every antenna shows over the ground between.
	var kea := SiteScene.new(null)
	kea.build("maunakea")
	var at: Dictionary = Facilities.DATA.maunakea.places.sma
	var eye: float = kea.height_at(at.e, at.n) + float(at.eye)
	for q: Array in part("maunakea", "sma").at:
		var top: float = kea.height_at(q[0], q[1]) + 4.0
		var clear := INF
		for k in 60: clear = minf(clear, lerpf(eye, top, k / 60.0) - kea.height_at(lerpf(at.e, q[0], k / 60.0), lerpf(at.n, q[1], k / 60.0)))
		check(clear > 0.2, "the SMA's antenna at (%.0f, %.0f) is in sight (%.1f m clear)" % [q[0], q[1], clear])
	kea.group.free()
	# A mountain has the telescopes of its date.
	var lco := SiteScene.new(null)
	lco.build("lascampanas")
	for x: Array in [[1987.15, false], [2017.63, true]]:
		lco.season(EarthFrame.J2000 + (float(x[0]) - 2000.0) * 365.25)
		for p: Dictionary in lco.parts:
			for node: Node3D in p.nodes: check(node.visible == (bool(x[1]) or p.stage != "lco_magellan"), "%s in %.0f" % [p.stage, x[0]])
	lco.group.free()
	# A site opens on its telescope, in what the panels at both sides leave clear.
	for key: String in SiteRelief.DATA:
		var v: Dictionary = Facilities.DATA[key].view
		var framed := false
		for p: Dictionary in Facilities.DATA[key].parts:
			if String(p.stage).ends_with("_arm"): continue
			for q: Array in p.get("at", [[p.get("e", 0.0), p.get("n", 0.0)]]):
				var to := Vector2(q[0] - v.e, q[1] - v.n)
				var off := wrapf(atan2(to.x, to.y) * DEG - float(v.az), -180.0, 180.0)
				framed = framed or to.length() < 170.0 and off > -25.0 and off < 10.0
		check(framed, "%s opens on a telescope" % key)
	for key: String in SiteRelief.DATA:
		var said := false
		for f: Array in Facilities.DATA[key].facts: said = said or "reconstructed" in String(f[1])
		check(said, "%s says on its card that its ground is reconstructed" % key)

## Where a part's boresight (its deepest pivot's +y) points, in the site's frame.
func boresight(node: Node3D, pivot: Node3D) -> Vector3:
	var b := Basis()
	var n: Node = pivot
	while n is Node3D:
		b = (n as Node3D).transform.basis * b
		if n == node: break
		n = n.get_parent()
	return b.y.normalized()

func aim_dir(az: float, el: float) -> Vector3:
	return Vector3(-sin(az / DEG) * cos(el / DEG), sin(el / DEG), cos(az / DEG) * cos(el / DEG))

func pointing() -> void:
	for forced in [true, false]:
		SiteScene.force_fallback = forced
		var how := "blocks" if forced else "models"
		var open := {}
		for stage: String in SiteFallback.DISHES.keys() + ["lco_astrograph", "lco_swope", "lco_dupont"]:
			var node := SiteFallback.build(stage) if forced else SiteModels.stage(stage, open)
			if node == null: continue
			node.rotation.y = 0.6
			var last := "dec" if stage.begins_with("lco_") else "el"
			var piv := SiteModels.pivot(node, stage, last)
			check(piv != null, "%s %s has its pivot %s" % [how, stage, last])
			if piv != null:
				for q: Array in [[130.0, 40.0], [350.0, 25.0], [185.0, 80.0], [255.0, 15.0]]:
					SiteScene.aim_pose(node, stage, {}, q[0], q[1])
					var want := aim_dir(q[0], q[1])
					check(boresight(node, piv).dot(want) > 0.99999, "%s %s points to azimuth %.0f°, elevation %.0f°: %s against %s" % [how, stage, q[0], q[1], boresight(node, piv), want])
				# No radio mount goes below 10°.
				SiteScene.aim_pose(node, stage, {}, 40.0, 3.0)
				if last == "el": check(absf(asin(boresight(node, piv).y) * DEG - (10.0 if SiteModels.library_of(stage) == "radio_sites" else 3.0)) < 0.01, "%s %s stops at 10° of elevation" % [how, stage])
			node.free()
		SiteModels.close(open)
		# One order to one antenna turns the whole array, and leaves APEX alone.
		var site := SiteScene.new(null)
		site.build("chajnantor")
		site.aim(0, 77.0, 33.0)
		var turned := 0
		for p: Dictionary in site.parts:
			for node: Node3D in p.nodes:
				var el := SiteModels.pivot(node, p.stage, "el")
				if el != null and boresight(node, el).dot(aim_dir(77.0, 33.0)) > 0.99999: turned += 1
		check(turned == 59, "%s: %d of ALMA's 59 antennas slew together" % [how, turned])
		site.group.free()
	SiteScene.force_fallback = false

extends SceneTree

# How the island's cars and minibus drive (sim/expedition/motorcar.gd), on ground made for it.
#   Godot --headless --path . -s res://tools/motorcheck.gd

const DT := 1.0/120.0
const DRY := {"grip": 1.0, "drag": 0.012}
const WET := {"grip": 0.68, "drag": 0.014}

# What each should do: s to 50 km/h, m to stop from there, how wide it turns, m, how much longer it takes to stop in the wet,
# and how fast it climbs one in eight, m/s.
const SHOULD := {
	"motor": {"away": Vector2(3.5, 6.5), "stop": Vector2(9.0, 14.5), "circle": Vector2(6.0, 11.0), "wet": 1.2, "climb": 12.0},
	"coach": {"away": Vector2(7.0, 14.0), "stop": Vector2(11.0, 19.0), "circle": Vector2(6.0, 15.0), "wet": 1.05, "climb": 7.0},
	"hatch": {"away": Vector2(2.8, 4.6), "stop": Vector2(8.5, 12.5), "circle": Vector2(6.0, 11.5), "wet": 1.2, "climb": 14.0},
	"city": {"away": Vector2(4.5, 9.0), "stop": Vector2(10.0, 15.5), "circle": Vector2(3.5, 7.0), "wet": 1.15, "climb": 9.0},
	"van": {"away": Vector2(5.5, 9.0), "stop": Vector2(11.0, 17.0), "circle": Vector2(6.0, 12.0), "wet": 1.1, "climb": 8.0},
}
var found := {}

var checks := 0
var failures := 0

func check(what: String, ok: bool, found := "") -> void:
	checks += 1
	if not ok: failures += 1
	print("%s %s%s" % ["ok  " if ok else "FAIL", what, "" if found == "" else " — "+found])

var level := func(_p: Vector3) -> float: return 0.0
var open := func(_p: Vector3, _r: float, _y: float, _h: float) -> Vector2: return Vector2.ZERO

func car(kind: String, ground := level) -> Motorcar:
	var out := Motorcar.new("t", kind, Vector3.ZERO, 0.0)
	out.settle(ground)
	out.hand = false
	return out

func go(c: Motorcar, seconds: float, ground := level, soil := DRY, walls := open, each := Callable()) -> void:
	for i in roundi(seconds/DT):
		c.step(DT, ground, func(_p): return soil, walls)
		if each.is_valid(): each.call()

func _init() -> void:
	for kind: String in Motorcar.KINDS: drives(kind)
	apart()
	print("MOTORCHECK DONE checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)

func drives(kind: String) -> void:
	var spec: Dictionary = Motorcar.KINDS[kind]
	var should: Dictionary = SHOULD[kind]
	found[kind] = {}
	var name_: String = spec.name
	var c := car(kind)
	go(c, 5.0)
	check("the %s stands where it was left" % name_, c.at.length() < 0.002 and absf(c.pitch)+absf(c.roll) < 1e-3, "%.4f m" % c.at.length())
	# Away, and to a stop.
	c.ahead = 1.0
	var t := 0.0
	while c.pace() < 50.0/3.6 and t < 60.0:
		go(c, DT)
		t += DT
	check("it reaches 50 km/h as one should", t > should.away.x and t < should.away.y, "%.1f s" % t)
	found[kind].away = t
	check("its nose lifts as it does", c.pitch > 0.002 and c.pitch < 0.06, "%.1f deg" % rad_to_deg(c.pitch))
	go(c, 60.0)
	check("and has a top speed", absf(c.pace()-spec.top) < spec.top*0.12, "%.0f km/h" % (c.pace()*3.6))
	check("straight on", absf(c.at.x) < 0.01 and absf(c.yaw) < 1e-4)
	var fast := car(kind)
	fast.velocity = Vector3(0, 0, -50.0/3.6)
	fast.ahead = -1.0
	var dip := [0.0]
	var from := fast.at.z
	t = 0.0
	while fast.pace() > 0.3 and t < 10.0:
		go(fast, DT)
		dip[0] = minf(dip[0], fast.pitch)
		t += DT
	var ran := absf(fast.at.z-from)
	check("it stops from 50 km/h within a few lengths", ran > should.stop.x and ran < should.stop.y, "%.1f m" % ran)
	found[kind].stop = ran
	check("its nose dips as it does", dip[0] < -0.004 and dip[0] > -0.08, "%.1f deg" % rad_to_deg(dip[0]))
	go(fast, 2.0)
	check("then the same key backs it up", fast.reversing and fast.pace() < -0.8 and fast.pace() > -6.5, "%.1f m/s" % fast.pace())
	# Round a corner.
	var bend := car(kind)
	bend.velocity = Vector3(0, 0, -8.0)
	bend.ahead = 0.25
	bend.left = 0.6
	go(bend, 4.0)
	check("the left key turns it left", bend.turning > 0.1 and bend.steer > 0.0)
	check("and it leans out of the bend", bend.roll < -0.005 and bend.roll > -0.12, "%.1f deg" % rad_to_deg(bend.roll))
	found[kind].lean = -bend.roll
	var lat := bend.turning*bend.velocity.length()
	check("with a pull one can sit through", lat > 2.0 and lat < 10.0, "%.1f m/s2" % lat)
	var tight := car(kind)
	tight.ahead = 0.12
	tight.left = 1.0
	tight.velocity = Vector3(0, 0, -2.0)
	var span := [INF, -INF]
	go(tight, 30.0, level, DRY, open, func():
		if tight.pace() > 3.0: tight.ahead = 0.0
		else: tight.ahead = 0.12
		span[0] = minf(span[0], tight.at.x)
		span[1] = maxf(span[1], tight.at.x))
	var circle: float = span[1]-span[0]
	check("it turns in the width of a street", circle > should.circle.x and circle < should.circle.y, "%.1f m" % circle)
	found[kind].circle = circle
	# Flat out with the wheel hard over at speed: it holds the road or slides, but it neither spins like a top nor rolls.
	for row: Array in [["dry", DRY], ["wet", WET]]:
		var wild := car(kind)
		wild.velocity = Vector3(0, 0, -0.8*spec.top)
		wild.ahead = 1.0
		wild.left = 1.0
		var worst := [0.0, 0.0, 0.0]
		go(wild, 6.0, level, row[1], open, func():
			worst[0] = maxf(worst[0], absf(wild.turning))
			worst[1] = maxf(worst[1], absf(wild.roll))
			worst[2] = maxf(worst[2], absf(angle_difference(wild.yaw, atan2(-wild.velocity.x, -wild.velocity.z)))))
		check("full lock at speed in the %s stays a bend" % row[0], worst[0] < 1.6 and worst[1] < 0.16 and worst[2] < (0.35 if row[0] == "dry" else 0.8), "%.2f rad/s, %.0f deg over, %.0f deg sideways" % [worst[0], rad_to_deg(worst[1]), rad_to_deg(worst[2])])
	var stops := []
	for soil: Dictionary in [DRY, WET]:
		var b := car(kind)
		b.velocity = Vector3(0, 0, -50.0/3.6)
		b.ahead = -1.0
		t = 0.0
		while b.pace() > 0.3 and t < 12.0:
			go(b, DT, level, soil)
			t += DT
		stops.append(-b.at.z)
	check("it needs longer to stop in the wet", stops[1] > stops[0]*should.wet, "%.1f m, then %.1f m" % stops)
	var slide := car(kind)
	slide.velocity = Vector3(0, 0, -13.0)
	slide.left = 0.8
	go(slide, 0.5)
	slide.hand = true
	var most := [0.0]
	go(slide, 1.2, level, DRY, open, func(): most[0] = maxf(most[0], absf(angle_difference(slide.yaw, atan2(-slide.velocity.x, -slide.velocity.z)))))
	check("the handbrake lets its tail out", most[0] > 0.12, "%.0f deg" % rad_to_deg(most[0]))
	go(slide, 8.0)
	check("and stops it", slide.velocity.length() < 0.05, "%.2f m/s" % slide.velocity.length())
	# Hills.
	var hill := func(p: Vector3) -> float: return -p.z*0.12
	var up := car(kind, hill)
	check("it stands on a hill as the hill lies", absf(up.pitch-atan(0.12)) < 0.01, "%.1f deg" % rad_to_deg(up.pitch))
	go(up, 6.0, hill)
	check("and does not roll away", Vector2(up.at.x, up.at.z).length() < 0.15, "%.2f m" % Vector2(up.at.x, up.at.z).length())
	up.ahead = 1.0
	go(up, 12.0, hill)
	check("it climbs one in eight", up.pace() > should.climb, "%.0f km/h" % (up.pace()*3.6))
	check("with its wheels on it", absf(up.at.y-hill.call(up.at)) < 0.09, "%.3f m" % (up.at.y-hill.call(up.at)))
	# Over a kerb, and off a drop.
	var kerb := func(p: Vector3) -> float: return 0.12 if p.z < -10.0 else 0.0
	var bump := car(kind, kerb)
	bump.velocity = Vector3(0, 0, -6.0)
	var shake := [0.0, 0.0]
	go(bump, 4.0, kerb, DRY, open, func():
		shake[0] = maxf(shake[0], absf(bump.pitch))
		shake[1] = maxf(shake[1], bump.at.y))
	check("a kerb throws it about a little", shake[0] > 0.01 and shake[0] < 0.12 and shake[1] < 0.30, "%.1f deg, %.2f m up" % [rad_to_deg(shake[0]), shake[1]])
	check("and it comes to rest on it", absf(bump.at.y-0.12) < 0.01 or bump.at.z > -13.0, "%.3f m" % bump.at.y)
	var drop := func(p: Vector3) -> float: return -1.5 if p.z < -10.0 else 0.0
	var fall := car(kind, drop)
	fall.velocity = Vector3(0, 0, -14.0)
	var air := [0.0]
	go(fall, 3.0, drop, DRY, open, func(): if fall.load[0]+fall.load[1]+fall.load[2]+fall.load[3] == 0.0: air[0] += DT)
	check("off a drop it flies and lands", air[0] > 0.2 and air[0] < 1.0 and fall.at.y > -1.75 and absf(fall.roll) < 0.05, "%.2f s, then at %.2f m" % [air[0], fall.at.y])
	# Into a wall, straight and along it.
	var wall := func(p: Vector3, r: float, _y: float, _h: float) -> Vector2: return Vector2(0, maxf(0.0, -20.0-p.z+r))
	var hit := car(kind)
	hit.velocity = Vector3(0, 0, -12.0)
	go(hit, 3.0, level, DRY, wall)
	check("a wall stops it", hit.at.z+spec.aft-spec.box.y > -20.3 and hit.velocity.length() < 1.5 and hit.blow > 8.0, "nose at %.2f m, blow %.0f m/s" % [hit.at.z+spec.aft-spec.box.y, hit.blow])
	var side := func(p: Vector3, r: float, _y: float, _h: float) -> Vector2: return Vector2(minf(0.0, 3.0-p.x-r), 0)
	var graze := car(kind)
	graze.yaw = -0.3
	graze.velocity = Basis(Vector3.UP, -0.3)*Vector3(0, 0, -10.0)
	var into := [0.0]
	go(graze, 3.0, level, DRY, side, func(): into[0] = maxf(into[0], graze.at.x+spec.box.x-3.0))
	check("along one it slides on", graze.velocity.length() > 2.0 and into[0] < 0.12 and absf(graze.yaw) < 0.4, "%.1f m/s, %.2f m in" % [graze.velocity.length(), into[0]])
	for v in [c.at, wild_at(kind)]: check("nothing about it is not a number", v.is_finite())

# How far from the line of its own front wheels a car runs in a steady bend at `v` m/s with the wheel held at `a`: over 1 it pushes wide.
func wide(kind: String, v: float, a: float) -> float:
	var c := car(kind)
	c.velocity = Vector3(0, 0, -v)
	var turned := [0.0, 0.0]
	for i in roundi(5.0/DT):
		c.steer = a
		c.left = a/maxf(c.spec.lock, 0.1)
		c.ahead = clampf((v-c.pace())*0.8, 0.0, 1.0)
		c.step(DT, level, func(_p): return DRY, open)
		c.steer = a
		if i*DT > 3.5:
			turned[0] += c.turning*DT
			turned[1] += c.velocity.length()*DT
	return a/(2.0*c.spec.axle)/(turned[0]/turned[1])

# Each is a car of its own, and not the same one in other clothes.
func apart() -> void:
	var by := func(what: String) -> Array:
		var kinds := found.keys()
		kinds.sort_custom(func(a, b): return found[a][what] < found[b][what])
		return kinds
	var row := func(what: String, form: String) -> String: return ", ".join(by.call(what).map(func(k): return ("%s "+form) % [Motorcar.KINDS[k].name, found[k][what]]))
	check("the hatchback is away first and the minibus last", by.call("away")[0] == "hatch" and by.call("away")[-1] == "coach", row.call("away", "%.1f s"))
	check("and it stops shortest", by.call("stop")[0] == "hatch", row.call("stop", "%.1f m"))
	check("the town car turns tightest by far", by.call("circle")[0] == "city" and found.city.circle < 0.75*found.motor.circle, row.call("circle", "%.1f m"))
	check("the van leans more than any car, the hatchback least", by.call("lean")[0] == "hatch" and found.van.lean > 1.5*found.motor.lean, row.call("lean", "%.3f"))
	var pushes := {}
	for kind: String in ["motor", "hatch", "city", "van"]: pushes[kind] = wide(kind, 9.0, 0.16)
	check("the van runs widest of its wheels", pushes.van == pushes.values().max() and pushes.van > 1.1, str(pushes))
	var tops := {}
	for kind: String in Motorcar.KINDS: tops[kind] = Motorcar.KINDS[kind].top
	check("the hatchback is the fastest and the town car the slowest", tops.hatch == tops.values().max() and tops.city == tops.values().min(), str(tops))

# Hours of a monkey at the wheel, on rough ground and through walls that come and go.
func wild_at(kind: String) -> Vector3:
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	var rough := func(p: Vector3) -> float: return 0.5*sin(p.x*0.21)*cos(p.z*0.17)+0.08*sin(p.x*2.3+p.z*1.9)
	var posts := func(p: Vector3, r: float, _y: float, _h: float) -> Vector2:
		var near := Vector2(fposmod(p.x, 24.0)-12.0, fposmod(p.z, 24.0)-12.0)
		var d := near.length()
		return near/d*(r+0.4-d) if d > 1e-4 and d < r+0.4 else Vector2.ZERO
	var c := car(kind, rough)
	for k in 160:
		c.ahead = dice.randf_range(-1.0, 1.0)
		c.left = dice.randf_range(-1.0, 1.0)
		c.hand = dice.randf() < 0.1
		go(c, 0.5, rough, WET if k%2 else DRY, posts)
		if not c.at.is_finite() or c.velocity.length() > c.spec.top*1.3 or absf(c.roll) > 0.55: return Vector3(NAN, 0, 0)
	return c.at

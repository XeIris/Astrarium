extends RefCounted

# Keeps a free arm outside the dressed trunk and thighs. The trunk is a stack
# of half ellipses and each thigh a tapered capsule, measured from the wider outfit.
# Rest height, half width, front, back in barefoot metres.
const TRUNK := [[.86,.156,.090,.120],[.94,.156,.098,.128],[.99,.148,.095,.124],
	[1.04,.128,.088,.116],[1.10,.116,.084,.108],[1.14,.112,.088,.100],[1.18,.118,.104,.102],
	[1.22,.128,.130,.106],[1.26,.130,.140,.106],[1.30,.118,.126,.104],[1.34,.096,.094,.092]]
# Along the forearm from the elbow, then past the wrist to the knuckles.
const FORE := [[.35,.040],[.7,.038],[1.,.034],[1.35,.036]]
const ELBOW := .040
# Thigh at the hip and at the knee.
const THIGH := Vector2(.094,.084)
const MARGIN := .018
const ROUNDS := 4

# Outward push that clears a sphere from the trunk, zero well outside it.
static func trunk(pelvis: Transform3D, chest: Transform3D, p: Vector3, radius: float) -> Vector3:
	var low := pelvis.affine_inverse()*p
	var high := chest.affine_inverse()*p
	var t := smoothstep(.98,1.17,.5*(low.y+high.y))
	var q := low.lerp(high,t)
	if q.y<TRUNK[0][0]-.06 or q.y>TRUNK[-1][0]: return Vector3.ZERO
	var i := 1
	while i<TRUNK.size()-1 and TRUNK[i][0]<q.y: i += 1
	var a: Array = TRUNK[i-1]
	var b: Array = TRUNK[i]
	var u := clampf((q.y-a[0])/(b[0]-a[0]),0.,1.)
	var wide: float = lerpf(a[1],b[1],u)+radius
	var deep: float = lerpf(a[2],b[2],u) if q.z>0. else lerpf(a[3],b[3],u)
	deep += radius
	var flat := Vector2(q.x/wide,q.z/deep)
	var e := maxf(flat.length(),.2)
	var slope := Vector2(flat.x/wide,flat.y/deep)/e
	var depth := (1.-e)/maxf(slope.length(),.001)
	var fade := 1.-smoothstep(1.30,1.34,q.y)
	fade *= smoothstep(TRUNK[0][0]-.06,TRUNK[0][0],q.y)
	depth = ease_in(depth)*fade
	if depth<=0.: return Vector3.ZERO
	var out := slope.normalized()*minf(depth,.09)
	return pelvis.basis.slerp(chest.basis,t)*Vector3(out.x,0.,out.y)

static func capsule(a: Vector3, b: Vector3, p: Vector3, radius: float) -> Vector3:
	var near := Geometry3D.get_closest_point_to_segment(p,a,b)
	var to := p-near
	radius += lerpf(THIGH.x,THIGH.y,a.distance_to(near)/a.distance_to(b))
	var depth := ease_in(radius-to.length())
	return to.normalized()*minf(depth,.09) if depth>0. else Vector3.ZERO

# Starts a little before contact, so an arm never stops dead against the cloth.
static func ease_in(depth: float) -> float:
	var d := depth+MARGIN
	if d<=0.: return 0.
	return d*d/(4.*MARGIN) if d<2.*MARGIN else d-MARGIN

# Returns the cleared upper arm, forearm and hand bases.
static func arm(pose: Dictionary, thighs: Array, root: Vector3, bases: Array, u: Vector3, v: Vector3, hinge: Vector3, share: float) -> Array:
	var upper: Basis = bases[0]
	var fore: Basis = bases[1]
	var hand: Basis = bases[2]
	for round in ROUNDS:
		var moved := 0.
		var k := root+upper*u
		var push := trunk(pose.Pelvis,pose.Chest,k,ELBOW)*share
		if push!=Vector3.ZERO:
			var swing := Basis(Quaternion((k-root).normalized(),(k+push-root).normalized()))
			upper = swing*upper
			fore = swing*fore
			hand = swing*hand
			k = root+upper*u
			moved = push.length()
		for spot in FORE:
			var s: Vector3 = k+fore*v*spot[0]
			push = trunk(pose.Pelvis,pose.Chest,s,spot[1])
			for t in thighs: push += capsule(t[0],t[1],s,spot[1])
			if push==Vector3.ZERO: continue
			push *= share
			moved = maxf(moved,push.length())
			# Turn the upper arm in its socket first, then open the elbow. Both
			# are joints; swinging the forearm off its hinge is not.
			var lever := s-k
			for axis: Vector3 in [(k-root).normalized(),(upper*hinge).normalized()]:
				var tangent := axis.cross(lever)
				var turn := clampf(push.dot(tangent)/(tangent.length_squared()+.0016),-.35,.35)
				var twist := Basis(axis,turn)
				if axis.is_equal_approx((k-root).normalized()): upper = twist*upper
				fore = twist*fore
				hand = twist*hand
				lever = twist*lever
			# What neither joint can give comes from the shoulder.
			var rest := (push-(k+lever-s))*.5
			var swing := Basis(Quaternion((k+lever-root).normalized(),(k+lever+rest-root).normalized()))
			upper = swing*upper
			fore = swing*fore
			hand = swing*hand
			k = root+upper*u
		if moved<.0005: break
	return [upper,fore,hand]

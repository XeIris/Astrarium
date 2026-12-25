class_name PadDeck
extends Precinct

# On the mound of a launch pad, in its complex's own metres from the top of the mound: the
# rocket stands at the middle and the crawler road leaves toward -z. She keeps to the
# part of the deck on that side, behind the barriers.

const ROOM := Rect2(-34.,-96.,68.,56.)
const VAN := Vector3(-21.,0.,-88.)
const FENCE := [AABB(Vector3(-1.5,0.,-.03),Vector3(3.,1.05,.06))]

var id := ""

func _init(pad: String) -> void:
	id = pad
	var r := ROOM
	floors.append(r)
	block(Vector2(r.position.x-.6,r.end.x+.6),Vector2(-.12,.008),Vector2(r.position.y-.6,r.end.y+.6),"pad_deck",false,false)
	for x: float in [r.position.x,r.end.x]: _barrier(Vector2(x,r.position.y),Vector2(x,r.end.y))
	for z: float in [r.position.y,r.end.y]: _barrier(Vector2(r.position.x,z),Vector2(r.end.x,z))
	put("van_crew",quarter(VAN,1),LaunchPark.BUS)
	spots.append({"id": "back", "at": VAN+Vector3(.4,0.,1.95), "yaw": PI, "say": "Ride back to Launch"})
	# Lights that look in from two corners, and what stands along the barrier between them.
	put("pad_flood",quarter(Vector3(-32.4,0.,-41.6),2),FLOOD,false)
	put("pad_flood",quarter(Vector3(32.4,0.,-94.2),0),FLOOD,false)
	put("pad_hose",quarter(Vector3(-33.3,0.,-76.),1),[AABB(Vector3(-.51,0.,-.21),Vector3(1.02,1.48,.42))])
	put("pad_hose",quarter(Vector3(33.3,0.,-60.),3),[AABB(Vector3(-.51,0.,-.21),Vector3(1.02,1.48,.42))])
	put("pad_post",quarter(Vector3(-33.5,0.,-84.),1),[AABB(Vector3(-.22,0.,-.13),Vector3(.44,2.2,.38))],false)
	put("pad_post",quarter(Vector3(12.,0.,-40.5),2),[AABB(Vector3(-.22,0.,-.13),Vector3(.44,2.2,.38))],false)
	# Notices on the barrier toward the rocket, and one by the van.
	for i in 4: put("pad_sign_a" if i%2==0 else "pad_sign_b",quarter(Vector3(-22.+14.*i,.76,-40.036),2),SIGN,false)
	for z: float in [-90.,-66.]: put("pad_sign_b" if z<-80. else "pad_sign_a",quarter(Vector3(-33.964,.76,z),1),SIGN,false)
	# Where the pad's crew works from: their cabin with a seat outside it, and what is kept within reach.
	put("pad_cabin",quarter(Vector3(29.6,0.,-82.),3),[AABB(Vector3(-3.05,0.,-1.25),Vector3(6.1,2.74,2.56)),AABB(Vector3(-1.73,0.,1.26),Vector3(.06,1.18,.81))])
	shelters.append((quarter(Vector3(29.6,0.,-82.),3)*AABB(Vector3(-3.05,0.,-1.25),Vector3(6.1,2.74,2.9))).abs())
	put("bench",quarter(Vector3(27.3,0.,-85.),1),Finishes.BENCH)
	put("court_bin",quarter(Vector3(27.5,0.,-87.4),0),[AABB(Vector3(-.23,0.,-.23),Vector3(.46,1.05,.46))])
	put("pad_shower",quarter(Vector3(32.6,0.,-71.5),3),[AABB(Vector3(-.17,0.,-.42),Vector3(.52,2.3,.60))])
	put("pad_valves",quarter(Vector3(32.,0.,-51.),3),[AABB(Vector3(-1.25,0.,-.57),Vector3(2.5,2.38,1.14))])
	put("pad_mast",quarter(Vector3(31.6,0.,-43.4),0),[AABB(Vector3(-.09,0.,-.10),Vector3(.18,7.,.20))],false)
	put("pad_windsock",quarter(Vector3(31.6,6.72,-43.4),0),[AABB(Vector3(.06,-.30,-.30),Vector3(2.3,.60,.60))],false)
	put("pad_steps",quarter(Vector3(24.,0.,-43.6),2),[AABB(Vector3(-.51,0.,-1.02),Vector3(1.02,3.,2.03))],false)
	put("pad_bottles",quarter(Vector3(-32.7,0.,-54.),1),[AABB(Vector3(-.97,0.,-.40),Vector3(2.,2.02,.80))])
	put("pad_drum",quarter(Vector3(-31.,0.,-65.),1),[AABB(Vector3(-.61,0.,-.44),Vector3(1.22,1.16,.90))])
	for at: Vector3 in [Vector3(-28.9,0.,-63.1),Vector3(-28.7,0.,-66.6),Vector3(-19.7,0.,-61.2),Vector3(-19.6,0.,-62.9),Vector3(22.3,0.,-42.2),Vector3(22.4,0.,-45.4)]: put("pad_cone",quarter(at,0),[AABB(Vector3(-.21,0.,-.21),Vector3(.42,.71,.42))],false)
	# Which pad it is, for whoever steps out of the van.
	put("pad_board",quarter(BOARD,2),[AABB(Vector3(-1.33,.9,-.14),Vector3(2.66,1.34,.21)),AABB(Vector3(-1.1,0.,-.22),Vector3(.30,2.15,.30)),AABB(Vector3(.80,0.,-.22),Vector3(.30,2.15,.30))])
	# A lead over the painted way, under ramps, and the rings that a crane is tied down to.
	for i in 7: put("pad_ramp",quarter(Vector3(-18.1+.9*i,0.,-62.),0),[],false)
	for x: float in [-27.,-9.,9.,27.]:
		for z: float in [-93.,-75.,-57.,-45.]: put("pad_anchor",quarter(Vector3(x,.008,z),0),[],false)
	settle()

const BOARD := Vector3(-9.6,0.,-77.)
const SIGN := [AABB(Vector3(-.31,-.26,0.),Vector3(.62,.52,.01))]
const FLOOD := [AABB(Vector3(-.60,0.,-.43),Vector3(1.20,.74,.86)),AABB(Vector3(.33,0.,-.07),Vector3(.14,3.9,.14))]

# Lengths of fence end to end, stretched a little to come out even.
func _barrier(a: Vector2, b: Vector2) -> void:
	var n := roundi(a.distance_to(b)/2.95)
	var turned := absf(b.x-a.x)<.01
	var long := a.distance_to(b)/n
	for i in n:
		var c := a.lerp(b,(i+.5)/n)
		var to := quarter(Vector3(c.x,0.,c.y),1 if turned else 0)
		put("pad_fence",to.scaled_local(Vector3(long/2.95,1.,1.)),FENCE,false)

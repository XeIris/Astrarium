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
	settle()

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

extends RefCounted

# What Trade has for the people who come there, beyond the seats and sights that Haunts finds for itself: where they may
# walk, the rail, where they stop to talk, and where they come from. In the place's metres, as HarbourPark is.

const L := Crescent.LEVEL
const SEA := -PI*.5

static func plan() -> Dictionary:
	var rail := -51.8
	return {"level": L, "hub": Rect2(-51.,160.,130.,66.),
		# The promenade, the square and the way to the pier; the market, the exhibition's hall and the station's to come from.
		"rects": [Rect2(-51.9,60.,66.,240.),Rect2(14.,158.,104.,108.),Rect2(-120.,205.3,69.,13.4),Rect2(27.,110.,70.,48.),Rect2(59.,264.,14.,24.),Rect2(117.,206.,32.8,12.),Rect2(108.,264.,10.,74.)],
		"grass": [Rect2(-26.,74.,30.,38.),Rect2(-26.,268.,30.,20.),Rect2(29.,223.,25.,30.),Rect2(77.,226.,32.,25.),Rect2(-52.,60.,4.,240.),
			# The bicycles' lane is to be crossed.
			Rect2(8.6,60.,3.8,240.)],
		"shut": [Rect2(-53.,226.5,16.,27.),Rect2(15.,229.,11.,18.)],
		"rails": [[Vector2(rail,62.),Vector2(rail,106.),SEA],[Vector2(rail,109.),Vector2(rail,170.),SEA],[Vector2(rail,173.),Vector2(rail,203.),SEA],[Vector2(rail,254.),Vector2(rail,298.),SEA],
			[Vector2(-114.,205.2),Vector2(-56.,205.2),PI]],
		"rings": [Vector2(64.,227.),Vector2(48.,212.4),Vector2(-9.,212.),Vector2(-43.,216.),Vector2(-44.,160.),Vector2(-32.6,118.),Vector2(38.4,167.),Vector2(64.,164.),Vector2(88.,214.4),Vector2(-42.6,92.),
			Vector2(102.,209.),Vector2(-34.,262.),Vector2(2.4,228.),Vector2(16.6,204.4),Vector2(-81.,214.6)],
		"waits": [[Vector2(76.,212.2),PI*.5],[Vector2(52.,208.6),-PI*.5],[Vector2(108.6,206.8),-PI*.5],[Vector2(-28.6,208.),0.],[Vector2(-37.,196.4),-PI*.5],[Vector2(15.6,216.),PI*.5],[Vector2(62.,240.),0.],
			[Vector2(-31.,222.4),0.],[Vector2(-19.4,181.),-PI*.5],[Vector2(103.4,192.4),PI*.5]],
		# At the platform beside the train's doors, and out of the way of whoever gets off.
		"ends": [[Vector2(148.6,209.6),-PI*.5],[Vector2(148.6,214.4),-PI*.5],[Vector2(112.4,335.),PI],[Vector2(66.,284.),PI],[Vector2(-101.,208.6),0.],[Vector2(62.,118.),0.],[Vector2(38.6,120.),0.]]}

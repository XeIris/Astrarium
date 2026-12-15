extends RefCounted

## A single performance for home.wav. Times are absolute seconds so seeking,
## real-time playback and frame-stepped capture all evaluate the same curves.
const VOICE := preload("res://tools/portrait/home.wav")
const FPS := 30
# Opening, spread (negative rounds the lips), upper teeth, tongue tip.
const REST := Vector4.ZERO
const A := Vector4(.94,.05,.64,.03)
const E := Vector4(.47,.78,.85,.05)
const I := Vector4(.28,.87,.85,.12)
const O := Vector4(.68,-.66,.08,.06)
const U := Vector4(.32,-.95,.04,.07)
const L := Vector4(.25,.24,.81,.86)
const TH := Vector4(.25,.30,.64,1.)
const S := Vector4(.12,.55,.69,.32)
const B := Vector4(0.,-.08,0.,0.)
const SMALL := Vector4(.33,.02,.42,.27)
const MID := Vector4(.65,.19,.68,.09)
# Lead the vowel with the next mouth shape. Hold the two B closures and
# the final M in "home" across the acoustic transition.
const CUES := [
	[0.,REST],[.49,REST],
	# Hey… can you see that little blue dot?
	[.60,SMALL],[.73,MID],[.84,E],[.97,I],[1.09,REST],[1.21,REST],
	[1.29,SMALL],[1.36,MID],[1.42,L],[1.49,U],[1.55,U],[1.61,S],
	[1.71,I],[1.79,I],[1.86,TH],[1.94,A],[2.04,L],[2.12,I],[2.21,SMALL],
	[2.26,L],[2.315,B],[2.38,B],[2.43,L],[2.49,U],[2.585,U],[2.655,L],
	[2.74,SMALL],[2.83,A],[2.95,A],[3.055,L],[3.15,REST],
	# That's home.
	[3.70,REST],[3.82,TH],[3.94,A],[4.02,MID],[4.09,S],[4.19,S],
	[4.28,SMALL],[4.365,O],[4.47,O],[4.545,U],[4.61,B],[4.76,B],[4.87,REST],
	# I know.
	[5.61,REST],[5.74,A],[5.84,MID],[5.92,I],[6.00,L],[6.12,O],[6.225,O],
	[6.32,U],[6.44,REST],
	# I thought it would look bigger, too.
	[6.64,REST],[6.76,MID],[6.86,I],[6.95,TH],[7.06,Vector4(.79,-.23,.46,.08)],
	[7.18,L],[7.25,I],[7.32,U],[7.40,SMALL],[7.46,L],[7.57,Vector4(.41,-.58,.24,.06)],
	[7.67,SMALL],[7.735,B],[7.815,B],[7.90,I],[8.00,SMALL],[8.105,Vector4(.39,-.14,.32,.11)],
	[8.23,REST],[8.315,L],[8.41,U],[8.60,U],[8.73,Vector4(.18,-.52,.07,.04)],[8.85,REST]
]

var lips := REST
var jaw := 0.
var cheeks := Vector2.ZERO
var brows := Vector2.ZERO
var head := Vector3.ZERO
var sway := Vector2.ZERO
var aim := Vector2.ZERO
var blink := 0.
var smile := 0.
var corners := Vector2.ZERO

static func shape(t: float) -> Vector4:
	if t<=0. or t>=CUES[-1][0]: return REST
	for i in range(1,CUES.size()):
		var b: Array = CUES[i]
		if t<=b[0]:
			var a: Array = CUES[i-1]
			var start: Vector4 = a[1]
			return start.lerp(b[1],smoothstep(a[0],b[0],t))
	return REST

static func beat(t: float,a: float,b: float,c: float,d: float) -> float:
	return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))

static func blink_at(t: float,at: float) -> float:
	return beat(t,at-.081,at,at+.024,at+.152)

static func yaw_at(t: float) -> float:
	var hello := beat(t,.24,.61,.89,1.42)
	var point := beat(t,1.44,2.41,4.52,5.64)
	var laugh := beat(t,5.28,5.76,6.21,6.83)
	var finish := beat(t,7.54,8.49,9.28,9.99)
	return -.108*hello+.284*point-.165*laugh-.055*finish

func sample(t: float) -> void:
	lips = shape(t)
	# The mandible carries through rapid tongue and lip consonants.
	jaw = .22*shape(t-.083).x+.4*shape(t-.024).x+.27*lips.x+.11*shape(t+.044).x
	var hello := beat(t,.24,.61,.89,1.42)
	var point := beat(t,1.44,2.41,4.52,5.64)
	var question := beat(t,1.77,2.60,2.98,3.58)
	var home := beat(t,3.37,4.26,4.90,5.70)
	var laugh := beat(t,5.28,5.76,6.21,6.83)
	var finish := beat(t,7.54,8.49,9.28,9.99)
	var nod := beat(t,5.66,5.98,6.03,6.48)
	var release := beat(t,6.02,6.19,6.26,6.62)
	var breath := sin(2.1*t)*beat(t,0.,.4,9.20,10.)
	var pose := beat(t,0.,.46,9.26,10.)
	head = Vector3(.08*nod-.025*release-.047*question+.036*home+.012*breath,
		yaw_at(t),
		.042*hello-.048*point+.081*laugh-.038*finish)
	# Let the tips lag a turn or nod by a few frames. Evaluate the
	# earlier trajectory directly so scrubbing cannot accumulate drift.
	sway = Vector2((yaw_at(t-.11)-head.y)*45.,(beat(t-.1,5.66,5.98,6.03,6.48)-nod)*4.)
	# Look at the window before turning, then meet the viewer's eye
	# before the smile reaches the lower lids.
	var glance := beat(t,1.27,1.405,4.88,5.04)
	aim = Vector2(.125*hello+.67*glance-.31*point+.25*laugh+.13*finish,
		-.18*glance+.065*question+.15*home-.11*nod+.086*breath)
	aim += Vector2(-.29,.32)*beat(t,0.,.055,.26,.38)
	blink = maxf(blink_at(t,.32),maxf(blink_at(t,3.38),maxf(blink_at(t,5.085),blink_at(t,7.44))))
	blink = maxf(blink,.77*blink_at(t,9.43))
	smile = .18*hello+.13*question+.25*home+.69*laugh+.19*pose+.48*finish
	corners = Vector2(.47*finish+.24*hello,.32*laugh+.13*home)
	cheeks = Vector2(.73,.67)*smile+corners*.31+Vector2.ONE*(.24*maxf(lips.y,0.)-.11*jaw)
	brows = Vector2(.55,.40)*hello+Vector2(.75,.94)*question-Vector2(.12,.22)*home
	brows += Vector2(.38,.12)*laugh+Vector2(.12,.42)*finish

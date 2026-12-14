extends "res://tools/character/tailor.gd"

const SKIN := "ffdcc4"
const DARK := "301e29"
const BRASS := "efb86c"

# A flatter facial plane keeps both eyes legible in three-quarter view.
func _width(y: float) -> float:
	var a := clampf((y-1464.)/238.,0.,1.)
	return 105.*pow(maxf(0.00001,4.*a*(1.-a)),0.56)*lerpf(0.70,1.,smoothstep(1466.,1550.,y))

func _front(x: float, y: float) -> float:
	var w := _width(y)
	var cheek := pow(maxf(0.,1.-x*x/(w*w)),0.38)
	var jaw := smoothstep(1464.,1580.,y)
	var nose := 11.*exp(-x*x/65.-pow((y-1534.)/9.,2.))
	var z := lerpf(68.,-9.,jaw)+(24.+92.*jaw)*cheek+8.*exp(-pow((y-1504.)/24.,2.))*cheek
	return z+nose-113.*pow(smoothstep(1600.,1702.,y),3.)*cheek

func _stroke(points: Array, side: int, color: String, lift := 2.) -> void:
	var path := []
	for p in points:
		path.append([side*p[0],p[1],_front(p[0],p[1])+lift,p[2]])
	sweep(path,color,0.37,5,8)

func _eye(side: int) -> void:
	fabric = "eye"
	grid(15,48,"ffffff",func(u,v):
		var x: float = 15.+54.*u
		var a: float = pow(sin(PI*clampf(u,.0001,.9999)),.68)
		var y: float = 1561.+u*6.+a*lerpf(-10.,15.,v)
		return Vector3(side*x,y,_front(x,y)+1.5+1.8*a*sin(v*PI)))
	fabric = "lash"
	_stroke([[14,1561,.23],[23,1572,1.46],[38,1579,2.36],[55,1579,3.12],
		[68,1573,3.5],[76,1577,.16]],side,DARK,3.1)
	_stroke([[59,1577,1.6],[68,1571,2.95],[66,1564,1.5],[59,1558,.25]],side,DARK,3.2)
	_stroke([[63,1576,1.56],[70,1581,.09]],side,DARK,3.3)
	_stroke([[59,1577,1.33],[64,1582,.09]],side,DARK,3.3)
	_stroke([[23,1556,.15],[41,1554,.44],[55,1557,.56],[66,1564,.18]],side,"884848")
	fabric = "ink"
	_stroke([[19,1579,.13],[36,1586,.56],[52,1586,.15]],side,"b26a59")
	_stroke([[15,1595,.31],[26,1598,1.65],[50,1600,1.48],[68,1594,.14]],side,"543039")
	for x in [43,47,51]:
		_stroke([[x,1538,.18],[x+2,1542,.5]],side,"f49984")

func portrait() -> void:
	joint = "head"
	fabric = "skin"
	grid(84,96,SKIN,func(u,v):
		var y: float = 1464.+238.*v
		var x := _width(y)*sin(TAU*u)
		var z := _front(x,y)
		if cos(TAU*u)<0.:
			z = _front(_width(y),y)+cos(TAU*u)*_width(y)*1.04
		return Vector3(x,y,z))
	loft([[1360,54,47,0],[1410,39,41,0],[1475,36,39,3],[1520,58,61,6]],SKIN)
	for s in [-1,1]:
		fabric = "skin"
		oval(Vector3(101*s,1543,1),Vector3(16,27,14),SKIN)
		oval(Vector3(105*s,1543,9),Vector3(10,17,7),"df9277")
		_eye(s)
		fabric = "metal"
		oval(Vector3(s*106,1523,13),Vector3(4,5,4),BRASS)
	fabric = "ink"
	_stroke([[-17,1507,.18],[-12,1505,.86],[-2,1503,1.02],[9,1504,.95],[18,1508,.20]],1,"7f3838")
	_stroke([[-6,1499,.1],[0,1498,.76],[7,1499,.15]],1,"f29882")
	_stroke([[-5,1531,.1],[-1,1529,1.12],[3,1530,.25]],1,"ca785e")
	_bob()

func _bob() -> void:
	fabric = "hair"
	# Crown ends above the eyes. Overlapping locks form the rest of the silhouette.
	grid(30,64,"cccccc",func(u,v):
		var a: float = u*TAU
		var phi: float = v*(1.38+1.21*smoothstep(.4,1.62,minf(a,TAU-a)))+.002
		return Vector3(122.*sin(a)*sin(phi),1589.+142.*cos(phi),-8.+139.*cos(a)*sin(phi)))
	grid(16,58,"8c8c8c",func(u,v):
		var a: float = lerpf(.936,TAU-.936,u)
		var radius := 118.-13.*pow(1.-v,2.)
		return Vector3(radius*sin(a),1466.+9.*sin(32.*a)+146.*v,-4.+(radius+8.)*cos(a)),false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 817
	for s in [-1,1]:
		for i in 17:
			var a: float = lerpf(.88,PI,float(i)/16.)
			var dx: float = s*sin(a)
			var dz := cos(a)
			var tip := rng.randf_range(1426,1486)
			var fly := rng.randf_range(-12.,15.)
			var path := [[dx*29,1719,dz*40-23,6],[dx*91,1680,dz*98-8,23],
				[dx*119,1587,dz*130-5,24],[dx*119,1512,dz*130-13,21],
				[dx*(118+fly),tip,dz*127-6+fly,.28]]
			sweep(path,["d5d5d5","999999","eeeeee","bbbbbb"][i%4],.45,7,12,Vector3(dx,0,dz))
		for i in 6:
			var x: float = s*(85.+i*5)
			var length := rng.randf_range(1452.,1519.)
			sweep([[s*14,1712,52,6],[s*74,1660,101,17],[x,1597,92-i*4,13],
				[x+s*4,1547,77-i*4,11],[x-s*14,length,83-i*4,.18]],"cfcfcf",.34,7)
		for i in 7:
			var x: float = s*(115+i*1.6)
			sweep([[s*64,1690,86,.22],[x,1600,51,1.48],[x+s*6,1517,33,1.16],
				[x+s*rng.randf_range(-14.,17.),rng.randf_range(1430.,1510.),37,.1]],"e4e4e4",.65,8,6)
		for i in 3:
			sweep([[s*35,1719,25,.2],[s*(88+i*4),1686,75,1.26],
				[s*(123+i*3),1614,63,1.1],[s*(139+i*4),1567-i*15,29,.15]],"eeeeee",.8,9,6)
	var fringe := [
		[[-24,1709,67,4],[-70,1666,111,21],[-90,1608,92,15],[-97,1549,72,.2]],
		[[-10,1711,59,4],[-40,1678,110,26],[-63,1621,112,22],[-78,1571,93,.2]],
		[[-19,1711,61,3],[29,1682,105,28],[81,1636,111,17],[94,1563,78,.2]],
		[[-22,1719,49,7],[19,1681,120,29],[56,1628,129,20],[81,1596,104,.2]],
		[[-16,1713,60,4],[-11,1660,135,23],[-25,1621,128,15],[-51,1587,112,.24]],
		[[-26,1709,75,3],[2,1662,132,22],[22,1615,132,14],[33,1587,116,.26]],
		[[-12,1713,70,3],[-4,1664,137,16],[-6,1609,131,9],[-20,1574,116,.12]]]
	for i in fringe.size():
		var lock: Array = fringe[i]
		sweep(lock,"ffffff" if i%2 else "cbcbcb",.30,8,14)
		var strand := []
		for p in lock:
			strand.append([p[0]+p[3]*.8+5,p[1]-5,p[2]+5,.92 if p[3]>5 else .1])
		sweep(strand,"8d8d8d",.65,7,6)
	fabric = "metal"
	var orbit := []
	for i in 25:
		var a := i*TAU/24.
		orbit.append([73+19*cos(a),1636+10*cos(a)+6*sin(a),135-10*cos(a),1.3])
	sweep(orbit,BRASS,1.,2)
	oval(Vector3(73,1636,137),Vector3(6,6,6),BRASS)

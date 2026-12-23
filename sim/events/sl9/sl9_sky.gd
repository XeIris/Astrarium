class_name Sl9Sky
extends RefCounted

# Lines to draw over a frame: the planet's edge, and its latitudes and longitudes every 30°.

static func grid(g: JupiterGeom, w: float) -> Dictionary:
	var pole := g.px_of(JupiterGeom.point(PI * 0.5, 0.0)) - g.px_of(DVec3.new(0, 0, 0))
	var tilt := asin(clampf(g.o.z, -1.0, 1.0))
	var up := pole.normalized()
	var across := Vector2(-up.y, up.x)
	var mid := g.px_of(DVec3.new(0, 0, 0))
	var b: float = g.r_px * sqrt(pow(Sl9Data.FLAT_Q * cos(tilt), 2.0) + pow(sin(tilt), 2.0))
	var limb := PackedVector2Array()
	for i in 721:
		var a := i * TAU / 720.0
		limb.append(mid + across * (g.r_px * cos(a)) + up * (b * sin(a)))
	var lines: Array = []
	for i in range(-2, 3): lines.append_array(_seen(g, w, func(u: float) -> DVec3: return JupiterGeom.point(deg_to_rad(i * 30.0), u * TAU)))
	for i in 12: lines.append_array(_seen(g, w, func(u: float) -> DVec3: return JupiterGeom.point((u - 0.5) * PI, deg_to_rad(i * 30.0))))
	return {"limb": limb, "lines": lines}

static func _seen(g: JupiterGeom, w: float, at: Callable) -> Array:
	var out := []
	var run := PackedVector2Array()
	for i in 121:
		var p: DVec3 = at.call(i / 120.0)
		var q := g.px_of(p)
		if JupiterGeom.normal(p).dot(g.o) > 0.02 and q.x > -20.0 and q.y > -20.0 and q.x < w + 20.0 and q.y < w + 20.0: run.append(q)
		else:
			if run.size() > 1: out.append(run)
			run = PackedVector2Array()
	if run.size() > 1: out.append(run)
	return out

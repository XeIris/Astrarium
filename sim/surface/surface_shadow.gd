class_name SurfaceShadow
extends RefCounted

# How much of the Sun a point at a site sees past the site's own ground: the CPU half of
# shaders/surface/ground.gdshader's smooth Catmull-Rom march, step for step, so a check can hold the frame to it.
# docs/physics/surface.md#the-ground-close-up.

## Steps along the ray, the first one's length, m, and each one's growth: 0.6 m to ~40 km.
const STEPS := 40
const FIRST := 0.6
const GROWTH := 1.32
## Clearance, m, plus a fraction of the distance: smooth bicubic heightfield avoids flat-triangle self-snapping.
const BIAS := 0.05
const BIAS_K := 0.002

## The Sun's visible fraction, 0..1, at (e, n) m east and north of the site's origin and height y in its
## frame, toward `sun` (unit, site frame: x west, y up, z north) of angular radius `ang` rad.
static func visibility(grids: Array, e: float, n: float, y: float, sun: Vector3, ang: float, R: float, top: float) -> float:
	if sun.y <= -ang: return 0.0
	var horiz := Vector2(-sun.x, sun.z)
	var start_y := smooth_y(grids, e, n, R)
	var base_y := y if is_nan(start_y) else start_y
	var vis := 1.0
	var t := FIRST
	for k in STEPS:
		var pe := e + horiz.x * t
		var pn := n + horiz.y * t
		var ray := base_y + sun.y * t
		if ray > top: break
		var ground := smooth_y(grids, pe, pn, R)
		if is_nan(ground): break
		var rise := (ground + BIAS + BIAS_K * t - ray) / t
		vis = minf(vis, clampf(0.5 - rise / (2.0 * ang), 0.0, 1.0))
		if vis <= 0.0: return 0.0
		t *= GROWTH
	return vis * vis * (3.0 - 2.0 * vis)

static func _cr_w(t: float) -> Vector4:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * Vector4(
		-t + 2.0 * t2 - t3,
		2.0 - 5.0 * t2 + 3.0 * t3,
		t + 4.0 * t2 - 3.0 * t3,
		-t2 + t3
	)

static func _bicubic_h(g: Dictionary, e: float, n: float) -> float:
	var w: int = g.n
	var half: float = g.half
	var step := 2.0 * half / float(w - 1)
	var fx := clampf((e + half) / step, 0.0, float(w - 1) - 1e-4)
	var fy := clampf((n + half) / step, 0.0, float(w - 1) - 1e-4)
	var cx := int(floorf(fx))
	var cy := int(floorf(fy))
	var wx := _cr_w(fx - cx)
	var wy := _cr_w(fy - cy)
	var h: PackedFloat32Array = g.h
	var ix0 := clampi(cx - 1, 0, w - 1)
	var ix1 := clampi(cx, 0, w - 1)
	var ix2 := clampi(cx + 1, 0, w - 1)
	var ix3 := clampi(cx + 2, 0, w - 1)
	var y := 0.0
	for j in 4:
		var iy := clampi(cy + j - 1, 0, w - 1) * w
		var rx := h[iy + ix0] * wx.x + h[iy + ix1] * wx.y + h[iy + ix2] * wx.z + h[iy + ix3] * wx.w
		y += rx * wy[j]
	return y

## Smooth C1 Catmull-Rom heightfield in the site's frame at (e, n), matching ground.gdshader's smooth_height().
static func smooth_y(grids: Array, e: float, n: float, R: float) -> float:
	if grids.size() < 2: return NAN
	var near_g: Dictionary = grids[0]
	var far_g: Dictionary = grids[1]
	var near_half: float = near_g.half
	var far_half: float = far_g.half
	var edge := maxf(absf(e), absf(n))
	if edge >= far_half: return NAN
	var y: float
	if edge < near_half * 0.9:
		y = _bicubic_h(near_g, e, n)
	elif edge < near_half:
		var yn := _bicubic_h(near_g, e, n)
		var yf := _bicubic_h(far_g, e, n)
		var u := clampf((edge / near_half - 0.9) / 0.1, 0.0, 1.0)
		y = lerpf(yn, yf, u * u * (3.0 - 2.0 * u))
	else:
		y = _bicubic_h(far_g, e, n)
	return y - (e * e + n * n) / (2.0 * R)

## The ground's exact mesh height in the site's frame at (e, n): the near grid's triangles inside it, else the far
## grid's, with the curvature drop. NAN off the far grid. Used for view-ray / shadow-ray intersections against the mesh.
static func ground_y(grids: Array, e: float, n: float, R: float) -> float:
	for g: Dictionary in grids:
		var half: float = g.half
		if absf(e) >= half or absf(n) >= half: continue
		var cells: int = int(g.n) - 1
		var step := 2.0 * half / float(cells)
		var fx := (e + half) / step
		var fy := (n + half) / step
		var i := mini(int(fx), cells - 1)
		var j := mini(int(fy), cells - 1)
		var tx := fx - i
		var ty := fy - j
		var h: PackedFloat32Array = g.h
		var w: int = g.n
		var near_half := 0.0 if is_same(g, grids[0]) else float(grids[0].half)
		var at := func(a: int, b: int) -> float:
			var tuck := absf(-half + a * step) < near_half and absf(-half + b * step) < near_half
			return h[b * w + a] - (SiteScene.TUCK if tuck else 0.0)
		var h00: float = at.call(i, j)
		var h10: float = at.call(i + 1, j)
		var h01: float = at.call(i, j + 1)
		var y: float
		if tx + ty <= 1.0: y = h00 + tx * (h10 - h00) + ty * (h01 - h00)
		else:
			var h11: float = at.call(i + 1, j + 1)
			y = h11 + (1.0 - tx) * (h01 - h11) + (1.0 - ty) * (h10 - h11)
		return y - (e * e + n * n) / (2.0 * R)
	return NAN

class_name NativeLibm
## Which libm functions the native library and the engine round differently. A native twin
## matches its GDScript kernel bit for bit only where both call the same libm: on Windows
## MinGW's sin and cos differ from the engine's by an ulp or so.

const NAMES := ["sin", "cos", "tan", "exp", "log", "atan2", "tanh", "pow", "sqrt", "atan"]
## Where the libms differ, against a field's largest value: an ulp or so from each differing
## call, which FFT stages and long sums carry to ~1e-15 (6.7e-16 m of a 2 m sea on Windows).
const TOL := 1e-12
## The same for a float32 field, where a differing double can round to the neighbouring float.
const TOL_F32 := 1e-6

static var _differ = null

## The names in `fns` whose native results differ from the engine's at 64 fixed arguments
## each, in the ranges the kernels use. A library without the probe, or without one of its
## functions, counts as differing.
static func differences(fns: Array = NAMES) -> PackedStringArray:
	if _differ == null: _differ = _probe()
	var out := PackedStringArray()
	for name in fns:
		if not NAMES.has(name):
			push_error("NativeLibm: %s is not probed" % name)
			out.append(name)
		elif (_differ as PackedStringArray).has(name):
			out.append(name)
	return out

static func _probe() -> PackedStringArray:
	if not (ClassDB.class_exists("NBodyKernel") and ClassDB.class_has_method("NBodyKernel", "libm")):
		return PackedStringArray(NAMES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var buf := PackedFloat64Array([0.0])
	var want := PackedFloat64Array()
	for f in NAMES.size():
		for k in 64:
			var x := rng.randf_range(-10.0, 10.0)
			var y := rng.randf_range(-10.0, 10.0)
			var r := 0.0
			match f:
				0: r = sin(x)
				1: r = cos(x)
				2: r = tan(x)
				3:
					x = rng.randf_range(-50.0, 5.0)
					r = exp(x)
				4:
					x = rng.randf_range(1e-6, 100.0)
					r = log(x)
				5: r = atan2(x, y)
				6: r = tanh(x)
				7:
					x = rng.randf_range(1e-3, 10.0)
					y = rng.randf_range(-6.0, 6.0)
					r = pow(x, y)
				8:
					x = absf(x) * 10.0
					r = sqrt(x)
				9: r = atan(x)
			buf.append_array([float(f), x, y, 0.0])
			want.append(r)
	buf[0] = float(buf.size())
	var got: PackedFloat64Array = ClassDB.class_call_static("NBodyKernel", "libm", buf)
	var out := PackedStringArray()
	for f in NAMES.size():
		for k in 64:
			var j := f * 64 + k
			if got.size() != buf.size() or got[1 + 4 * j + 3] != want[j]:
				out.append(NAMES[f])
				break
	return out

## The worst difference between two fields of `stride` interleaved channels, each channel
## against its own largest magnitude (a stride of the size compares element by element).
## INF when the sizes differ or a non-finite value differs.
static func field_diff(a, b, stride := 1) -> float:
	if a.size() != b.size() or stride < 1 or a.size() % stride != 0: return INF
	var worst := 0.0
	for c in stride:
		var top := 0.0
		var d := 0.0
		for i in range(c, a.size(), stride):
			var x: float = a[i]
			var y: float = b[i]
			if not (is_finite(x) and is_finite(y)):
				if not (x == y): return INF
				continue
			top = maxf(top, maxf(absf(x), absf(y)))
			d = maxf(d, absf(x - y))
		if d > 0.0: worst = maxf(worst, d / top)
	return worst

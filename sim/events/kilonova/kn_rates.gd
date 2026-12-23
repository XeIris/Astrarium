class_name KnRates
extends RefCounted

## Simulated seconds a second for the source view's "Follow": the last orbits a thousand times slower than life, then
## faster and faster as the debris spreads.
static func pace(t: float) -> float:
	if t < -20.0: return maxf(-(t + 10.0) / 2.5, 6.0)
	if t < -0.02: return clampf(-t / 4.0, 0.0025, 6.0)
	if t < 0.004: return 0.0009
	if t < 86400.0: return maxf(t * 0.24, 0.0009)
	return minf(t * 0.13, 50000.0)

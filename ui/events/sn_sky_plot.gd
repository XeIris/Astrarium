class_name SnSkyPlot
extends EventPlot

# An EventPlot of a photograph: one degree (or arcsecond) is as long up as across.

func _init(asp := 0.8, h := -1.0) -> void:
	super(asp, h)
	pad = [6.0, 6.0, 26.0, 34.0]

func box() -> Rect2:
	var r := super()
	var want := absf((y1 - y0) / (x1 - x0))
	if r.size.y > r.size.x * want: return Rect2(r.position, Vector2(r.size.x, r.size.x * want))
	return Rect2(r.position + Vector2((r.size.x - r.size.y / want) * 0.5, 0.0), Vector2(r.size.y / want, r.size.y))

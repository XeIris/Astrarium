class_name SnTankMap
extends HudCanvas

# A detector's wall laid flat, one dot a phototube, as the teams' own event displays drew it:
# size and colour are the light each tube caught.

var tank: WaterTank
var idx := PackedInt32Array()
var pe := PackedFloat32Array()
var text := ""
var ring := PackedVector2Array()

func _init(det: String, h := -1.0) -> void:
	tank = WaterTank.of(det)
	super(tank.flat_size.size.y / tank.flat_size.size.x * 0.98 if h < 0.0 else 0.0, h, Color(0.012, 0.03, 0.055, 0.85), HudTheme.CLEAR)

## Charge in photoelectrons to a colour, as in the tank (sn1987a_water.gdshader): blue for one,
## green for tens, amber for hundreds.
static func colour(q: float) -> Color:
	var u := clampf(log(maxf(q, 0.6) / 0.6) / log(400.0), 0.0, 1.0)
	return HudTheme.ACCENT_2.lerp(Color(0.45, 0.95, 0.78), minf(u * 2.2, 1.0)).lerp(Color(1.0, 0.62, 0.22), smoothstep(0.42, 0.95, u))

func show_event(ev: Dictionary, label: String) -> void:
	idx = ev.get("idx", PackedInt32Array())
	pe = ev.get("pe", PackedFloat32Array())
	text = label
	# A muon's light comes from its whole track, so it has no one ring to draw.
	ring = tank.cone(ev.x, ev.d) if float(ev.get("track", 0.0)) <= 0.0 else PackedVector2Array()
	queue_redraw()

func _draw_content() -> void:
	var f := tank.flat_size
	var k := minf((size.x - 12.0) / f.size.x, (size.y - 12.0) / f.size.y)
	var o := size * 0.5 - Vector2(f.get_center().x, -f.get_center().y) * k
	var dot := clampf(0.28 * k, 0.8, 3.0)
	for i in tank.count:
		var p := o + Vector2(tank.flat[i].x, -tank.flat[i].y) * k
		draw_rect(Rect2(p - Vector2(dot, dot) * 0.5, Vector2(dot, dot)), Color(0.32, 0.5, 0.66, 0.34 if tank.dead[i] == 0 else 0.10))
	for q in ring: draw_circle(o + Vector2(q.x, -q.y) * k, 0.8, Color(1.0, 0.76, 0.38, 0.55))
	for j in idx.size():
		var p := o + Vector2(tank.flat[idx[j]].x, -tank.flat[idx[j]].y) * k
		var c := colour(pe[j])
		draw_circle(p, clampf((0.24 + 0.13 * sqrt(pe[j])) * k, 1.5, 0.62 * k), Color(c, 0.95), true, -1.0, true)
	if text != "":
		var y := 14.0
		for ln in text.split("\n"):
			draw_string(HudTheme.text_font(HudTheme.style({"fs": 9.5, "ls": 0.4})), Vector2(9.0, y), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, HudTheme.px(9.5 * HudTheme.UI_SCALE), HudTheme.TEXT)
			y += 13.0

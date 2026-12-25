extends SceneTree

# What island.py shapes the country round, from the island's own map (Crescent), as JSON.
#   Godot --headless --path . -s res://model_sources/campus/island_plan.gd -- out=/abs/plan.json

func _init() -> void:
	var to := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): to = a.trim_prefix("out=")
	var out := {"legs": [], "stops": [], "coasts": [], "pads": [], "rockets": [], "country": Crescent.COUNTRY, "level": Crescent.LEVEL, "water": Crescent.WATER,
		"summit": [Crescent.SUMMIT.x, Crescent.SUMMIT.y, Crescent.SUMMIT.z],
		"runway": [Crescent.RUNWAY.at.x, Crescent.RUNWAY.at.y, Crescent.RUNWAY.heads, Crescent.RUNWAY.long, Crescent.RUNWAY.wide]}
	for coast: Array in Crescent.COASTS: out.coasts.append(coast)
	for row: Array in Crescent.legs():
		var line: Crescent.Line = row[1]
		var points := []
		var n := line.points.size()-1
		for i in range(0,n+1,6): points.append(_row(line.points[i],line.height(line.length*i/n)))
		out.legs.append({"from": row[0], "points": points, "km": line.length/1000., "time": line.duration, "top": Array(line.speeds).max()*3.6})
	var road := Crescent.road()
	out.road = Array(road.points).map(func(p: Vector2) -> Array: return _row(p,0.))
	out.road_km = road.length/1000.
	for id: String in Crescent.STOPS.keys()+Crescent.SIGHTS.keys():
		var row := Crescent.about(id)
		var home := Crescent.frame(id)
		var corner := func(r: Rect2) -> Array: return [r.position.x-Crescent.DOCK.x,r.position.y-Crescent.DOCK.z,r.end.x-Crescent.DOCK.x,r.end.y-Crescent.DOCK.z]
		var middle := Crescent.map(home*Crescent.DOCK)
		var left := Crescent.map(home*(Crescent.DOCK+Vector3(-1000.,0.,0.)))-middle
		out.stops.append({"id": id, "at": [middle.x,middle.y], "left": [left.x,left.y], "up": home.origin.y, "own": corner.call(row.own), "core": corner.call(row.get("core",row.own))})
	for id: String in Crescent.PADS: out.pads.append([Crescent.PADS[id].at.x,Crescent.PADS[id].at.y])
	for way: Crescent.Way in Crescent.rockets(): out.rockets.append(Array(way.points).map(func(p: Vector2) -> Array: return _row(p,0.)))
	var f := FileAccess.open(to,FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	quit()

# Kilometres east and north, and a height in metres.
func _row(p: Vector2, y: float) -> Array:
	var q := Crescent.map(Vector3(p.x,0.,p.y))
	return [snappedf(q.x,1e-4),snappedf(q.y,1e-4),snappedf(y,.01)]

class_name Bathymetry
extends RefCounted

var preset: String = "deep_ocean"
var base_depth: float = 1800.0
var layer_depth: float = SimTypes.LAYER_DEPTH
var islands: Array[Dictionary] = []
var seamounts: Array[Dictionary] = []


static func from_dict(d: Dictionary) -> Bathymetry:
	var b: Bathymetry = Bathymetry.new()
	b.preset = str(d.get("preset", "deep_ocean"))
	b.base_depth = float(d.get("base_depth", 1800.0))
	b.layer_depth = float(d.get("layer_depth", SimTypes.LAYER_DEPTH))
	var isl_var: Variant = d.get("islands", [])
	if isl_var is Array:
		for item_var: Variant in isl_var:
			if item_var is Dictionary:
				var isl: Dictionary = item_var
				b.islands.append({
					"x": float(isl.get("x", 0.0)),
					"y": float(isl.get("y", 0.0)),
					"r": maxf(float(isl.get("r", 1.0)), 0.2),
					"name_en": str(isl.get("name_en", "Island")),
					"name_fr": str(isl.get("name_fr", "Île")),
				})
	var sm_var: Variant = d.get("seamounts", [])
	if sm_var is Array:
		for item_var: Variant in sm_var:
			if item_var is Dictionary:
				var sm: Dictionary = item_var
				b.seamounts.append({
					"x": float(sm.get("x", 0.0)),
					"y": float(sm.get("y", 0.0)),
					"r": maxf(float(sm.get("r", 1.5)), 0.3),
					"peak_depth": clampf(float(sm.get("peak_depth", 280.0)), 40.0, 1600.0),
				})
	return b


func has_features() -> bool:
	return not islands.is_empty() or not seamounts.is_empty() or base_depth < 1750.0


func depth_at(pos: Vector2) -> float:
	var d: float = base_depth
	if has_features():
		d += sin(pos.x * 0.35 + pos.y * 0.22) * 55.0 + cos(pos.y * 0.41 - pos.x * 0.17) * 35.0
		d = clampf(d, 120.0, 2600.0)

	for sm: Dictionary in seamounts:
		var center: Vector2 = Vector2(float(sm["x"]), float(sm["y"]))
		var rad: float = float(sm["r"])
		var peak: float = float(sm["peak_depth"])
		var dist: float = pos.distance_to(center)
		if dist < rad * 2.2:
			var t: float = clampf(dist / (rad * 2.2), 0.0, 1.0)
			var smooth: float = t * t * (3.0 - 2.0 * t)
			d = minf(d, lerpf(peak, base_depth, smooth))

	for isl: Dictionary in islands:
		var center: Vector2 = Vector2(float(isl["x"]), float(isl["y"]))
		var rad: float = float(isl["r"])
		var dist: float = pos.distance_to(center)
		if dist <= rad:
			return 0.0
		var shelf: float = rad * 2.4
		if dist < shelf:
			var t: float = clampf((dist - rad) / (shelf - rad), 0.0, 1.0)
			var smooth: float = t * t * (3.0 - 2.0 * t)
			d = minf(d, lerpf(12.0, base_depth, smooth))

	return maxf(d, 0.0)


func is_land(pos: Vector2) -> bool:
	return depth_at(pos) <= 15.0


func line_of_sight_blocked(a: Vector2, b: Vector2, min_water_depth: float = 20.0) -> bool:
	if islands.is_empty():
		return false
	var dist: float = a.distance_to(b)
	if dist < 0.2:
		return false
	var steps: int = maxi(2, ceili(dist / 0.35))
	for i: int in range(1, steps):
		var t: float = float(i) / float(steps)
		var pt: Vector2 = a.lerp(b, t)
		if depth_at(pt) < min_water_depth:
			return true
	return false


func terrain_echoes(from_pos: Vector2, max_range: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for isl: Dictionary in islands:
		var center: Vector2 = Vector2(float(isl["x"]), float(isl["y"]))
		var rad: float = float(isl["r"])
		var d: float = maxf(from_pos.distance_to(center) - rad, 0.1)
		if d <= max_range:
			out.append({
				"bearing": SimTypes.bearing(from_pos, center),
				"range": d,
				"kind": "land",
				"name_en": str(isl.get("name_en", "Coast")),
				"name_fr": str(isl.get("name_fr", "Côte")),
			})
	for sm: Dictionary in seamounts:
		var center: Vector2 = Vector2(float(sm["x"]), float(sm["y"]))
		var peak: float = float(sm["peak_depth"])
		var d: float = from_pos.distance_to(center)
		if peak < 450.0 and d <= max_range:
			out.append({
				"bearing": SimTypes.bearing(from_pos, center),
				"range": d,
				"kind": "shoal",
				"depth": peak,
				"name_en": "Shoal (%.0f ft)" % peak,
				"name_fr": "Haut-fond (%.0f pi)" % peak,
			})
	return out

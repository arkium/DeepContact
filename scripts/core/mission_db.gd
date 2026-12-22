class_name MissionDB
extends RefCounted


class MissionDef:
	extends RefCounted
	var id: String = ""
	var title_en: String = ""
	var title_fr: String = ""
	var area_en: String = ""
	var area_fr: String = ""
	var orders_en: PackedStringArray = PackedStringArray()
	var orders_fr: PackedStringArray = PackedStringArray()
	var objective_en: String = ""
	var objective_fr: String = ""
	var goal_kind: SimTypes.Kind = SimTypes.Kind.FREIGHTER
	var goal_count: int = 1
	var vessels: Array[Dictionary] = []
	var radio_flashes: Array[Dictionary] = []
	var clock_hours: float = 10.0
	var sea_state: int = 1
	var fog: float = 0.0
	var recommended_faction: String = "US_688"
	var tags_en: PackedStringArray = PackedStringArray()
	var tags_fr: PackedStringArray = PackedStringArray()
	var bathymetry_data: Dictionary = {}

	func title(is_fr: bool) -> String:
		return title_fr if is_fr else title_en

	func area(is_fr: bool) -> String:
		return area_fr if is_fr else area_en

	func orders(is_fr: bool) -> PackedStringArray:
		return orders_fr if is_fr else orders_en

	func objective(is_fr: bool) -> String:
		return objective_fr if is_fr else objective_en


static var _cached: Array[MissionDef] = []


static func load_all() -> Array[MissionDef]:
	if not _cached.is_empty():
		return _cached
	var path: String = "res://data/missions.json"
	if not FileAccess.file_exists(path):
		push_error("MissionDB: missing " + path)
		return _cached
	var raw_text: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		push_error("MissionDB: invalid JSON root")
		return _cached
	var root: Dictionary = parsed
	var arr_var: Variant = root.get("missions", [])
	if not (arr_var is Array):
		return _cached
	var arr: Array = arr_var
	for item_var: Variant in arr:
		if not (item_var is Dictionary):
			continue
		var d: Dictionary = item_var
		var m: MissionDef = MissionDef.new()
		m.id = str(d.get("id", ""))
		m.title_en = str(d.get("title_en", ""))
		m.title_fr = str(d.get("title_fr", ""))
		m.area_en = str(d.get("area_en", ""))
		m.area_fr = str(d.get("area_fr", ""))
		m.objective_en = str(d.get("objective_en", ""))
		m.objective_fr = str(d.get("objective_fr", ""))
		m.goal_kind = SimTypes.kind_from_string(str(d.get("goal_kind", "Freighter")))
		m.goal_count = int(d.get("goal_count", 1))
		var oe: Variant = d.get("orders_en", [])
		if oe is Array:
			for line_var: Variant in oe:
				m.orders_en.append(str(line_var))
		var ofr: Variant = d.get("orders_fr", [])
		if ofr is Array:
			for line_var: Variant in ofr:
				m.orders_fr.append(str(line_var))
		var v_arr: Variant = d.get("vessels", [])
		if v_arr is Array:
			for v_var: Variant in v_arr:
				if v_var is Dictionary:
					m.vessels.append(v_var)
		var rf_arr: Variant = d.get("radio_flashes", [])
		if rf_arr is Array:
			for rf_var: Variant in rf_arr:
				if rf_var is Dictionary:
					m.radio_flashes.append(rf_var)
		var env_var: Variant = d.get("environment", {})
		if env_var is Dictionary:
			var env: Dictionary = env_var
			m.clock_hours = float(env.get("clock_hours", 10.0))
			m.sea_state = int(env.get("sea_state", 1))
			m.fog = clampf(float(env.get("fog", 0.0)), 0.0, 0.95)
			m.recommended_faction = str(env.get("recommended_faction", "US_688"))
			var te: Variant = env.get("tags_en", [])
			if te is Array:
				for t_var: Variant in te:
					m.tags_en.append(str(t_var))
			var tf: Variant = env.get("tags_fr", [])
			if tf is Array:
				for t_var: Variant in tf:
					m.tags_fr.append(str(t_var))
			var bathy_var: Variant = env.get("bathymetry", {})
			if bathy_var is Dictionary:
				m.bathymetry_data = bathy_var
		_cached.append(m)
	return _cached


static func get_mission(index: int) -> MissionDef:
	var all: Array[MissionDef] = load_all()
	if all.is_empty():
		return MissionDef.new()
	var idx: int = clampi(index, 0, all.size() - 1)
	return all[idx]


static func setup_world(world: SimWorld, mission_index: int) -> void:
	var m: MissionDef = get_mission(mission_index)
	world.clock_hours = m.clock_hours
	world.sea_state = m.sea_state
	world.fog = m.fog
	world.bathymetry = Bathymetry.from_dict(m.bathymetry_data)
	for vd: Dictionary in m.vessels:
		var kind: SimTypes.Kind = SimTypes.kind_from_string(str(vd.get("kind", "Freighter")))
		var x: float = float(vd.get("x", 0.0))
		var y: float = float(vd.get("y", 0.0))
		var heading: float = float(vd.get("heading", 0.0))
		var speed: float = float(vd.get("speed", 5.0))
		var depth: float = float(vd.get("depth", 0.0))
		var v: Vessel = Vessel.new(kind, x, y, heading, speed, depth, world.rng.randf_range(0.0, 20.0))
		if vd.has("cruise_speed"):
			v.cruise_speed = float(vd.get("cruise_speed", speed))
		if vd.has("leader_index"):
			v.leader = int(vd.get("leader_index", -1))
		if vd.has("offset") and vd.get("offset") is Array:
			var off: Array = vd.get("offset")
			if off.size() >= 2:
				v.offset = Vector2(float(off[0]), float(off[1]))
		if vd.has("waypoints") and vd.get("waypoints") is Array:
			var wps: Array = vd.get("waypoints")
			for wp_var: Variant in wps:
				if wp_var is Array and (wp_var as Array).size() >= 2:
					var wp_arr: Array = wp_var
					v.waypoints.append(Vector2(float(wp_arr[0]), float(wp_arr[1])))
		v.ai = SimTypes.AiState.TRANSIT
		world.vessels.append(v)

	for rfd: Dictionary in m.radio_flashes:
		var rm: SimTypes.RadioMessage = SimTypes.RadioMessage.new()
		rm.id = str(rfd.get("id", ""))
		rm.trigger = str(rfd.get("trigger", "time"))
		rm.trigger_time = float(rfd.get("time", 0.0))
		rm.title_en = str(rfd.get("title_en", ""))
		rm.title_fr = str(rfd.get("title_fr", ""))
		rm.body_en = str(rfd.get("body_en", ""))
		rm.body_fr = str(rfd.get("body_fr", ""))
		world.radio_messages.append(rm)

	world.say(
		"Radio: orders received - %s" % m.objective_en,
		"Radio : ordres reçus - %s" % m.objective_fr
	)
	world.say(
		"Conn: all stations manned and ready. Press H for help.",
		"Central : tous les postes sont armés. Appuyez sur H pour l'aide."
	)


static func objective_met(world: SimWorld) -> bool:
	var m: MissionDef = get_mission(world.mission)
	var count: int = 0
	for k: SimTypes.Kind in world.sunk:
		if k == m.goal_kind:
			count += 1
	return count >= m.goal_count


static func objective_progress(world: SimWorld, is_fr: bool) -> String:
	var m: MissionDef = get_mission(world.mission)
	var count: int = 0
	for k: SimTypes.Kind in world.sunk:
		if k == m.goal_kind:
			count += 1
	match m.goal_kind:
		SimTypes.Kind.FREIGHTER:
			return ("Cargos coulés : %d/%d" % [count, m.goal_count]) if is_fr else ("Merchants sunk: %d/%d" % [count, m.goal_count])
		SimTypes.Kind.FRIGATE:
			return ("Frégates coulées : %d/%d" % [count, m.goal_count]) if is_fr else ("Frigates sunk: %d/%d" % [count, m.goal_count])
		SimTypes.Kind.ALFA:
			return ("Alfa coulé : %d/%d" % [count, m.goal_count]) if is_fr else ("Alfa sunk: %d/%d" % [count, m.goal_count])
		SimTypes.Kind.KILO:
			return ("Kilo coulé : %d/%d" % [count, m.goal_count]) if is_fr else ("Kilo sunk: %d/%d" % [count, m.goal_count])
		SimTypes.Kind.AKULA:
			return ("Akula coulé : %d/%d" % [count, m.goal_count]) if is_fr else ("Akula sunk: %d/%d" % [count, m.goal_count])
		SimTypes.Kind.TYPHOON:
			return ("Typhoon coulé : %d/%d" % [count, m.goal_count]) if is_fr else ("Typhoon sunk: %d/%d" % [count, m.goal_count])
		_:
			return ("%d/%d" % [count, m.goal_count])

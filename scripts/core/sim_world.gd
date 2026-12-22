class_name SimWorld
extends RefCounted

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var vessels: Array[Vessel] = []
var weapons: Array[Weapon] = []
var contacts: Array[Contact] = []
var next_sierra: int = 1
var time: float = 0.0
var tubes: Array[SimTypes.TubeSlot] = []
var selected_tube: int = 0
var load_choice: SimTypes.WKind = SimTypes.WKind.MK48
var mk48_left: int = 14
var harpoon_left: int = 4
var decoys_left: int = 10
var target: int = -1
var periscope_up: bool = false
var scope_bearing: float = 0.0
var scope_zoom: bool = false
var log: Array[SimTypes.LogLine] = []
var mission: int = 0
var score: int = 0
var outcome: SimTypes.Outcome = SimTypes.Outcome.NONE
var ping_cd: float = 0.0
var explosions: Array[SimTypes.Explosion] = []
var waterfall: Array[PackedByteArray] = []
var waterfall_dirty: bool = true
var _waterfall_t: float = 0.0
var events: Array[SimTypes.Sfx] = []
var urgent: bool = false
var shots_fired: int = 0
var hits: int = 0
var sunk: Array[SimTypes.Kind] = []
var _next_weapon_id: int = 0
var _ping_log_t: float = -999.0
var radio_messages: Array[SimTypes.RadioMessage] = []
var voice_events: Array[Dictionary] = []
var new_log_categories: Array[SimTypes.LogCategory] = []
var player_kind: SimTypes.Kind = SimTypes.Kind.PLAYER_688
var bathymetry: Bathymetry = Bathymetry.new()
var clock_hours: float = 10.0
var sea_state: int = 1
var fog: float = 0.0
var esm_up: bool = false
var radar_up: bool = false
var _radar_sweep_t: float = 0.0
var esm_signals: Array[Dictionary] = []
var terrain_echoes: Array[Dictionary] = []
var neutrals_sunk: int = 0
var _ground_cd: float = 0.0
var _esm_alerted_vessels: Dictionary = {}


func _init(p_mission: int = 0, p_seed: int = -1, p_player_kind: SimTypes.Kind = SimTypes.Kind.PLAYER_688) -> void:
	if p_seed >= 0:
		rng.seed = p_seed
	else:
		rng.randomize()
	reset(p_mission, p_player_kind)


func reset(p_mission: int, p_player_kind: SimTypes.Kind = SimTypes.Kind.PLAYER_688) -> void:
	mission = p_mission
	player_kind = p_player_kind if SimTypes.is_player_kind(p_player_kind) else SimTypes.Kind.PLAYER_688
	vessels.clear()
	weapons.clear()
	contacts.clear()
	next_sierra = 1
	time = 0.0
	tubes = [
		SimTypes.TubeSlot.ready(SimTypes.WKind.MK48),
		SimTypes.TubeSlot.ready(SimTypes.WKind.MK48),
		SimTypes.TubeSlot.ready(SimTypes.WKind.MK48),
		SimTypes.TubeSlot.ready(SimTypes.WKind.HARPOON),
	]
	selected_tube = 0
	load_choice = SimTypes.WKind.MK48
	mk48_left = 14
	harpoon_left = 4
	decoys_left = 10
	target = -1
	periscope_up = false
	scope_bearing = 0.0
	scope_zoom = false
	esm_up = false
	radar_up = false
	_radar_sweep_t = 0.0
	esm_signals.clear()
	terrain_echoes.clear()
	neutrals_sunk = 0
	_ground_cd = 0.0
	_esm_alerted_vessels.clear()
	log.clear()
	score = 0
	outcome = SimTypes.Outcome.NONE
	ping_cd = 0.0
	explosions.clear()
	waterfall.clear()
	for _i: int in range(SimTypes.WATERFALL_ROWS):
		var row: PackedByteArray = PackedByteArray()
		row.resize(360)
		waterfall.append(row)
	waterfall_dirty = true
	_waterfall_t = 0.0
	events.clear()
	urgent = false
	shots_fired = 0
	hits = 0
	sunk.clear()
	_next_weapon_id = 0
	_ping_log_t = -999.0
	radio_messages.clear()
	voice_events.clear()
	new_log_categories.clear()
	bathymetry = Bathymetry.new()
	clock_hours = 10.0
	sea_state = 1
	fog = 0.0

	var p: Vessel = Vessel.new(player_kind, 0.0, 0.0, 0.0, 5.0, 150.0)
	p.cruise_speed = 5.0
	p.trail.append(p.pos)
	vessels.append(p)

	MissionDB.setup_world(self, mission)

	for _i: int in range(SimTypes.WATERFALL_ROWS):
		_waterfall_t = 1.0
		_update_waterfall(0.0)


func apply_campaign_loadout(camp: CampaignState) -> void:
	if camp == null:
		return
	vessels[0].hp = clampf(camp.hull_hp, 15.0, 100.0)
	mk48_left = maxi(camp.mk48_stock, 4)
	harpoon_left = maxi(camp.harpoon_stock, 0)
	decoys_left = maxi(camp.decoy_stock, 2)


func local_depth() -> float:
	return bathymetry.depth_at(vessels[0].pos)


func layer_depth() -> float:
	return bathymetry.layer_depth


func light_factor() -> float:
	var h: float = fposmod(clock_hours, 24.0)
	if h >= 7.0 and h <= 17.5:
		return 1.0
	if h >= 5.0 and h < 7.0:
		return lerpf(0.28, 1.0, (h - 5.0) / 2.0)
	if h > 17.5 and h <= 20.5:
		return lerpf(1.0, 0.28, (h - 17.5) / 3.0)
	return 0.28


func visual_range_nm(zoomed: bool) -> float:
	var base_r: float = 12.0 if zoomed else 6.0
	var light_k: float = 0.35 + 0.65 * light_factor()
	var fog_k: float = 1.0 - fog * 0.65
	var sea_k: float = 1.0 - float(maxi(sea_state - 1, 0)) * 0.05
	return maxf(base_r * light_k * fog_k * sea_k, 1.5)


func say(en: String, fr_str: String, voice_priority: int = -1, voice_role: String = "") -> void:
	var line: SimTypes.LogLine = SimTypes.LogLine.new(time, en, fr_str)
	log.append(line)
	if log.size() > 200:
		log.remove_at(0)
	new_log_categories.append(line.category)

	var prio: int = voice_priority
	if prio == -1:
		prio = _infer_voice_priority(en)
	if prio >= 0:
		var role: String = voice_role if not voice_role.is_empty() else _infer_voice_role(line.category, en)
		voice_events.append({
			"en": en,
			"fr": fr_str,
			"role": role,
			"priority": prio,
		})


func _infer_voice_priority(en: String) -> int:
	if (
		"TORPEDO IN THE WATER" in en
		or "WE'VE BEEN HIT" in en
		or "hull is groaning" in en
		or "hull gives way" in en
		or "All hands lost" in en
		or "mission accomplished" in en
		or "CEASE FIRE" in en
		or "AGROUND" in en
	):
		return 2
	if (
		"new contact" in en
		or "classified as" in en
		or "solution on" in en
		or en.begins_with("Periscope:")
		or en.begins_with("ESM:")
		or "radar contact" in en
		or "fired," in en
		or "loaded," in en
		or "wire to tube" in en
		or "was decoyed" in en
		or "chasing our noisemaker" in en
		or "shot down" in en
		or "active sonar from" in en
		or "Confirmed kill" in en
		or "still afloat" in en
		or "lost contact" in en
		or "regained" in en
		or "up periscope" in en
		or "periscope down" in en
		or "periscope lowered" in en
		or "[FLASH]" in en
	):
		return 1
	return -1


func _infer_voice_role(cat: SimTypes.LogCategory, en: String) -> String:
	if cat == SimTypes.LogCategory.ALERT or en.begins_with("Damage control:") or en.begins_with("DAMAGE CONTROL:"):
		return "damage"
	if cat == SimTypes.LogCategory.SONAR:
		return "sonar"
	if cat == SimTypes.LogCategory.WEAPONS:
		return "weapons"
	if cat == SimTypes.LogCategory.RADIO:
		return "radio"
	if en.begins_with("Periscope:"):
		return "scope"
	return "conn"


func player() -> Vessel:
	return vessels[0]


func contact_of(vessel_idx: int) -> int:
	for i: int in range(contacts.size()):
		if contacts[i].vessel == vessel_idx:
			return i
	return -1


func _ensure_contact(vessel_idx: int) -> int:
	var existing: int = contact_of(vessel_idx)
	if existing >= 0:
		return existing
	var v: Vessel = vessels[vessel_idx]
	var p: Vector2 = vessels[0].pos
	var brg: float = SimTypes.bearing(p, v.pos)
	var cname: String = "Sierra %d" % next_sierra
	next_sierra += 1

	var c: Contact = Contact.new()
	c.vessel = vessel_idx
	c.name = cname
	c.detected = true
	c.bearing = brg
	c.range_known = false
	c.classified = false
	c.track_time = 0.0
	c.last_seen = time
	c.est = v.pos
	c.est_course = v.heading
	c.est_speed = v.speed
	c.lost = false
	c.sunk = false
	contacts.append(c)

	say(
		"Sonar: new contact %s, bearing %03.0f" % [cname, brg],
		"Sonar : nouveau contact %s, relèvement %03.0f" % [cname, brg]
	)
	events.append(SimTypes.Sfx.CONTACT)
	urgent = true
	if target < 0:
		target = contacts.size() - 1
	return contacts.size() - 1


func _solve_contact(ci: int) -> void:
	var c: Contact = contacts[ci]
	var v: Vessel = vessels[c.vessel]
	c.range_known = true
	c.est = v.pos
	c.est_course = v.heading
	c.est_speed = v.speed
	c.last_seen = time
	c.lost = false


func ping() -> void:
	if ping_cd > 0.0 or outcome != SimTypes.Outcome.NONE:
		return
	ping_cd = SimTypes.PING_COOLDOWN
	events.append(SimTypes.Sfx.PING)
	var p: Vessel = vessels[0]
	var ldepth: float = layer_depth()
	var returns: int = 0
	for j: int in range(1, vessels.size()):
		var v: Vessel = vessels[j]
		if not v.alive or SimTypes.is_air(v.kind):
			continue
		var d: float = SimTypes.dist_nm(p.pos, v.pos)
		var cross: bool = p.below_layer(ldepth) != v.below_layer(ldepth)
		var prange: float = SimTypes.PING_RANGE_CROSS_LAYER if cross else SimTypes.PING_RANGE
		if d <= prange and not bathymetry.line_of_sight_blocked(p.pos, v.pos):
			var ci: int = _ensure_contact(j)
			_solve_contact(ci)
			returns += 1
		var spec: SimTypes.VesselSpec = SimTypes.vessel_spec(v.kind)
		if d <= SimTypes.PING_COUNTER_DETECT and spec.has_detect_threshold and not bathymetry.line_of_sight_blocked(p.pos, v.pos):
			v.has_known = true
			v.known = p.pos
			v.known_age = 0.0
			if v.ai == SimTypes.AiState.TRANSIT:
				v.ai = SimTypes.AiState.ALERTED

	terrain_echoes = bathymetry.terrain_echoes(p.pos, SimTypes.PING_RANGE)
	say(
		"Sonar: active ping, %d return(s), %d terrain echo(es). We've given away our position!" % [returns, terrain_echoes.size()],
		"Sonar : ping actif, %d écho(s), %d écho(s) relief. Nous avons révélé notre position !" % [returns, terrain_echoes.size()]
	)


func toggle_esm() -> void:
	if esm_up:
		esm_up = false
		say("Conn: ESM mast lowered", "Central : mât ESM rentré")
		events.append(SimTypes.Sfx.PERISCOPE)
	elif vessels[0].depth <= SimTypes.SCOPE_MAX_DEPTH:
		esm_up = true
		say("Conn: ESM mast raised", "Central : mât ESM hissé")
		events.append(SimTypes.Sfx.PERISCOPE)
	else:
		say(
			"Conn: too deep for ESM mast, come to %d ft" % int(SimTypes.PERISCOPE_DEPTH),
			"Central : trop profond pour le mât ESM, remontez à %d pieds" % int(SimTypes.PERISCOPE_DEPTH)
		)


func toggle_radar() -> void:
	if radar_up:
		radar_up = false
		say("Conn: radar mast lowered", "Central : mât radar rentré")
		events.append(SimTypes.Sfx.PERISCOPE)
	elif vessels[0].depth <= SimTypes.SCOPE_MAX_DEPTH:
		radar_up = true
		_radar_sweep_t = 0.4
		say("Conn: surface radar raised (WARNING: active emissions!)", "Central : radar de surface hissé (ATTENTION : émissions actives !)")
		events.append(SimTypes.Sfx.PERISCOPE)
	else:
		say(
			"Conn: too deep for radar mast, come to %d ft" % int(SimTypes.PERISCOPE_DEPTH),
			"Central : trop profond pour le radar, remontez à %d pieds" % int(SimTypes.PERISCOPE_DEPTH)
		)


func apply_stadimeter_range(measured_nm: float) -> bool:
	var p: Vessel = vessels[0]
	if not periscope_up or p.depth > SimTypes.SCOPE_MAX_DEPTH:
		return false
	var clamped_nm: float = clampf(measured_nm, 0.2, 20.0)
	var chosen_ci: int = -1
	if target >= 0 and target < contacts.size():
		var ct: Contact = contacts[target]
		var tv: Vessel = vessels[ct.vessel]
		if not ct.sunk and not SimTypes.is_sub(tv.kind):
			var brg_t: float = SimTypes.bearing(p.pos, tv.pos)
			if absf(SimTypes.angle_diff(scope_bearing, brg_t)) <= 18.0:
				chosen_ci = target
	if chosen_ci < 0:
		var best_ang: float = 18.0
		for j: int in range(1, vessels.size()):
			var v: Vessel = vessels[j]
			if not v.alive or SimTypes.is_sub(v.kind):
				continue
			var brg_v: float = SimTypes.bearing(p.pos, v.pos)
			var diff: float = absf(SimTypes.angle_diff(scope_bearing, brg_v))
			if diff <= best_ang and SimTypes.dist_nm(p.pos, v.pos) <= visual_range_nm(true) * 1.3:
				best_ang = diff
				chosen_ci = _ensure_contact(j)
	if chosen_ci < 0:
		return false
	var c: Contact = contacts[chosen_ci]
	var rad_b: float = deg_to_rad(c.bearing)
	c.classified = true
	c.range_known = true
	c.est = p.pos + Vector2(sin(rad_b) * clamped_nm, cos(rad_b) * clamped_nm)
	c.last_seen = time
	c.lost = false
	target = chosen_ci
	say(
		"Periscope: stadimeter range on %s = %.1f nm" % [c.name, clamped_nm],
		"Périscope : distance stadimétrique sur %s = %.1f MN" % [c.name, clamped_nm]
	)
	return true


func fire() -> bool:
	if outcome != SimTypes.Outcome.NONE:
		return false
	var t: int = selected_tube
	var slot: SimTypes.TubeSlot = tubes[t]
	if slot.state != SimTypes.TubeState.READY:
		say(
			"Weapons: tube %d is not ready" % (t + 1),
			"Armes : le tube %d n'est pas paré" % (t + 1)
		)
		return false

	var kind: SimTypes.WKind = slot.kind
	var target_vessel: int = -1
	if target >= 0 and target < contacts.size():
		var c_sel: Contact = contacts[target]
		if not c_sel.sunk:
			target_vessel = c_sel.vessel

	if target_vessel >= 0 and SimTypes.is_air(vessels[target_vessel].kind):
		say(
			"Weapons: cannot engage airborne target %s" % contacts[target].name,
			"Armes : impossible d'engager la cible aérienne %s" % contacts[target].name
		)
		return false

	if kind == SimTypes.WKind.HARPOON:
		if target_vessel < 0 or SimTypes.is_sub(vessels[target_vessel].kind):
			say(
				"Weapons: Harpoon needs a surface target selected",
				"Armes : le Harpoon exige une cible de surface"
			)
			return false

	var p: Vessel = vessels[0]
	var hdg: float = p.heading
	if target >= 0 and target < contacts.size() and target_vessel >= 0:
		var c: Contact = contacts[target]
		if c.range_known:
			var d: float = SimTypes.dist_nm(p.pos, c.est)
			var tt: float = d / (SimTypes.weapon_speed(kind) * SimTypes.NM_PER_KN_S)
			var r: float = deg_to_rad(c.est_course)
			var lead: Vector2 = Vector2(
				c.est.x + sin(r) * c.est_speed * SimTypes.NM_PER_KN_S * tt,
				c.est.y + cos(r) * c.est_speed * SimTypes.NM_PER_KN_S * tt
			)
			hdg = SimTypes.bearing(p.pos, lead)
		else:
			hdg = c.bearing

	var wp: Weapon = Weapon.new()
	wp.kind = kind
	wp.player_side = true
	wp.pos = p.pos
	wp.heading = hdg
	wp.target = target_vessel
	wp.wire = (kind == SimTypes.WKind.MK48)
	wp.alive = true
	wp.warned = true
	wp.tube = t
	_add_weapon(wp)

	tubes[t] = SimTypes.TubeSlot.new()
	shots_fired += 1

	for j: int in range(1, vessels.size()):
		var v: Vessel = vessels[j]
		if v.alive and SimTypes.vessel_spec(v.kind).has_detect_threshold and SimTypes.dist_nm(v.pos, p.pos) < SimTypes.LAUNCH_TRANSIENT_RANGE:
			v.has_known = true
			v.known = Vector2(p.pos.x + rng.randf_range(-1.0, 1.0), p.pos.y + rng.randf_range(-1.0, 1.0))
			v.known_age = 0.0
			if v.ai == SimTypes.AiState.TRANSIT:
				v.ai = SimTypes.AiState.ALERTED

	events.append(SimTypes.Sfx.MISSILE_LAUNCH if kind == SimTypes.WKind.HARPOON else SimTypes.Sfx.LAUNCH)
	var en_t: String = contacts[target].name if (target >= 0 and target < contacts.size()) else "no target"
	var fr_t: String = contacts[target].name if (target >= 0 and target < contacts.size()) else "sans cible"
	say(
		"Weapons: tube %d fired, %s running, course %03.0f (%s)" % [t + 1, SimTypes.weapon_name_en(kind), hdg, en_t],
		"Armes : tube %d feu, %s lancée, cap %03.0f (%s)" % [t + 1, SimTypes.weapon_name_fr(kind), hdg, fr_t]
	)
	return true


func load_tube() -> void:
	var t: int = selected_tube
	var slot: SimTypes.TubeSlot = tubes[t]
	if slot.state != SimTypes.TubeState.EMPTY:
		say(
			"Weapons: tube %d is not empty" % (t + 1),
			"Armes : le tube %d n'est pas vide" % (t + 1)
		)
		return
	var k: SimTypes.WKind = load_choice
	if k == SimTypes.WKind.MK48:
		if mk48_left == 0:
			say("Weapons: no Mk48 torpedo left", "Armes : plus de torpille Mk48 en réserve")
			return
		mk48_left -= 1
	else:
		if harpoon_left == 0:
			say("Weapons: no Harpoon missile left", "Armes : plus de missile Harpoon en réserve")
			return
		harpoon_left -= 1

	slot.state = SimTypes.TubeState.LOADING
	slot.kind = k
	slot.time_left = SimTypes.LOAD_TIME
	say(
		"Weapons: loading tube %d with %s" % [t + 1, SimTypes.weapon_name_en(k)],
		"Armes : chargement du tube %d (%s)" % [t + 1, SimTypes.weapon_name_fr(k)]
	)
	events.append(SimTypes.Sfx.LOAD)


func launch_decoy() -> void:
	if decoys_left == 0 or outcome != SimTypes.Outcome.NONE:
		say("Weapons: no noisemakers left", "Armes : plus de leurres")
		return
	decoys_left -= 1
	var p: Vessel = vessels[0]
	var wp: Weapon = Weapon.new()
	wp.kind = SimTypes.WKind.DECOY
	wp.player_side = true
	wp.pos = p.pos
	wp.life = SimTypes.DECOY_LIFE
	wp.warned = true
	wp.tube = 9
	_add_weapon(wp)
	say(
		"Countermeasures: noisemaker launched (%d left)" % decoys_left,
		"Contre-mesures : leurre lancé (%d restants)" % decoys_left
	)
	events.append(SimTypes.Sfx.DECOY)


func toggle_periscope() -> void:
	if periscope_up:
		periscope_up = false
		say("Conn: periscope down", "Central : périscope rentré")
		events.append(SimTypes.Sfx.PERISCOPE)
	elif vessels[0].depth <= SimTypes.SCOPE_MAX_DEPTH:
		periscope_up = true
		scope_bearing = vessels[0].heading
		say("Conn: up periscope", "Central : hissez le périscope")
		events.append(SimTypes.Sfx.PERISCOPE)
	else:
		say(
			"Conn: too deep for the periscope, come to %d ft" % int(SimTypes.PERISCOPE_DEPTH),
			"Central : trop profond pour le périscope, remontez à %d pieds" % int(SimTypes.PERISCOPE_DEPTH)
		)


func cycle_target(dir: int) -> void:
	var live: Array[int] = []
	for i: int in range(contacts.size()):
		if not contacts[i].sunk:
			live.append(i)
	if live.is_empty():
		target = -1
		return
	var cur: int = live.find(target)
	var n: int = live.size()
	var next_idx: int = 0
	if cur >= 0:
		next_idx = posmod(cur + dir, n)
	target = live[next_idx]


func update(dt: float) -> void:
	var kept_explosions: Array[SimTypes.Explosion] = []
	for e: SimTypes.Explosion in explosions:
		e.t += dt
		if e.t < 30.0:
			kept_explosions.append(e)
	explosions = kept_explosions

	if outcome != SimTypes.Outcome.NONE:
		return

	time += dt
	clock_hours = fposmod(clock_hours + dt / 3600.0, 24.0)
	ping_cd = maxf(ping_cd - dt, 0.0)
	_move_vessels(dt)
	_player_limits(dt)
	_enemy_sensors(dt)
	_enemy_ai(dt)
	_update_weapons(dt)
	_player_sensors(dt)
	_update_tubes(dt)
	_update_trails(dt)
	_update_radio_flashes()
	_update_waterfall(dt)
	_check_outcome()


func _update_trails(dt: float) -> void:
	var p: Vessel = vessels[0]
	p.trail_timer += dt
	if p.trail_timer >= 15.0:
		p.trail_timer = 0.0
		if p.trail.is_empty() or p.trail[p.trail.size() - 1].distance_to(p.pos) > 0.01:
			p.trail.append(p.pos)
			if p.trail.size() > 60:
				p.trail.remove_at(0)
	for c: Contact in contacts:
		if not c.range_known or c.sunk:
			continue
		c.trail_timer += dt
		if c.trail_timer >= 15.0:
			c.trail_timer = 0.0
			if c.trail.is_empty() or c.trail[c.trail.size() - 1].distance_to(c.est) > 0.01:
				c.trail.append(c.est)
				if c.trail.size() > 45:
					c.trail.remove_at(0)


func _update_radio_flashes() -> void:
	if radio_messages.is_empty():
		return
	var m: MissionDB.MissionDef = MissionDB.get_mission(mission)
	var goal_sunk: int = 0
	for k: SimTypes.Kind in sunk:
		if k == m.goal_kind:
			goal_sunk += 1
	var scope_ok: bool = periscope_up and vessels[0].depth <= SimTypes.SCOPE_MAX_DEPTH
	for rm: SimTypes.RadioMessage in radio_messages:
		if rm.delivered:
			continue
		var trigger_now: bool = false
		match rm.trigger:
			"time":
				trigger_now = time >= rm.trigger_time
			"periscope":
				trigger_now = scope_ok
			"half_goal":
				trigger_now = goal_sunk >= 1 and outcome == SimTypes.Outcome.NONE
		if trigger_now:
			rm.delivered = true
			rm.delivered_time = time
			events.append(SimTypes.Sfx.RADIO_MORSE)
			say(
				"Radio: [FLASH] %s - %s" % [rm.title_en, rm.body_en],
				"Radio : [FLASH] %s - %s" % [rm.title_fr, rm.body_fr],
				1,
				"radio"
			)


func _move_vessels(dt: float) -> void:
	for idx: int in range(vessels.size()):
		var v: Vessel = vessels[idx]
		if not v.alive:
			v.sink_t += dt
			v.speed = SimTypes.approach(v.speed, 0.0, 1.0, dt)
			continue
		var s: SimTypes.VesselSpec = SimTypes.vessel_spec(v.kind)
		var target_spd: float = 0.0 if (SimTypes.is_air(v.kind) and v.dipping) else clampf(v.ord_speed, 0.0, s.max_speed)
		v.speed = SimTypes.approach(v.speed, target_spd, s.accel, dt)
		var rate: float = clampf(v.speed * 0.15, 0.3, s.turn_rate) if not SimTypes.is_air(v.kind) else s.turn_rate
		if idx > 0 and not SimTypes.is_air(v.kind) and bathymetry.has_features():
			var ahead_r: float = deg_to_rad(v.heading)
			var ahead_pt: Vector2 = v.pos + Vector2(sin(ahead_r), cos(ahead_r)) * 0.75
			var min_d: float = 90.0 if SimTypes.is_sub(v.kind) else 30.0
			if bathymetry.depth_at(ahead_pt) < min_d:
				v.ord_heading = SimTypes.wrap360(v.heading + 75.0)
		v.heading = SimTypes.step_heading(v.heading, v.ord_heading, rate, dt)
		if SimTypes.is_sub(v.kind):
			var drate: float = 3.0 + 0.1 * v.speed
			var max_d: float = SimTypes.BOTTOM_DEPTH - 30.0
			if idx == 0:
				var bot: float = bathymetry.depth_at(v.pos)
				max_d = clampf(bot - 12.0, 20.0, SimTypes.player_crush_depth(player_kind))
			elif bathymetry.has_features():
				max_d = maxf(bathymetry.depth_at(v.pos) - 40.0, 120.0)
			v.depth = SimTypes.approach(v.depth, clampf(v.ord_depth, 0.0, max_d), drate, dt)
		var r: float = deg_to_rad(v.heading)
		v.pos.x += sin(r) * v.speed * SimTypes.NM_PER_KN_S * dt
		v.pos.y += cos(r) * v.speed * SimTypes.NM_PER_KN_S * dt


func _player_limits(dt: float) -> void:
	var p: Vessel = vessels[0]
	var depth: float = p.depth
	var test_d: float = SimTypes.player_test_depth(player_kind)
	var crush_d: float = SimTypes.player_crush_depth(player_kind)
	var local_bot: float = bathymetry.depth_at(p.pos)
	_ground_cd = maxf(_ground_cd - dt, 0.0)

	if depth > SimTypes.CREAK_DEPTH:
		var per_s: float = (depth - SimTypes.CREAK_DEPTH) / maxf(test_d - SimTypes.CREAK_DEPTH, 100.0) * 0.08 + (0.3 if depth > test_d else 0.0)
		if rng.randf() < per_s * dt:
			events.append(SimTypes.Sfx.CREAK)
	if depth > SimTypes.SCOPE_MAX_DEPTH + 5.0:
		if periscope_up:
			periscope_up = false
			say("Conn: periscope lowered, we're too deep", "Central : périscope rentré, nous sommes trop profond")
		if esm_up:
			esm_up = false
			say("Conn: ESM mast lowered, we're too deep", "Central : mât ESM rentré, nous sommes trop profond")
		if radar_up:
			radar_up = false
			say("Conn: radar mast lowered, we're too deep", "Central : mât radar rentré, nous sommes trop profond")

	if bathymetry.has_features() and (local_bot < 45.0 or (depth >= local_bot - 16.0 and p.speed > 4.0)):
		if _ground_cd <= 0.0:
			_ground_cd = 6.0
			p.hp -= 12.0
			p.speed = minf(p.speed, 3.0)
			p.ord_speed = minf(p.ord_speed, 3.0)
			p.ord_depth = minf(p.ord_depth, maxf(local_bot - 45.0, 60.0))
			events.append(SimTypes.Sfx.CREAK)
			say(
				"DAMAGE CONTROL: AGROUND ON SHOAL! Depth %.0f ft, bottom %.0f ft!" % [depth, local_bot],
				"SÉCURITÉ : TALONNAGE SUR HAUT-FOND ! Imm. %.0f pi, fond %.0f pi !" % [depth, local_bot]
			)
			urgent = true

	if depth > test_d:
		var before: float = p.hp
		p.hp -= dt * (1.0 + (depth - test_d) / 50.0)
		if floorf(before / 10.0) != floorf(p.hp / 10.0):
			var hp_show: float = maxf(p.hp, 0.0)
			say(
				"Damage control: hull is groaning! Integrity %.0f%%" % hp_show,
				"Sécurité : la coque gémit ! Intégrité %.0f %%" % hp_show
			)
			urgent = true
	if depth >= crush_d or p.hp <= 0.0:
		p.hp = 0.0
		p.alive = false
		say("The hull gives way...", "La coque cède...")


func _enemy_sensors(dt: float) -> void:
	var p: Vessel = vessels[0]
	var ldepth: float = layer_depth()
	var pnoise: float = p.noise(periscope_up or esm_up or radar_up)
	var mast_up: bool = (periscope_up or esm_up or radar_up) and p.depth <= SimTypes.SCOPE_MAX_DEPTH
	var pings_heard: Array[int] = []
	var buoy_detect: bool = false
	var buoy_pos: Vector2 = Vector2.ZERO

	for w: Weapon in weapons:
		if w.alive and w.kind == SimTypes.WKind.SONOBUOY and not w.player_side:
			w.ping_cd -= dt
			if w.ping_cd <= 0.0:
				w.ping_cd = 5.0
				var db: float = SimTypes.dist_nm(p.pos, w.pos)
				if db < SimTypes.SONOBUOY_RANGE:
					var bcross: bool = p.below_layer(ldepth)
					if SimTypes.passive_signal(pnoise, db, bcross) > 22.0:
						buoy_detect = true
						buoy_pos = p.pos

	for j: int in range(1, vessels.size()):
		var v: Vessel = vessels[j]
		if not v.alive:
			continue
		v.known_age += dt
		var spec: SimTypes.VesselSpec = SimTypes.vessel_spec(v.kind)
		if not spec.has_detect_threshold:
			continue
		var d: float = SimTypes.dist_nm(p.pos, v.pos)
		var cross: bool = p.below_layer(ldepth) != v.below_layer(ldepth)
		var blocked: bool = (not SimTypes.is_air(v.kind)) and bathymetry.line_of_sight_blocked(p.pos, v.pos)
		var detect: bool = false
		if not blocked and not SimTypes.is_air(v.kind):
			detect = SimTypes.passive_signal(pnoise, d, cross) > spec.detect_threshold
		if v.kind == SimTypes.Kind.FRIGATE and mast_up and d < 4.0 and not blocked:
			detect = true
		if SimTypes.is_air(v.kind) and mast_up and d < 6.0:
			detect = true
		if v.kind == SimTypes.Kind.FRIGATE and v.ai != SimTypes.AiState.TRANSIT:
			v.ping_timer -= dt
			if v.ping_timer <= 0.0:
				v.ping_timer = 20.0
				var prange: float = 3.5 if cross else 7.0
				if d < prange and not blocked:
					detect = true
				if d < 20.0 and not blocked:
					pings_heard.append(j)
		if SimTypes.is_air(v.kind) and v.dipping:
			v.ping_timer -= dt
			if v.ping_timer <= 0.0:
				v.ping_timer = 15.0
				var hrange: float = 3.0 if p.below_layer(ldepth) else 5.0
				if d < hrange:
					detect = true
				if d < 18.0:
					pings_heard.append(j)
		if buoy_detect and d < 18.0 and (SimTypes.is_air(v.kind) or v.kind == SimTypes.Kind.FRIGATE or SimTypes.is_sub(v.kind)):
			detect = true
		if detect:
			var err: float = minf(d * 0.05, 0.5)
			var src_pos: Vector2 = buoy_pos if buoy_detect and d < 18.0 else p.pos
			v.has_known = true
			v.known = Vector2(src_pos.x + rng.randf_range(-err, err), src_pos.y + rng.randf_range(-err, err))
			v.known_age = 0.0
			if v.ai == SimTypes.AiState.TRANSIT:
				v.ai = SimTypes.AiState.ALERTED

	for j: int in pings_heard:
		var ci: int = _ensure_contact(j)
		contacts[ci].detected = true
		contacts[ci].last_seen = time
		var b: float = SimTypes.bearing(vessels[0].pos, vessels[j].pos)
		contacts[ci].bearing = b
		events.append(SimTypes.Sfx.HELO_DIP if SimTypes.is_air(vessels[j].kind) else SimTypes.Sfx.ENEMY_PING)
		if time - _ping_log_t > 120.0:
			_ping_log_t = time
			var cname: String = contacts[ci].name
			if SimTypes.is_air(vessels[j].kind):
				say(
					"Sonar: dipping sonar from ASW helicopter %s, bearing %03.0f!" % [cname, b],
					"Sonar : sonar trempant d'hélicoptère %s, relèvement %03.0f !" % [cname, b]
				)
			else:
				say(
					"Sonar: active sonar from %s, bearing %03.0f. They're searching for us." % [cname, b],
					"Sonar : sonar actif de %s, relèvement %03.0f. Ils nous cherchent." % [cname, b]
				)


func _enemy_ai(dt: float) -> void:
	var ppos: Vector2 = vessels[0].pos
	var ldepth: float = layer_depth()
	var threats: Array[Array] = []
	for j: int in range(1, vessels.size()):
		var v: Vessel = vessels[j]
		if SimTypes.is_air(v.kind):
			continue
		for w: Weapon in weapons:
			if w.alive and w.player_side and w.kind != SimTypes.WKind.DECOY and w.kind != SimTypes.WKind.SONOBUOY and SimTypes.dist_nm(w.pos, v.pos) < 3.0:
				threats.append([j, w.heading])
				break

	var new_decoys: Array[Vector2] = []
	var new_buoys: Array[Vector2] = []
	var enemy_shots: Array[Array] = []

	for th_pair: Array in threats:
		var j: int = int(th_pair[0])
		var th: float = float(th_pair[1])
		var v: Vessel = vessels[j]
		if not v.alive or v.ai == SimTypes.AiState.EVADING:
			continue
		v.ai = SimTypes.AiState.EVADING
		v.evade_timer = 90.0
		v.ord_heading = th + rng.randf_range(-20.0, 20.0)
		v.ord_speed = SimTypes.vessel_spec(v.kind).max_speed
		if SimTypes.is_sub(v.kind):
			v.ord_depth = 150.0 if v.below_layer(ldepth) else 650.0
			if v.decoys > 0:
				v.decoys -= 1
				new_decoys.append(v.pos)
			v.has_known = true
			v.known = Vector2(ppos.x + rng.randf_range(-1.0, 1.0), ppos.y + rng.randf_range(-1.0, 1.0))
			v.known_age = 0.0

	for j: int in range(1, vessels.size()):
		var v: Vessel = vessels[j]
		if not v.alive:
			continue
		var fresh: bool = v.known_age < 30.0
		match v.kind:
			SimTypes.Kind.FREIGHTER, SimTypes.Kind.NEUTRAL:
				if v.ai == SimTypes.AiState.TRANSIT or v.neutral:
					v.ord_heading = v.base_course
					v.ord_speed = v.cruise_speed
				else:
					v.ord_speed = SimTypes.vessel_spec(v.kind).max_speed
					v.zig_timer -= dt
					if v.zig_timer <= 0.0:
						v.zig_timer = 45.0
						v.ord_heading = SimTypes.wrap360(v.base_course + rng.randf_range(-45.0, 45.0))
			SimTypes.Kind.FRIGATE:
				match v.ai:
					SimTypes.AiState.TRANSIT:
						if v.leader >= 0 and v.leader < vessels.size() and vessels[v.leader].alive:
							var ldr: Vessel = vessels[v.leader]
							var r: float = deg_to_rad(ldr.heading)
							var tx: float = ldr.pos.x + v.offset.x * cos(r) + v.offset.y * sin(r)
							var ty: float = ldr.pos.y - v.offset.x * sin(r) + v.offset.y * cos(r)
							var target_pt: Vector2 = Vector2(tx, ty)
							var d: float = SimTypes.dist_nm(v.pos, target_pt)
							v.ord_heading = SimTypes.bearing(v.pos, target_pt)
							v.ord_speed = clampf(ldr.speed + d * 10.0, 4.0, 24.0)
							if d < 0.1:
								v.ord_heading = ldr.heading
						else:
							_patrol(v)
					SimTypes.AiState.EVADING:
						v.evade_timer -= dt
						if v.evade_timer <= 0.0:
							v.ai = SimTypes.AiState.ALERTED
					_:
						if not v.has_known:
							v.ai = SimTypes.AiState.TRANSIT
							continue
						var dk: float = SimTypes.dist_nm(v.pos, v.known)
						var dp: float = SimTypes.dist_nm(v.pos, ppos)
						if fresh and dk < 5.0:
							v.ai = SimTypes.AiState.HUNTING
							v.ord_heading = SimTypes.bearing(v.pos, v.known)
							v.ord_speed = 15.0
							v.fire_cd -= dt
							if v.fire_cd <= 0.0 and v.torps > 0 and dp < 6.0:
								v.fire_cd = 120.0
								v.torps -= 1
								enemy_shots.append([j, SimTypes.bearing(v.pos, v.known)])
						else:
							v.ai = SimTypes.AiState.ALERTED
							v.fire_cd = minf(v.fire_cd, 40.0)
							if dk > 1.0:
								v.ord_heading = SimTypes.bearing(v.pos, v.known)
								v.ord_speed = 24.0
							else:
								v.ord_speed = 12.0
								v.search_timer -= dt
								if v.search_timer <= 0.0:
									v.search_timer = 15.0
									v.ord_heading = SimTypes.wrap360(v.heading + 40.0)
							if v.known_age > 600.0:
								v.ai = SimTypes.AiState.TRANSIT
								v.has_known = false
			SimTypes.Kind.ALFA, SimTypes.Kind.KILO, SimTypes.Kind.AKULA, SimTypes.Kind.TYPHOON:
				var patrol_depth: float = 500.0
				var sprint_spd: float = 28.0
				var stalk_spd: float = 8.0
				if v.kind == SimTypes.Kind.KILO:
					patrol_depth = 300.0
					sprint_spd = 16.0
					stalk_spd = 6.0
				elif v.kind == SimTypes.Kind.AKULA:
					patrol_depth = 550.0
					sprint_spd = 26.0
					stalk_spd = 9.0
				elif v.kind == SimTypes.Kind.TYPHOON:
					patrol_depth = 600.0
					sprint_spd = 22.0
					stalk_spd = 14.0
				match v.ai:
					SimTypes.AiState.TRANSIT:
						_patrol(v)
						v.ord_depth = patrol_depth
					SimTypes.AiState.EVADING:
						v.evade_timer -= dt
						if v.evade_timer <= 0.0:
							v.ai = SimTypes.AiState.ALERTED
					_:
						if not v.has_known:
							v.ai = SimTypes.AiState.TRANSIT
							continue
						var dk: float = SimTypes.dist_nm(v.pos, v.known)
						var dp: float = SimTypes.dist_nm(v.pos, ppos)
						if v.kind == SimTypes.Kind.TYPHOON:
							# Typhoon tries to open range while firing defensively if close
							v.ai = SimTypes.AiState.ALERTED
							v.ord_heading = SimTypes.wrap360(SimTypes.bearing(v.known, v.pos))
							v.ord_speed = sprint_spd
							v.ord_depth = 650.0
							v.fire_cd -= dt
							if fresh and v.fire_cd <= 0.0 and v.torps > 0 and dp < 5.0:
								v.fire_cd = 110.0
								v.torps -= 1
								enemy_shots.append([j, SimTypes.bearing(v.pos, v.known)])
						else:
							v.ord_heading = SimTypes.bearing(v.pos, v.known)
							if dk > 5.0:
								v.ai = SimTypes.AiState.ALERTED
								v.ord_speed = sprint_spd
							elif v.known_age > 60.0 and dk < 1.5:
								v.ai = SimTypes.AiState.ALERTED
								v.ord_speed = 6.0
								v.search_timer -= dt
								if v.search_timer <= 0.0:
									v.search_timer = 20.0
									v.ord_heading = SimTypes.wrap360(v.heading + 50.0)
							else:
								v.ai = SimTypes.AiState.HUNTING
								v.ord_speed = stalk_spd
								v.fire_cd -= dt
								var max_shoot: float = 8.0 if v.kind == SimTypes.Kind.AKULA else 7.0
								if v.known_age < 60.0 and v.fire_cd <= 0.0 and v.torps > 0 and dp < max_shoot:
									v.fire_cd = 90.0
									v.torps -= 1
									enemy_shots.append([j, SimTypes.bearing(v.pos, v.known)])
						if v.known_age > 400.0:
							v.ai = SimTypes.AiState.TRANSIT
							v.has_known = false
			SimTypes.Kind.HELICOPTER:
				v.hover_timer -= dt
				if v.dipping:
					if v.hover_timer <= 0.0:
						v.dipping = false
						v.hover_timer = 24.0
				else:
					if v.hover_timer <= 0.0:
						v.dipping = true
						v.hover_timer = 14.0
						if v.has_known and v.sonobuoys > 0 and SimTypes.dist_nm(v.pos, v.known) < 5.5:
							v.sonobuoys -= 1
							new_buoys.append(v.pos)
					elif v.has_known:
						var dk_h: float = SimTypes.dist_nm(v.pos, v.known)
						var dp_h: float = SimTypes.dist_nm(v.pos, ppos)
						v.ord_heading = SimTypes.bearing(v.pos, v.known)
						v.ord_speed = 90.0 if dk_h > 1.5 else 40.0
						v.fire_cd -= dt
						if fresh and v.fire_cd <= 0.0 and v.torps > 0 and dp_h < 3.5:
							v.fire_cd = 95.0
							v.torps -= 1
							enemy_shots.append([j, SimTypes.bearing(v.pos, v.known)])
					else:
						_patrol(v)
				if v.has_known and v.known_age > 300.0:
					v.has_known = false
					v.ai = SimTypes.AiState.TRANSIT
			SimTypes.Kind.PLAYER_688, SimTypes.Kind.PLAYER_ALFA:
				pass

	for dpos: Vector2 in new_decoys:
		var dw: Weapon = Weapon.new()
		dw.kind = SimTypes.WKind.DECOY
		dw.player_side = false
		dw.pos = dpos
		dw.life = SimTypes.DECOY_LIFE
		dw.warned = true
		_add_weapon(dw)

	for bpos: Vector2 in new_buoys:
		var bw: Weapon = Weapon.new()
		bw.kind = SimTypes.WKind.SONOBUOY
		bw.player_side = false
		bw.pos = bpos
		bw.life = SimTypes.SONOBUOY_LIFE
		bw.warned = true
		_add_weapon(bw)

	for shot: Array in enemy_shots:
		var j: int = int(shot[0])
		var h: float = float(shot[1])
		var v: Vessel = vessels[j]
		var ew: Weapon = Weapon.new()
		ew.kind = SimTypes.WKind.ENEMY_TORP
		ew.player_side = false
		ew.pos = v.pos
		ew.heading = h
		ew.target = 0
		_add_weapon(ew)


func _update_weapons(dt: float) -> void:
	var player_speed: float = vessels[0].speed
	var n: int = weapons.size()
	var hit_pairs: Array[Vector2i] = []
	var msgs: Array[PackedStringArray] = []

	for i: int in range(n):
		var w: Weapon = weapons[i]
		if not w.alive:
			continue
		if w.kind == SimTypes.WKind.DECOY or w.kind == SimTypes.WKind.SONOBUOY:
			w.life -= dt
			if w.life <= 0.0:
				w.alive = false
			continue

		var seeker_cfg: Vector4 = SimTypes.weapon_seeker(w.kind)
		var enable_run: float = seeker_cfg.x
		var srange: float = seeker_cfg.y
		var cone: float = seeker_cfg.z
		var turn_rate: float = seeker_cfg.w

		var homing_type: SimTypes.HomingType = w.homing_type
		var homing_id: int = w.homing_id
		if homing_type == SimTypes.HomingType.VESSEL:
			var tv: Vessel = vessels[homing_id]
			if not tv.alive or SimTypes.dist_nm(w.pos, tv.pos) > srange * 1.3:
				homing_type = SimTypes.HomingType.NONE
				homing_id = -1
		elif homing_type == SimTypes.HomingType.DECOY:
			if not _has_decoy(homing_id):
				homing_type = SimTypes.HomingType.NONE
				homing_id = -1

		var seeker_on: bool = w.run >= enable_run
		if seeker_on and homing_type == SimTypes.HomingType.NONE:
			var best_dist: float = INF
			var best_type: SimTypes.HomingType = SimTypes.HomingType.NONE
			var best_id: int = -1
			for vid: int in range(vessels.size()):
				var v: Vessel = vessels[vid]
				var valid: bool = v.alive and not SimTypes.is_air(v.kind) and (vid != 0 if w.player_side else vid == 0) and not (w.kind == SimTypes.WKind.HARPOON and SimTypes.is_sub(v.kind))
				if not valid:
					continue
				var d: float = SimTypes.dist_nm(w.pos, v.pos)
				var off: float = absf(SimTypes.angle_diff(w.heading, SimTypes.bearing(w.pos, v.pos)))
				if d < srange and off < cone and d < best_dist:
					best_dist = d
					best_type = SimTypes.HomingType.VESSEL
					best_id = vid

			if w.kind != SimTypes.WKind.HARPOON:
				for dw: Weapon in weapons:
					if not (dw.alive and dw.kind == SimTypes.WKind.DECOY and dw.player_side != w.player_side):
						continue
					var d: float = SimTypes.dist_nm(w.pos, dw.pos)
					var off: float = absf(SimTypes.angle_diff(w.heading, SimTypes.bearing(w.pos, dw.pos)))
					var eff: float = d * 0.6
					if d < srange and off < cone and eff < best_dist:
						best_dist = eff
						best_type = SimTypes.HomingType.DECOY
						best_id = dw.id

			homing_type = best_type
			homing_id = best_id

		var wire: bool = w.wire
		if wire and (player_speed > SimTypes.WIRE_BREAK_SPEED or w.run > SimTypes.WIRE_LENGTH or not vessels[0].alive):
			wire = false
			msgs.append(PackedStringArray([
				"Weapons: wire to tube %d torpedo has parted" % (w.tube + 1),
				"Armes : le fil de la torpille du tube %d est rompu" % (w.tube + 1),
			]))

		var has_desired: bool = false
		var desired: float = 0.0
		if homing_type == SimTypes.HomingType.VESSEL:
			has_desired = true
			desired = SimTypes.bearing(w.pos, vessels[homing_id].pos)
		elif homing_type == SimTypes.HomingType.DECOY:
			if _has_decoy(homing_id):
				has_desired = true
				desired = SimTypes.bearing(w.pos, _decoy_pos(homing_id))
		elif w.player_side and w.target >= 0 and (wire or w.kind == SimTypes.WKind.HARPOON):
			var ci: int = contact_of(w.target)
			if ci >= 0:
				var c: Contact = contacts[ci]
				if not c.sunk:
					if c.detected and (c.range_known or w.kind == SimTypes.WKind.MK48):
						has_desired = true
						desired = SimTypes.bearing(w.pos, vessels[w.target].pos)
					elif c.range_known:
						has_desired = true
						desired = SimTypes.bearing(w.pos, c.est)

		w.homing_type = homing_type
		w.homing_id = homing_id
		w.seeker_on = seeker_on
		w.wire = wire
		if has_desired:
			w.heading = SimTypes.step_heading(w.heading, desired, turn_rate, dt)

		var r: float = deg_to_rad(w.heading)
		var step: float = SimTypes.weapon_speed(w.kind) * SimTypes.NM_PER_KN_S * dt
		w.pos.x += sin(r) * step
		w.pos.y += cos(r) * step
		w.run += step

		if w.run > SimTypes.weapon_max_run(w.kind):
			w.alive = false
			if w.player_side:
				msgs.append(PackedStringArray([
					"Weapons: tube %d %s ran out of fuel" % [w.tube + 1, SimTypes.weapon_name_en(w.kind)],
					"Armes : tube %d, %s à court d'énergie" % [w.tube + 1, SimTypes.weapon_name_fr(w.kind)],
				]))
			continue

		if w.kind != SimTypes.WKind.HARPOON and bathymetry.is_land(w.pos):
			w.alive = false
			if w.player_side:
				msgs.append(PackedStringArray([
					"Weapons: tube %d torpedo impacted terrain" % (w.tube + 1),
					"Armes : la torpille du tube %d a heurté le relief" % (w.tube + 1),
				]))
			continue

		if homing_type == SimTypes.HomingType.DECOY:
			if _has_decoy(homing_id) and SimTypes.dist_nm(w.pos, _decoy_pos(homing_id)) < 0.05:
				w.alive = false
				if w.player_side:
					msgs.append(PackedStringArray([
						"Sonar: our torpedo was decoyed by a noisemaker",
						"Sonar : notre torpille a été leurrée",
					]))
				else:
					msgs.append(PackedStringArray([
						"Sonar: enemy torpedo is chasing our noisemaker, it's lost!",
						"Sonar : la torpille ennemie poursuit notre leurre, elle est perdue !",
					]))
		else:
			var hit_r: float = 0.15 if w.kind == SimTypes.WKind.HARPOON else 0.08
			for vid: int in range(vessels.size()):
				var v: Vessel = vessels[vid]
				var valid: bool = v.alive and not SimTypes.is_air(v.kind) and (vid != 0 if w.player_side else vid == 0) and not (w.kind == SimTypes.WKind.HARPOON and SimTypes.is_sub(v.kind))
				if valid and SimTypes.dist_nm(w.pos, v.pos) < hit_r:
					hit_pairs.append(Vector2i(i, vid))
					break

	for m: PackedStringArray in msgs:
		say(m[0], m[1])

	for pair: Vector2i in hit_pairs:
		var wi: int = pair.x
		var vid: int = pair.y
		if not weapons[wi].alive or not vessels[vid].alive:
			continue
		weapons[wi].alive = false
		var kind: SimTypes.WKind = weapons[wi].kind
		if kind == SimTypes.WKind.HARPOON and vessels[vid].kind == SimTypes.Kind.FRIGATE and rng.randf() < 0.35:
			say(
				"Sonar: Harpoon was shot down by the frigate's guns",
				"Sonar : le Harpoon a été abattu par les canons de la frégate"
			)
			continue
		var dmg: float = 100.0 if kind == SimTypes.WKind.MK48 else (70.0 if kind == SimTypes.WKind.HARPOON else rng.randf_range(55.0, 85.0))
		_damage(vid, dmg)

	var kept_weapons: Array[Weapon] = []
	for w: Weapon in weapons:
		if w.alive:
			kept_weapons.append(w)
	weapons = kept_weapons

	var ppos: Vector2 = vessels[0].pos
	var warns: PackedFloat32Array = PackedFloat32Array()
	for w: Weapon in weapons:
		if not w.player_side and not w.warned and SimTypes.dist_nm(w.pos, ppos) < 5.0:
			w.warned = true
			warns.append(SimTypes.bearing(ppos, w.pos))
	for b: float in warns:
		say(
			"SONAR: TORPEDO IN THE WATER! BEARING %03.0f" % b,
			"SONAR : TORPILLE À L'EAU ! RELÈVEMENT %03.0f" % b
		)
		events.append(SimTypes.Sfx.ALARM)
		urgent = true


func _has_decoy(did: int) -> bool:
	for w: Weapon in weapons:
		if w.alive and w.kind == SimTypes.WKind.DECOY and w.id == did:
			return true
	return false


func _decoy_pos(did: int) -> Vector2:
	for w: Weapon in weapons:
		if w.alive and w.kind == SimTypes.WKind.DECOY and w.id == did:
			return w.pos
	return Vector2.ZERO


func _add_weapon(w: Weapon) -> void:
	_next_weapon_id += 1
	w.id = _next_weapon_id
	weapons.append(w)


func _damage(vid: int, dmg: float) -> void:
	events.append(SimTypes.Sfx.HIT if vid == 0 else SimTypes.Sfx.EXPLOSION)
	var pos: Vector2 = vessels[vid].pos
	explosions.append(SimTypes.Explosion.new(pos))
	vessels[vid].hp -= dmg
	if vid == 0:
		var hp_show: float = maxf(vessels[0].hp, 0.0)
		say(
			"DAMAGE CONTROL: WE'VE BEEN HIT! Hull integrity %.0f%%" % hp_show,
			"SÉCURITÉ : NOUS SOMMES TOUCHÉS ! Intégrité de la coque %.0f %%" % hp_show
		)
		urgent = true
		return

	hits += 1
	var ci: int = _ensure_contact(vid)
	var kind: SimTypes.Kind = vessels[vid].kind
	var cname: String = contacts[ci].name
	if vessels[vid].hp <= 0.0:
		vessels[vid].alive = false
		contacts[ci].sunk = true
		contacts[ci].classified = true
		score += SimTypes.vessel_spec(kind).score
		sunk.append(kind)
		if vessels[vid].neutral:
			neutrals_sunk += 1
			say(
				"Radio: CEASE FIRE! Neutral ship %s sunk (-1500 pts)!" % cname,
				"Radio : CESSEZ LE FEU ! Navire neutre %s coulé (-1500 pts) !" % cname,
				2,
				"radio"
			)
			urgent = true
		else:
			say(
				"Sonar: explosion! %s (%s) is breaking up. Confirmed kill!" % [cname, SimTypes.class_en(kind)],
				"Sonar : explosion ! %s (%s) se disloque. Destruction confirmée !" % [cname, SimTypes.class_fr(kind)]
			)
		if target == ci:
			target = -1
			cycle_target(1)
	else:
		say(
			"Sonar: hit on %s, she's still afloat" % cname,
			"Sonar : %s touché, il flotte encore" % cname
		)

	var ppos: Vector2 = vessels[0].pos
	for j: int in range(1, vessels.size()):
		var v: Vessel = vessels[j]
		if v.alive and SimTypes.dist_nm(v.pos, pos) < 15.0:
			if v.ai == SimTypes.AiState.TRANSIT:
				v.ai = SimTypes.AiState.ALERTED
			if SimTypes.vessel_spec(v.kind).has_detect_threshold:
				v.has_known = true
				v.known = Vector2(ppos.x + rng.randf_range(-1.5, 1.5), ppos.y + rng.randf_range(-1.5, 1.5))
				v.known_age = 0.0


func _player_sensors(dt: float) -> void:
	var p: Vessel = vessels[0]
	var ldepth: float = layer_depth()
	var ambient_pen: float = float(maxi(sea_state - 1, 0)) * 1.2 + (4.0 if local_depth() < 400.0 else 0.0)
	var threshold: float = SimTypes.PLAYER_DT + maxf(p.speed - 10.0, 0.0) * 0.8 + ambient_pen
	var scope: bool = periscope_up and p.depth <= SimTypes.SCOPE_MAX_DEPTH
	var scope_range: float = visual_range_nm(scope_zoom)
	var scope_fov: float = 10.0 if scope_zoom else 40.0
	var esm_active: bool = esm_up and p.depth <= SimTypes.SCOPE_MAX_DEPTH
	var radar_active: bool = radar_up and p.depth <= SimTypes.SCOPE_MAX_DEPTH
	var do_radar_sweep: bool = false
	if radar_active:
		_radar_sweep_t -= dt
		if _radar_sweep_t <= 0.0:
			_radar_sweep_t = 6.0
			do_radar_sweep = true
			events.append(SimTypes.Sfx.RADAR_SWEEP)

	esm_signals.clear()

	for j: int in range(1, vessels.size()):
		var v: Vessel = vessels[j]
		if not v.alive:
			continue
		var d: float = SimTypes.dist_nm(p.pos, v.pos)
		var brg: float = SimTypes.bearing(p.pos, v.pos)
		var rel: float = absf(SimTypes.angle_diff(p.heading, brg))
		var cross: bool = p.below_layer(ldepth) != v.below_layer(ldepth)
		var blocked: bool = (not SimTypes.is_air(v.kind)) and bathymetry.line_of_sight_blocked(p.pos, v.pos)
		var heard: bool = false
		if not blocked:
			if SimTypes.is_air(v.kind):
				heard = v.dipping or d < 4.0
			else:
				heard = rel < 180.0 - SimTypes.BAFFLES_HALF and SimTypes.passive_signal(v.noise(false), d, cross) > threshold
		var seen: bool = scope and not SimTypes.is_sub(v.kind) and (not blocked) and d < scope_range and absf(SimTypes.angle_diff(scope_bearing, brg)) < scope_fov / 2.0

		var esm_hit: bool = false
		if esm_active and not SimTypes.is_sub(v.kind) and not blocked:
			var esm_max: float = SimTypes.ESM_RANGE if (v.kind == SimTypes.Kind.FRIGATE or SimTypes.is_air(v.kind)) else 14.0
			if d <= esm_max:
				esm_hit = true
				esm_signals.append({
					"bearing": brg,
					"vessel": j,
					"class_en": SimTypes.class_en(v.kind),
					"class_fr": SimTypes.class_fr(v.kind),
					"strength": clampf(1.0 - d / esm_max, 0.15, 1.0),
				})

		var radar_hit: bool = false
		if do_radar_sweep and not SimTypes.is_sub(v.kind) and not blocked and d <= SimTypes.RADAR_RANGE:
			radar_hit = true
		if do_radar_sweep and d <= SimTypes.RADAR_COUNTER_DETECT and not blocked and SimTypes.vessel_spec(v.kind).has_detect_threshold:
			v.has_known = true
			v.known = p.pos
			v.known_age = 0.0
			if v.ai == SimTypes.AiState.TRANSIT:
				v.ai = SimTypes.AiState.ALERTED

		if heard or seen or esm_hit or radar_hit:
			var ci: int = _ensure_contact(j)
			var c: Contact = contacts[ci]
			var was_lost: bool = c.lost
			c.detected = true
			c.lost = false
			c.bearing = SimTypes.wrap360(brg + rng.randf_range(-0.8, 0.8))
			if heard or seen:
				c.track_time += dt
			c.last_seen = time

			var news_en: String = ""
			var news_fr: String = ""
			if seen and (not c.classified or not c.range_known):
				c.classified = true
				c.range_known = true
				news_en = "Periscope: %s identified as %s, range %.1f nm" % [c.name, SimTypes.class_en(v.kind), d]
				news_fr = "Périscope : %s identifié, %s, distance %.1f MN" % [c.name, SimTypes.class_fr(v.kind), d]
			if radar_hit and (not c.range_known or not c.classified):
				c.classified = true
				c.range_known = true
				news_en = "Radar: radar contact %s (%s), range %.1f nm" % [c.name, SimTypes.class_en(v.kind), d]
				news_fr = "Radar : écho radar %s (%s), distance %.1f MN" % [c.name, SimTypes.class_fr(v.kind), d]
			if esm_hit and not _esm_alerted_vessels.has(j):
				_esm_alerted_vessels[j] = true
				c.classified = true
				events.append(SimTypes.Sfx.ESM_ALERT)
				news_en = "ESM: radar emission from %s (%s), bearing %03.0f" % [c.name, SimTypes.class_en(v.kind), brg]
				news_fr = "ESM : émission radar de %s (%s), relèvement %03.0f" % [c.name, SimTypes.class_fr(v.kind), brg]
			if not c.classified and c.track_time > SimTypes.CLASSIFY_TIME:
				c.classified = true
				news_en = "Sonar: %s classified as %s" % [c.name, SimTypes.class_en(v.kind)]
				news_fr = "Sonar : %s classé %s" % [c.name, SimTypes.class_fr(v.kind)]
			if not c.range_known and c.track_time > SimTypes.TMA_TIME:
				c.range_known = true
				news_en = "Fire control: solution on %s, range %.1f nm" % [c.name, d]
				news_fr = "Conduite de tir : solution sur %s, distance %.1f MN" % [c.name, d]
			if was_lost:
				news_en = "Sonar: regained %s" % c.name
				news_fr = "Sonar : contact %s retrouvé" % c.name
			if c.range_known:
				c.est = v.pos
				c.est_course = v.heading
				c.est_speed = v.speed
			if not news_en.is_empty():
				say(news_en, news_fr)
		else:
			var ci: int = contact_of(j)
			if ci >= 0:
				var c: Contact = contacts[ci]
				c.detected = false
				if c.range_known:
					var r: float = deg_to_rad(c.est_course)
					c.est.x += sin(r) * c.est_speed * SimTypes.NM_PER_KN_S * dt
					c.est.y += cos(r) * c.est_speed * SimTypes.NM_PER_KN_S * dt
				if not c.lost and time - c.last_seen > SimTypes.LOST_TIME:
					c.lost = true
					say(
						"Sonar: lost contact with %s" % c.name,
						"Sonar : contact perdu avec %s" % c.name
					)


func _update_tubes(dt: float) -> void:
	for t: int in range(4):
		var slot: SimTypes.TubeSlot = tubes[t]
		if slot.state == SimTypes.TubeState.LOADING:
			slot.time_left -= dt
			if slot.time_left <= 0.0:
				slot.state = SimTypes.TubeState.READY
				slot.time_left = 0.0
				say(
					"Weapons: tube %d loaded, %s ready" % [t + 1, SimTypes.weapon_name_en(slot.kind)],
					"Armes : tube %d chargé, %s parée" % [t + 1, SimTypes.weapon_name_fr(slot.kind)]
				)
				events.append(SimTypes.Sfx.TUBE_READY)


func _update_waterfall(dt: float) -> void:
	_waterfall_t += dt
	if _waterfall_t < 1.0:
		return
	_waterfall_t = 0.0
	var p: Vessel = vessels[0]
	var ldepth: float = layer_depth()
	var ambient_pen: float = float(maxi(sea_state - 1, 0)) * 1.2 + (4.0 if local_depth() < 400.0 else 0.0)
	var threshold: float = SimTypes.PLAYER_DT + maxf(p.speed - 10.0, 0.0) * 0.8 + ambient_pen
	var floor_val: float = 0.06 + p.speed * 0.006 + float(maxi(sea_state - 1, 0)) * 0.015
	var acc: PackedFloat32Array = PackedFloat32Array()
	acc.resize(360)

	for b: int in range(360):
		var rel: float = absf(SimTypes.angle_diff(p.heading, float(b)))
		if rel >= 180.0 - SimTypes.BAFFLES_HALF:
			acc[b] = floor_val * 2.5 + rng.randf_range(0.0, 0.25)
		else:
			acc[b] = floor_val + rng.randf_range(0.0, 0.12)

	for j: int in range(1, vessels.size()):
		var v: Vessel = vessels[j]
		if not v.alive:
			continue
		var d: float = SimTypes.dist_nm(p.pos, v.pos)
		var brg: float = SimTypes.bearing(p.pos, v.pos)
		var rel: float = absf(SimTypes.angle_diff(p.heading, brg))
		if rel >= 180.0 - SimTypes.BAFFLES_HALF:
			continue
		var cross: bool = p.below_layer(ldepth) != v.below_layer(ldepth)
		var blocked: bool = (not SimTypes.is_air(v.kind)) and bathymetry.line_of_sight_blocked(p.pos, v.pos)
		if blocked or (SimTypes.is_air(v.kind) and not v.dipping and d >= 4.0):
			continue
		var s: float = clampf((SimTypes.passive_signal(v.noise(false), d, cross) - threshold + 10.0) / 25.0, 0.0, 1.0)
		if s > 0.0:
			_add_wf_peak(acc, brg, s)

	for w: Weapon in weapons:
		if w.alive and w.kind != SimTypes.WKind.HARPOON:
			var d: float = SimTypes.dist_nm(p.pos, w.pos)
			if d < 6.0 and d > 0.05:
				_add_wf_peak(acc, SimTypes.bearing(p.pos, w.pos), maxf(1.0 - d / 6.0, 0.3))

	var row: PackedByteArray = PackedByteArray()
	row.resize(360)
	for b: int in range(360):
		row[b] = int(clampf(acc[b], 0.0, 1.0) * 255.0)

	waterfall.insert(0, row)
	if waterfall.size() > SimTypes.WATERFALL_ROWS:
		waterfall.resize(SimTypes.WATERFALL_ROWS)
	waterfall_dirty = true


func _add_wf_peak(acc: PackedFloat32Array, brg: float, s: float) -> void:
	var c: int = roundi(brg)
	for k: int in range(-2, 3):
		var b: int = posmod(c + k, 360)
		var f: float = 1.0 / (1.0 + float(k * k))
		acc[b] += s * f


func _check_outcome() -> void:
	var p: Vessel = vessels[0]
	if not p.alive or p.hp <= 0.0:
		p.alive = false
		outcome = SimTypes.Outcome.LOST
		events.append(SimTypes.Sfx.LOST)
		say("We are going down. All hands lost.", "Nous coulons. Tout l'équipage est perdu.")
		return
	if MissionDB.objective_met(self):
		outcome = SimTypes.Outcome.WON
		events.append(SimTypes.Sfx.WON)
		say("Radio: mission accomplished. Return to base.", "Radio : mission accomplie. Retour à la base.")


func _patrol(v: Vessel) -> void:
	if v.waypoints.is_empty():
		v.ord_heading = v.base_course
		v.ord_speed = v.cruise_speed
		return
	var wp_pt: Vector2 = v.waypoints[v.wp % v.waypoints.size()]
	if SimTypes.dist_nm(v.pos, wp_pt) < 0.5:
		v.wp = (v.wp + 1) % v.waypoints.size()
	wp_pt = v.waypoints[v.wp % v.waypoints.size()]
	v.ord_heading = SimTypes.bearing(v.pos, wp_pt)
	v.ord_speed = v.cruise_speed

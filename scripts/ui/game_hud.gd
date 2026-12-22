class_name GameHud
extends Control

signal action_requested(action: String, arg: Variant)

var world: SimWorld = null
var station: RetroTheme.Station = RetroTheme.Station.CONN
var zoom: int = 3
var help_open: bool = false
var paused: bool = false
var comp: int = 1
var torp_danger: float = 0.0
var tab_alerts: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
var tab_alert_critical: Array[bool] = [false, false, false, false, false, false]

var _station_host: Control = null
var _stations: Dictionary = {}
var _top_hits: Array[Dictionary] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS

	_station_host = Control.new()
	_station_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_station_host.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_station_host)

	var conn: ConnStation = ConnStation.new()
	var sonar: SonarStation = SonarStation.new()
	var nav: NavStation = NavStation.new()
	var weapons: WeaponsStation = WeaponsStation.new()
	var scope: ScopeStation = ScopeStation.new()
	var radio: RadioStation = RadioStation.new()

	_stations = {
		RetroTheme.Station.CONN: conn,
		RetroTheme.Station.SONAR: sonar,
		RetroTheme.Station.NAV: nav,
		RetroTheme.Station.WEAPONS: weapons,
		RetroTheme.Station.SCOPE: scope,
		RetroTheme.Station.RADIO: radio,
	}

	for st_key: int in _stations.keys():
		var ctrl: Control = _stations[st_key] as Control
		ctrl.visible = (st_key == station)
		_station_host.add_child(ctrl)
		if ctrl.has_signal("action_requested"):
			ctrl.connect("action_requested", _on_station_action)


func _on_station_action(action: String, arg: Variant) -> void:
	action_requested.emit(action, arg)


func set_world(w: SimWorld) -> void:
	world = w
	for st_key: int in _stations.keys():
		var ctrl: Control = _stations[st_key] as Control
		ctrl.set("world", w)


func set_station(s: RetroTheme.Station) -> void:
	station = s
	tab_alerts[int(station)] = 0.0
	tab_alert_critical[int(station)] = false
	for st_key: int in _stations.keys():
		var ctrl: Control = _stations[st_key] as Control
		ctrl.visible = (st_key == station)
		if ctrl.visible:
			ctrl.queue_redraw()
	queue_redraw()


func get_station_control(s: RetroTheme.Station) -> Control:
	return _stations.get(s, null) as Control


func flag_tab_alert(st_idx: int, critical: bool = false) -> void:
	if st_idx < 0 or st_idx >= 6 or st_idx == int(station):
		return
	tab_alerts[st_idx] = 1.0
	if critical:
		tab_alert_critical[st_idx] = true
	queue_redraw()


func clear_tab_alerts() -> void:
	for i: int in range(6):
		tab_alerts[i] = 0.0
		tab_alert_critical[i] = false


func set_zoom(z: int) -> void:
	zoom = z
	var nav: NavStation = _stations[RetroTheme.Station.NAV] as NavStation
	nav.zoom = z
	nav.queue_redraw()


func refresh() -> void:
	var active: Control = _stations.get(station, null) as Control
	if active != null:
		active.queue_redraw()
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible or world == null:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var pos: Vector2 = get_local_mouse_position()
			for h: Dictionary in _top_hits:
				var r: Rect2 = h["rect"]
				if r.has_point(pos):
					action_requested.emit(str(h["action"]), h["arg"])
					get_viewport().set_input_as_handled()
					return


func _draw() -> void:
	_top_hits.clear()
	if world == null:
		return
	draw_rect(Rect2(0.0, 0.0, RetroTheme.W, RetroTheme.H), RetroTheme.BG, true)
	_draw_top_bar()
	_draw_bottom_strip()


func draw_overlays(target_canvas: CanvasItem) -> void:
	if world == null:
		return
	if help_open:
		_draw_help(target_canvas)
	if paused:
		target_canvas.draw_rect(Rect2(0.0, 0.0, RetroTheme.W, RetroTheme.H), Color(0.0, 0.0, 0.0, 0.6), true)
		RetroTheme.bevel(target_canvas, 292.0, 280.0, 440.0, 160.0, RetroTheme.PANEL)
		RetroTheme.txt_c(target_canvas, Lang.t("PAUSED", "PAUSE"), 512.0, 325.0, 36.0, RetroTheme.AMBER)
		RetroTheme.txt_c(target_canvas, Lang.t("Esc: resume     Q: abort mission", "Échap : reprendre     Q : abandonner"), 512.0, 375.0, 20.0, RetroTheme.TEXT)
		RetroTheme.txt_c(target_canvas, Lang.t("H: help    F10: language", "H : aide    F10 : langue"), 512.0, 405.0, 20.0, RetroTheme.TEXT)
	if world.outcome != SimTypes.Outcome.NONE:
		target_canvas.draw_rect(Rect2(0.0, 260.0, RetroTheme.W, 120.0), Color(0.0, 0.0, 0.0, 0.75), true)
		var msg: String = Lang.t("MISSION ACCOMPLISHED", "MISSION ACCOMPLIE") if world.outcome == SimTypes.Outcome.WON else Lang.t("SUBMARINE LOST", "SOUS-MARIN PERDU")
		var col: Color = RetroTheme.GREEN if world.outcome == SimTypes.Outcome.WON else RetroTheme.RED
		RetroTheme.txt_c(target_canvas, msg, 512.0, 320.0, 44.0, col)
		RetroTheme.txt_c(
			target_canvas,
			Lang.t("Press Enter for the debriefing", "Appuyez sur Entrée pour le compte rendu"),
			512.0, 355.0, 20.0, RetroTheme.TEXT
		)
	elif torp_danger > 0.01:
		var pulse: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) / 1000.0 * 7.0)
		var alpha: float = clampf((0.28 + 0.35 * pulse) * clampf(torp_danger + 0.25, 0.0, 1.0), 0.15, 0.7)
		target_canvas.draw_rect(Rect2(2.0, 2.0, RetroTheme.W - 4.0, RetroTheme.H - 4.0), Color(1.0, 0.12, 0.08, alpha), false, 4.0)
		target_canvas.draw_rect(Rect2(362.0, 36.0, 300.0, 24.0), Color(0.28, 0.03, 0.03, 0.82), true)
		target_canvas.draw_rect(Rect2(362.0, 36.0, 300.0, 24.0), Color(1.0, 0.25, 0.20, 0.85), false, 1.5)
		RetroTheme.txt_c(
			target_canvas,
			Lang.t("TORPEDO ALERT - EVASIVE ACTION", "ALERTE TORPILLE - MANŒUVRE ÉVASIVE"),
			512.0, 53.0, 17.0, RetroTheme.RED
		)


func _draw_top_bar() -> void:
	var is_fr: bool = Lang.fr
	var mpos: Vector2 = get_local_mouse_position()
	draw_rect(Rect2(0.0, 0.0, RetroTheme.W, RetroTheme.MAIN_TOP - 2.0), RetroTheme.PANEL, true)
	var blink_on: bool = fmod(float(Time.get_ticks_msec()) / 1000.0 * 2.5, 1.0) < 0.6

	var x: float = 4.0
	for i: int in range(6):
		var r: Rect2 = Rect2(x, 2.0, 104.0, 26.0)
		var active: bool = (int(station) == i)
		var alerted: bool = (not active) and tab_alerts[i] > 0.0
		var fill: Color = RetroTheme.PANEL
		if active:
			fill = Color(0.20, 0.30, 0.22, 1.0)
		elif alerted and blink_on:
			fill = Color(0.32, 0.14, 0.12, 1.0) if tab_alert_critical[i] else Color(0.26, 0.22, 0.12, 1.0)
		elif r.has_point(mpos):
			fill = Color(0.16, 0.20, 0.27, 1.0)
		RetroTheme.bevel(self, r.position.x, r.position.y, r.size.x, r.size.y, fill)
		var lbl: String = RetroTheme.STATION_TABS_FR[i] if is_fr else RetroTheme.STATION_TABS_EN[i]
		RetroTheme.txt_c(self, lbl, x + 52.0, 21.0, 16.0, RetroTheme.GREEN if active else RetroTheme.AMBER)
		if alerted:
			var badge_col: Color = RetroTheme.RED if tab_alert_critical[i] else RetroTheme.AMBER
			if blink_on:
				draw_circle(Vector2(x + 97.0, 8.0), 3.5, badge_col)
			else:
				draw_arc(Vector2(x + 97.0, 8.0), 3.5, 0.0, TAU, 12, badge_col, 1.2)
		_top_hits.append({"rect": r, "action": "station", "arg": i})
		x += 108.0

	RetroTheme.txt(self, RetroTheme.fmt_time(world.time), 656.0, 21.0, 18.0, RetroTheme.TEXT)
	var tc: Color = RetroTheme.CYAN if comp > 1 else RetroTheme.TEXT
	var comp_rect: Rect2 = Rect2(726.0, 3.0, 38.0, 24.0)
	RetroTheme.txt(self, "x%d" % comp, 728.0, 21.0, 18.0, tc)
	_top_hits.append({"rect": comp_rect, "action": "comp_cycle", "arg": 1})

	var mute_rect: Rect2 = Rect2(768.0, 3.0, 42.0, 24.0)
	RetroTheme.draw_button(self, mute_rect, Lang.t("SND", "SON"), not AudioManager.muted, mpos)
	_top_hits.append({"rect": mute_rect, "action": "mute", "arg": null})

	var voice_rect: Rect2 = Rect2(814.0, 3.0, 42.0, 24.0)
	RetroTheme.draw_button(self, voice_rect, "VOX", Lang.voice_enabled and not AudioManager.muted, mpos)
	_top_hits.append({"rect": voice_rect, "action": "voice", "arg": null})

	var crt_rect: Rect2 = Rect2(860.0, 3.0, 40.0, 24.0)
	RetroTheme.draw_button(self, crt_rect, "CRT", Lang.crt_enabled, mpos)
	_top_hits.append({"rect": crt_rect, "action": "crt", "arg": null})

	var help_rect: Rect2 = Rect2(904.0, 3.0, 48.0, 24.0)
	RetroTheme.draw_button(self, help_rect, Lang.t("HELP", "AIDE"), help_open, mpos)
	_top_hits.append({"rect": help_rect, "action": "help", "arg": null})

	var lang_rect: Rect2 = RetroTheme.draw_lang_button(self, 956.0, 3.0, is_fr, mpos)
	_top_hits.append({"rect": lang_rect, "action": "lang", "arg": null})


func _draw_bottom_strip() -> void:
	var is_fr: bool = Lang.fr
	var p: Vessel = world.player()
	var y0: float = 600.0
	RetroTheme.bevel(self, 0.0, y0, RetroTheme.W, RetroTheme.H - y0, RetroTheme.PANEL)

	# Block 1: Helm & Depth
	RetroTheme.inset(self, 8.0, y0 + 8.0, 330.0, 76.0)
	RetroTheme.txt(self, Lang.t("HEADING", "CAP"), 16.0, y0 + 28.0, 18.0, RetroTheme.GREY)
	RetroTheme.txt(self, "%03.0f" % p.heading, 110.0, y0 + 28.0, 22.0, RetroTheme.GREEN)
	RetroTheme.txt(self, "%s %03.0f" % [Lang.t("ord", "ordre"), p.ord_heading], 190.0, y0 + 28.0, 18.0, RetroTheme.AMBER)

	RetroTheme.txt(self, Lang.t("SPEED", "VITESSE"), 16.0, y0 + 52.0, 18.0, RetroTheme.GREY)
	RetroTheme.txt(self, "%4.1f %s" % [p.speed, RetroTheme.kt(is_fr)], 110.0, y0 + 52.0, 22.0, RetroTheme.GREEN)
	RetroTheme.txt(self, "%s %.0f %s" % [Lang.t("ord", "ordre"), p.ord_speed, RetroTheme.kt(is_fr)], 190.0, y0 + 52.0, 18.0, RetroTheme.AMBER)

	var test_d: float = SimTypes.player_test_depth(world.player_kind)
	RetroTheme.txt(self, Lang.t("DEPTH", "IMMERSION"), 16.0, y0 + 76.0, 18.0, RetroTheme.GREY)
	RetroTheme.txt(
		self,
		"%4.0f %s" % [p.depth, RetroTheme.ft(is_fr)],
		110.0, y0 + 76.0, 22.0,
		RetroTheme.RED if p.depth > test_d else RetroTheme.GREEN
	)
	RetroTheme.txt(self, "%s %.0f %s" % [Lang.t("ord", "ordre"), p.ord_depth, RetroTheme.ft(is_fr)], 190.0, y0 + 76.0, 18.0, RetroTheme.AMBER)

	# Block 2: Hull, Noise, Layer, Masts, Ping/Bottom
	RetroTheme.inset(self, 346.0, y0 + 8.0, 300.0, 76.0)
	var sub_tag: String = "ALFA" if world.player_kind == SimTypes.Kind.PLAYER_ALFA else "688"
	RetroTheme.txt(self, "%s" % sub_tag, 354.0, y0 + 26.0, 17.0, RetroTheme.CYAN)
	var hp: float = maxf(p.hp, 0.0) / 100.0
	var hp_col: Color = RetroTheme.GREEN if hp > 0.5 else (RetroTheme.AMBER if hp > 0.25 else RetroTheme.RED)
	RetroTheme.bar(self, 410.0, y0 + 14.0, 140.0, 14.0, hp, hp_col)
	RetroTheme.txt(self, "%.0f%%" % maxf(p.hp, 0.0), 558.0, y0 + 26.0, 17.0, RetroTheme.TEXT)
	var lbot: float = world.local_depth()
	if lbot < 1600.0:
		RetroTheme.txt(self, "%s%.0f" % [Lang.t("B:", "F:"), lbot], 600.0, y0 + 26.0, 15.0, RetroTheme.RED if lbot - p.depth < 60.0 else RetroTheme.GREY)

	RetroTheme.txt(self, Lang.t("NOISE", "BRUIT"), 354.0, y0 + 48.0, 17.0, RetroTheme.GREY)
	var nf: float = clampf((p.noise(world.periscope_up or world.esm_up or world.radar_up) - 95.0) / 45.0, 0.0, 1.0)
	RetroTheme.bar(self, 410.0, y0 + 36.0, 140.0, 14.0, nf, RetroTheme.RED if p.cavitating() else RetroTheme.AMBER)
	if p.cavitating():
		RetroTheme.txt(self, Lang.t("CAVITATING", "CAVITATION"), 556.0, y0 + 48.0, 15.0, RetroTheme.RED)
	else:
		var ch: int = int(world.clock_hours)
		var cm: int = int((world.clock_hours - float(ch)) * 60.0)
		RetroTheme.txt(self, "%02d:%02d %s%d" % [ch, cm, Lang.t("S", "M"), world.sea_state], 558.0, y0 + 48.0, 15.0, RetroTheme.GREY)

	RetroTheme.txt(
		self,
		Lang.t("BELOW", "SOUS C.") if p.below_layer(world.layer_depth()) else Lang.t("ABOVE", "SUR C."),
		354.0, y0 + 74.0, 16.0, RetroTheme.CYAN
	)
	RetroTheme.txt(self, Lang.t("SCP", "PÉR"), 424.0, y0 + 74.0, 16.0, RetroTheme.AMBER if world.periscope_up else RetroTheme.GREY)
	RetroTheme.txt(self, "ESM", 464.0, y0 + 74.0, 16.0, RetroTheme.CYAN if world.esm_up else RetroTheme.GREY)
	RetroTheme.txt(self, "RAD", 506.0, y0 + 74.0, 16.0, RetroTheme.RED if world.radar_up else RetroTheme.GREY)
	var ping_s: String = ("PING %.0f" % ceilf(world.ping_cd)) if world.ping_cd > 0.0 else Lang.t("PING RDY", "PING OK")
	RetroTheme.txt(self, ping_s, 558.0, y0 + 74.0, 15.0, RetroTheme.GREY)

	# Block 3: Target & Tubes
	RetroTheme.inset(self, 654.0, y0 + 8.0, 362.0, 76.0)
	if world.target >= 0 and world.target < world.contacts.size():
		var c: Contact = world.contacts[world.target]
		var kind: SimTypes.Kind = world.vessels[c.vessel].kind
		RetroTheme.txt(
			self,
			"%s %s" % [Lang.t("TARGET", "CIBLE"), c.label(kind, is_fr)],
			662.0, y0 + 28.0, 18.0, RetroTheme.contact_color(c)
		)
		var rng_s: String = ("%.1f %s" % [SimTypes.dist_nm(p.pos, c.est), RetroTheme.nm(is_fr)]) if c.range_known else "----"
		var line2: String = (
			("RLV %03.0f  DIST %s" if is_fr else "BRG %03.0f  RNG %s") % [c.bearing, rng_s]
		)
		RetroTheme.txt(self, line2, 662.0, y0 + 50.0, 18.0, RetroTheme.TEXT)
	else:
		RetroTheme.txt(
			self,
			Lang.t("TARGET none (T to select)", "CIBLE aucune (T pour choisir)"),
			662.0, y0 + 28.0, 18.0, RetroTheme.GREY
		)

	var tx: float = 662.0
	for i: int in range(4):
		var slot: SimTypes.TubeSlot = world.tubes[i]
		var ts: String = "--"
		var tc: Color = RetroTheme.GREY
		if slot.state == SimTypes.TubeState.LOADING:
			ts = "%.0fs" % ceilf(slot.time_left)
			tc = RetroTheme.AMBER
		elif slot.state == SimTypes.TubeState.READY:
			ts = "48" if slot.kind == SimTypes.WKind.MK48 else "HP"
			tc = RetroTheme.GREEN
		var sel: bool = (i == world.selected_tube)
		if not sel:
			tc = Color(tc.r * 0.7, tc.g * 0.7, tc.b * 0.7, 1.0)
		RetroTheme.txt(self, "%s%d:%s" % [">" if sel else " ", i + 1, ts], tx, y0 + 74.0, 18.0, tc)
		tx += 74.0
	RetroTheme.txt(self, "%s:%d" % [Lang.t("ND", "LR"), world.decoys_left], 958.0, y0 + 74.0, 16.0, RetroTheme.CYAN)

	# Block 4: 4-line Combat Log
	RetroTheme.inset(self, 8.0, y0 + 92.0, RetroTheme.W - 16.0, 70.0)
	var n: int = world.log.size()
	var first: int = maxi(0, n - 4)
	for k: int in range(n - first):
		var line: SimTypes.LogLine = world.log[first + k]
		var newest: bool = (first + k + 1 == n)
		var m_en: String = line.en
		var lcol: Color = RetroTheme.GREEN if newest else RetroTheme.DIM_GREEN
		if "TORPEDO" in m_en or "HIT!" in m_en or "DAMAGE" in m_en:
			lcol = RetroTheme.RED
		RetroTheme.txt(
			self,
			"%s %s" % [RetroTheme.fmt_time(line.t), line.text(is_fr)],
			16.0, y0 + 110.0 + float(k) * 16.0, 16.0, lcol
		)


func _draw_help(target_canvas: CanvasItem) -> void:
	RetroTheme.bevel(target_canvas, 132.0, 56.0, 760.0, 536.0, RetroTheme.PANEL)
	RetroTheme.txt_c(target_canvas, Lang.t("COMMANDS", "COMMANDES"), 512.0, 88.0, 28.0, RetroTheme.AMBER)
	var lines: Array[PackedStringArray] = [
		PackedStringArray(["F1-F6 / Tab", "Switch station: Conn, Sonar, Nav, Weapons, Scope, Radio", "Changer de poste : Central, Sonar, Carte, Armes, Périscope, Radio"]),
		PackedStringArray(["Left / Right", "Order new heading (hold to turn faster)", "Ordonner un cap (maintenir pour tourner plus vite)"]),
		PackedStringArray(["Up / Down", "Order more / less speed (0-33 knots)", "Ordonner plus / moins de vitesse (0-33 nœuds)"]),
		PackedStringArray(["PgUp / PgDn, W / S", "Order shallower / deeper (60 ft = periscope depth)", "Remonter / plonger (60 pieds = immersion périscopique)"]),
		PackedStringArray(["0 / 9", "All stop / flank speed", "Stop / vitesse maximale"]),
		PackedStringArray(["+ / -", "Time compression x1 ... x32", "Accélération du temps x1 ... x32"]),
		PackedStringArray(["T / Shift+T", "Next / previous target contact (or click it)", "Cible suivante / précédente (ou cliquer dessus)"]),
		PackedStringArray(["Space", "Active sonar ping (reveals range, gives you away)", "Ping sonar actif (donne la distance, vous trahit)"]),
		PackedStringArray(["1-4", "Select torpedo tube", "Choisir le tube lance-torpilles"]),
		PackedStringArray(["M / N", "Choose Mk48 torpedo / Harpoon missile to load", "Choisir torpille Mk48 / missile Harpoon à charger"]),
		PackedStringArray(["L", "Load selected tube", "Charger le tube choisi"]),
		PackedStringArray(["F or Enter", "Fire selected tube at the target", "Tirer le tube choisi sur la cible"]),
		PackedStringArray(["D", "Launch a noisemaker decoy", "Lancer un leurre acoustique"]),
		PackedStringArray(["P", "Raise / lower periscope (60 ft or shallower)", "Hisser / rentrer le périscope (60 pieds ou moins)"]),
		PackedStringArray(["X / R / G", "ESM mast / Surface radar / Stadimeter rangefinder", "Mât ESM / Radar surface / Stadimètre périscope"]),
		PackedStringArray(["Q / E, drag", "Turn the periscope      Z: zoom scope / chart", "Tourner le périscope      Z : zoom périscope / carte"]),
		PackedStringArray(["Mouse wheel / RMB", "Zoom chart / Right-click chart: order heading", "Molette / Clic droit : zoom carte / ordonner un cap"]),
		PackedStringArray(["Click trace / ship", "Select contact on sonar waterfall or scope", "Cliquer trace sonar / navire périscope pour cibler"]),
		PackedStringArray(["V", "Read radio orders / briefing aloud (TTS)", "Lire les ordres radio / briefing à voix haute"]),
		PackedStringArray(["F7 / F8 / F9 / F10", "Voice TTS / Mute audio / CRT filter / Language", "Voix TTS / Son / Filtre CRT / Langue (FR/EN)"]),
		PackedStringArray(["Esc", "Pause / abort      H: close this help", "Pause / abandon      H : fermer cette aide"]),
	]
	for i: int in range(lines.size()):
		var k: String = lines[i][0]
		if Lang.fr:
			k = k.replace("Left / Right", "Gauche / Droite") \
				.replace("Up / Down", "Haut / Bas") \
				.replace("PgUp / PgDn", "PgPréc / PgSuiv") \
				.replace("Shift", "Maj") \
				.replace("Space", "Espace") \
				.replace("F or Enter", "F ou Entrée") \
				.replace("drag", "glisser") \
				.replace("Mouse wheel / RMB", "Molette / Clic D") \
				.replace("Click trace / ship", "Clic trace / navire") \
				.replace("Esc", "Échap")
		RetroTheme.txt(target_canvas, k, 148.0, 118.0 + float(i) * 22.0, 16.0, RetroTheme.GREEN)
		RetroTheme.txt(target_canvas, Lang.t(lines[i][1], lines[i][2]), 332.0, 118.0 + float(i) * 22.0, 16.0, RetroTheme.TEXT)

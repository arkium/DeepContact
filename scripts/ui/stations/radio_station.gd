class_name RadioStation
extends Control

signal action_requested(action: String, arg: Variant)

var world: SimWorld = null
var _hits: Array[Dictionary] = []
var _filter: SimTypes.LogCategory = SimTypes.LogCategory.ALL
var _log_scroll: int = 0
var _log_rect: Rect2 = Rect2(502.0, RetroTheme.MAIN_TOP + 38.0, 510.0, 518.0)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _gui_input(event: InputEvent) -> void:
	if world == null:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if not mb.pressed:
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and _log_rect.has_point(mb.position):
			_log_scroll += 2
			queue_redraw()
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and _log_rect.has_point(mb.position):
			_log_scroll = maxi(_log_scroll - 2, 0)
			queue_redraw()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			for h: Dictionary in _hits:
				var r: Rect2 = h["rect"]
				if r.has_point(mb.position):
					var act: String = str(h["action"])
					if act == "filter":
						_filter = int(h["arg"]) as SimTypes.LogCategory
						_log_scroll = 0
						AudioManager.play_sfx(SimTypes.Sfx.CLICK)
						queue_redraw()
					else:
						action_requested.emit(act, h["arg"])
					return


func _draw() -> void:
	_hits.clear()
	if world == null:
		return
	var is_fr: bool = Lang.fr
	var mpos: Vector2 = get_local_mouse_position()
	var m: MissionDB.MissionDef = MissionDB.get_mission(world.mission)

	RetroTheme.bevel(self, 4.0, RetroTheme.MAIN_TOP + 4.0, 1016.0, RetroTheme.MAIN_BOTTOM - RetroTheme.MAIN_TOP - 4.0, RetroTheme.PANEL)
	RetroTheme.txt(self, Lang.t("RADIO ROOM - ORDERS AND STATUS", "RADIO - ORDRES ET SITUATION"), 16.0, RetroTheme.MAIN_TOP + 26.0, 22.0, RetroTheme.AMBER)

	# Orders Panel
	RetroTheme.inset(self, 12.0, RetroTheme.MAIN_TOP + 38.0, 480.0, 250.0)
	RetroTheme.txt(self, m.title(is_fr), 22.0, RetroTheme.MAIN_TOP + 62.0, 21.0, RetroTheme.GREEN)
	var speaking: bool = AudioManager.is_speaking()
	var listen_rect: Rect2 = Rect2(336.0, RetroTheme.MAIN_TOP + 46.0, 148.0, 24.0)
	RetroTheme.draw_button(
		self, listen_rect,
		Lang.t("STOP (V)", "STOP (V)") if speaking else Lang.t("READ ORDERS (V)", "LIRE ORDRES (V)"),
		speaking, mpos
	)
	_hits.append({"rect": listen_rect, "action": "radio_read_orders", "arg": null})

	RetroTheme.txt(self, m.area(is_fr), 22.0, RetroTheme.MAIN_TOP + 84.0, 16.0, RetroTheme.GREY)
	var orders: PackedStringArray = m.orders(is_fr)
	for i: int in range(orders.size()):
		RetroTheme.txt(self, orders[i], 22.0, RetroTheme.MAIN_TOP + 110.0 + float(i) * 20.0, 16.0, RetroTheme.TEXT)

	RetroTheme.txt(
		self,
		(Lang.t("OBJECTIVE: %s", "OBJECTIF : %s")) % m.objective(is_fr),
		22.0, RetroTheme.MAIN_TOP + 226.0, 18.0, RetroTheme.AMBER
	)
	RetroTheme.txt(self, MissionDB.objective_progress(world, is_fr), 22.0, RetroTheme.MAIN_TOP + 250.0, 18.0, RetroTheme.GREEN)

	# Compact Status Panel (2 columns)
	RetroTheme.inset(self, 12.0, RetroTheme.MAIN_TOP + 298.0, 480.0, 114.0)
	RetroTheme.txt(self, Lang.t("STATUS", "SITUATION"), 22.0, RetroTheme.MAIN_TOP + 318.0, 16.0, RetroTheme.GREY)
	var p: Vessel = world.player()
	var left_lines: PackedStringArray = PackedStringArray([
		Lang.t("Score: %d", "Score : %d") % world.score,
		Lang.t("Hull: %.0f%%", "Coque : %.0f %%") % maxf(p.hp, 0.0),
		Lang.t("Time: %s", "Durée : %s") % RetroTheme.fmt_time(world.time),
	])
	var right_lines: PackedStringArray = PackedStringArray([
		Lang.t("Fired: %d   Hits: %d", "Tirs : %d   Au but : %d") % [world.shots_fired, world.hits],
		Lang.t("Ships sunk: %d", "Coulés : %d") % world.sunk.size(),
		Lang.t("Pos: N %.1f  E %.1f", "Pos : N %.1f  E %.1f") % [p.pos.y, p.pos.x],
	])
	for i: int in range(3):
		RetroTheme.txt(self, left_lines[i], 22.0, RetroTheme.MAIN_TOP + 344.0 + float(i) * 22.0, 16.0, RetroTheme.TEXT)
		RetroTheme.txt(self, right_lines[i], 240.0, RetroTheme.MAIN_TOP + 344.0 + float(i) * 22.0, 16.0, RetroTheme.TEXT)

	# Radio Flashes Panel
	RetroTheme.inset(self, 12.0, RetroTheme.MAIN_TOP + 420.0, 480.0, 136.0)
	RetroTheme.txt(self, Lang.t("RADIO FLASHES (CLICK TO LISTEN)", "FLASHS RADIO (CLIC POUR ÉCOUTER)"), 22.0, RetroTheme.MAIN_TOP + 440.0, 15.0, RetroTheme.CYAN)
	var delivered: Array[SimTypes.RadioMessage] = []
	for rm: SimTypes.RadioMessage in world.radio_messages:
		if rm.delivered:
			delivered.append(rm)
	if delivered.is_empty():
		RetroTheme.txt(
			self,
			Lang.t("No incoming flash traffic yet.", "Aucun flash radio reçu pour l'instant."),
			22.0, RetroTheme.MAIN_TOP + 468.0, 15.0, RetroTheme.GREY
		)
	else:
		var shown: int = 0
		for idx: int in range(delivered.size() - 1, -1, -1):
			if shown >= 3:
				break
			var rm: SimTypes.RadioMessage = delivered[idx]
			var fy: float = RetroTheme.MAIN_TOP + 462.0 + float(shown) * 30.0
			var hdr: String = "%s %s" % [RetroTheme.fmt_time(rm.delivered_time), rm.title(is_fr)]
			RetroTheme.txt(self, hdr, 22.0, fy, 15.0, RetroTheme.AMBER)
			var preview: String = rm.body(is_fr)
			if preview.length() > 54:
				preview = preview.substr(0, 51) + "..."
			RetroTheme.txt(self, preview, 22.0, fy + 14.0, 14.0, RetroTheme.TEXT)
			var read_rect: Rect2 = Rect2(422.0, fy - 12.0, 62.0, 22.0)
			RetroTheme.draw_button(self, read_rect, Lang.t("READ", "LIRE"), false, mpos)
			_hits.append({"rect": read_rect, "action": "speak_text", "arg": "%s. %s" % [rm.title(is_fr), rm.body(is_fr)]})
			shown += 1

	# Log Panel with category filters & scroll
	RetroTheme.inset(self, _log_rect.position.x, _log_rect.position.y, _log_rect.size.x, _log_rect.size.y)
	RetroTheme.txt(self, Lang.t("LOG", "JOURNAL"), 512.0, RetroTheme.MAIN_TOP + 58.0, 16.0, RetroTheme.GREY)

	var filter_defs: Array[Array] = [
		[SimTypes.LogCategory.ALL, Lang.t("ALL", "TOUT")],
		[SimTypes.LogCategory.SONAR, "SONAR"],
		[SimTypes.LogCategory.WEAPONS, Lang.t("WPN", "ARMES")],
		[SimTypes.LogCategory.RADIO, "RADIO"],
		[SimTypes.LogCategory.ALERT, Lang.t("ALERT", "ALERTE")],
	]
	var fx: float = 594.0
	for fd: Array in filter_defs:
		var cat: SimTypes.LogCategory = fd[0] as SimTypes.LogCategory
		var frect: Rect2 = Rect2(fx, RetroTheme.MAIN_TOP + 44.0, 78.0, 22.0)
		RetroTheme.draw_button(self, frect, str(fd[1]), _filter == cat, mpos)
		_hits.append({"rect": frect, "action": "filter", "arg": int(cat)})
		fx += 82.0

	var filtered: Array[SimTypes.LogLine] = []
	for line: SimTypes.LogLine in world.log:
		if _filter == SimTypes.LogCategory.ALL or line.category == _filter:
			filtered.append(line)

	var rows: Array[Dictionary] = []
	for idx: int in range(filtered.size() - 1, -1, -1):
		var line: SimTypes.LogLine = filtered[idx]
		var full_txt: String = line.text(is_fr)
		var wrapped: PackedStringArray = RetroTheme.wrap_text("%s %s" % [RetroTheme.fmt_time(line.t), full_txt], 486.0, 15.0)
		for wi: int in range(wrapped.size() - 1, -1, -1):
			rows.append({"row": wrapped[wi], "speak": full_txt, "cat": line.category})

	var max_visible: int = 21
	var max_scroll: int = maxi(0, rows.size() - max_visible)
	_log_scroll = clampi(_log_scroll, 0, max_scroll)
	var slice_end: int = mini(rows.size(), _log_scroll + max_visible)
	var visible_rows: Array[Dictionary] = []
	for r_idx: int in range(_log_scroll, slice_end):
		visible_rows.append(rows[r_idx])

	for k: int in range(visible_rows.size()):
		var item: Dictionary = visible_rows[visible_rows.size() - 1 - k]
		var ry: float = RetroTheme.MAIN_TOP + 92.0 + float(k) * 21.0
		var col: Color = _log_color(item["cat"] as SimTypes.LogCategory)
		var row_rect: Rect2 = Rect2(510.0, ry - 14.0, 494.0, 19.0)
		if row_rect.has_point(mpos):
			draw_rect(row_rect, Color(0.14, 0.20, 0.24, 0.65), true)
		RetroTheme.txt(self, str(item["row"]), 512.0, ry, 15.0, col)
		_hits.append({"rect": row_rect, "action": "speak_text", "arg": str(item["speak"])})

	var hint_txt: String = Lang.t("Wheel: scroll   Click line: speak", "Molette : défiler   Clic ligne : écouter")
	if _log_scroll > 0:
		hint_txt = ("%s (+%d)" % [hint_txt, _log_scroll])
	RetroTheme.txt(self, hint_txt, 512.0, RetroTheme.MAIN_TOP + 546.0, 14.0, RetroTheme.GREY)


func _log_color(cat: SimTypes.LogCategory) -> Color:
	match cat:
		SimTypes.LogCategory.ALERT:
			return RetroTheme.RED
		SimTypes.LogCategory.RADIO:
			return RetroTheme.CYAN
		SimTypes.LogCategory.WEAPONS:
			return RetroTheme.AMBER
	return RetroTheme.GREEN

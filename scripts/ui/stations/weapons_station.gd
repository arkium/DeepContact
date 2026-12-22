class_name WeaponsStation
extends Control

signal action_requested(action: String, arg: Variant)

var world: SimWorld = null
var _hits: Array[Dictionary] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _gui_input(event: InputEvent) -> void:
	if world == null:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			for h: Dictionary in _hits:
				var r: Rect2 = h["rect"]
				if r.has_point(mb.position):
					var act: String = str(h["action"])
					action_requested.emit(act, h["arg"])
					if act == "tube" and mb.double_click:
						var ti: int = int(h["arg"])
						if world.tubes[ti].state == SimTypes.TubeState.EMPTY:
							action_requested.emit("load", null)
					return


func _draw() -> void:
	_hits.clear()
	if world == null:
		return
	var is_fr: bool = Lang.fr
	var mpos: Vector2 = get_local_mouse_position()

	RetroTheme.bevel(self, 4.0, RetroTheme.MAIN_TOP + 4.0, 1016.0, RetroTheme.MAIN_BOTTOM - RetroTheme.MAIN_TOP - 4.0, RetroTheme.PANEL)
	RetroTheme.txt(self, Lang.t("WEAPONS CONTROL", "CONDUITE DE TIR"), 16.0, RetroTheme.MAIN_TOP + 26.0, 22.0, RetroTheme.AMBER)

	for ti: int in range(4):
		var ty: float = RetroTheme.MAIN_TOP + 40.0 + float(ti) * 70.0
		var sel: bool = (world.selected_tube == ti)
		var tx: float = 16.0
		var tw: float = 700.0
		RetroTheme.inset(self, tx, ty, tw, 60.0)
		if sel:
			draw_rect(Rect2(tx - 2.0, ty - 2.0, tw + 4.0, 64.0), RetroTheme.AMBER, false, 2.0)
		RetroTheme.txt(self, "TUBE %d" % (ti + 1), tx + 10.0, ty + 36.0, 22.0, RetroTheme.AMBER if sel else RetroTheme.TEXT)

		var bx: float = tx + 110.0
		var by: float = ty + 14.0
		var bw: float = 400.0
		var bh: float = 32.0
		draw_rect(Rect2(bx, by, bw, bh), Color(0.18, 0.20, 0.22, 1.0), true)
		draw_rect(Rect2(bx, by, bw, bh), RetroTheme.EDGE_LIGHT, false, 2.0)
		draw_circle(Vector2(bx + bw, by + bh * 0.5), bh * 0.5, Color(0.25, 0.27, 0.30, 1.0))

		var slot: SimTypes.TubeSlot = world.tubes[ti]
		var status_str: String = ""
		var col: Color = RetroTheme.GREY
		if slot.state == SimTypes.TubeState.EMPTY:
			status_str = Lang.t("EMPTY", "VIDE")
			col = RetroTheme.GREY
		elif slot.state == SimTypes.TubeState.LOADING:
			var frac: float = 1.0 - slot.time_left / SimTypes.LOAD_TIME
			_draw_weapon_shape(bx + 6.0, by + 6.0, (bw - 12.0) * frac, slot.kind)
			status_str = Lang.t("LOADING %s %.0fs", "CHARGEMENT %s %.0f s") % [SimTypes.weapon_short(slot.kind, is_fr), ceilf(slot.time_left)]
			col = RetroTheme.AMBER
		else:
			_draw_weapon_shape(bx + 6.0, by + 6.0, bw - 12.0, slot.kind)
			status_str = Lang.t("%s READY", "%s PARÉ") % SimTypes.weapon_short(slot.kind, is_fr)
			col = RetroTheme.GREEN

		RetroTheme.txt(self, status_str, bx + bw + 30.0, ty + 36.0, 20.0, col)
		_hits.append({"rect": Rect2(tx, ty, tw, 60.0), "action": "tube", "arg": ti})

	var btn_y: float = RetroTheme.MAIN_TOP + 324.0
	var btn_defs: Array[Array] = [
		[Rect2(16.0, btn_y, 160.0, 36.0), "MK48 (M)", world.load_choice == SimTypes.WKind.MK48, "choose", SimTypes.WKind.MK48],
		[Rect2(186.0, btn_y, 160.0, 36.0), "HARPOON (N)", world.load_choice == SimTypes.WKind.HARPOON, "choose", SimTypes.WKind.HARPOON],
		[Rect2(356.0, btn_y, 110.0, 36.0), Lang.t("LOAD (L)", "CHARGER (L)"), false, "load", null],
		[Rect2(476.0, btn_y, 110.0, 36.0), Lang.t("FIRE (F)", "FEU (F)"), false, "fire", null],
		[Rect2(596.0, btn_y, 120.0, 36.0), Lang.t("DECOY (D)", "LEURRE (D)"), false, "decoy", null],
	]
	for bdef: Array in btn_defs:
		var r: Rect2 = bdef[0]
		RetroTheme.draw_button(self, r, str(bdef[1]), bool(bdef[2]), mpos)
		_hits.append({"rect": r, "action": str(bdef[3]), "arg": bdef[4]})

	RetroTheme.inset(self, 16.0, btn_y + 46.0, 700.0, 180.0)
	RetroTheme.txt(self, Lang.t("STORES", "SOUTE"), 24.0, btn_y + 66.0, 16.0, RetroTheme.GREY)
	RetroTheme.txt(self, Lang.t("Mk48 torpedoes: %d", "Torpilles Mk48 : %d") % world.mk48_left, 24.0, btn_y + 88.0, 18.0, RetroTheme.TEXT)
	RetroTheme.txt(self, Lang.t("Harpoon missiles: %d", "Missiles Harpoon : %d") % world.harpoon_left, 24.0, btn_y + 110.0, 18.0, RetroTheme.TEXT)
	RetroTheme.txt(self, Lang.t("Noisemakers: %d", "Leurres : %d") % world.decoys_left, 24.0, btn_y + 132.0, 18.0, RetroTheme.TEXT)
	RetroTheme.txt(self, Lang.t("Mk48: 55 kt, 20 nm, wire guided", "Mk48 : 55 nd, 20 MN, filoguidée"), 24.0, btn_y + 160.0, 16.0, RetroTheme.GREY)
	RetroTheme.txt(self, Lang.t("Harpoon: anti-ship missile, 60 nm", "Harpoon : missile antinavire, 60 MN"), 24.0, btn_y + 180.0, 16.0, RetroTheme.GREY)
	RetroTheme.txt(self, Lang.t("Wire parts above 20 kt", "Le fil casse au-delà de 20 nd"), 24.0, btn_y + 200.0, 16.0, RetroTheme.GREY)

	RetroTheme.txt(self, Lang.t("WEAPONS RUNNING", "ARMES EN COURSE"), 320.0, btn_y + 66.0, 16.0, RetroTheme.GREY)
	var p: Vessel = world.player()
	var row: int = 0
	var any_mk48_wire: bool = false
	for wp: Weapon in world.weapons:
		if not wp.player_side or wp.kind == SimTypes.WKind.DECOY:
			continue
		if wp.kind == SimTypes.WKind.MK48 and wp.wire:
			any_mk48_wire = true
		if row >= 6:
			continue
		var st: String = ""
		if wp.homing_type == SimTypes.HomingType.VESSEL:
			st = Lang.t("HOMING", "ACCROCHÉE")
		elif wp.homing_type == SimTypes.HomingType.DECOY:
			st = Lang.t("DECOYED", "LEURRÉE")
		elif wp.seeker_on:
			st = Lang.t("SEARCH", "RECHERCHE")
		else:
			st = Lang.t("RUN", "COURSE")
		var wire_str: String = Lang.t("WIRE", "FIL") if wp.wire else ""
		var d_away: float = SimTypes.dist_nm(p.pos, wp.pos)
		var eta_str: String = ""
		if wp.target >= 0:
			var ci: int = world.contact_of(wp.target)
			if ci >= 0 and world.contacts[ci].range_known:
				var rem_nm: float = SimTypes.dist_nm(wp.pos, world.contacts[ci].est)
				var eta_s: int = roundi(rem_nm / (SimTypes.weapon_speed(wp.kind) * SimTypes.NM_PER_KN_S))
				if eta_s >= 60:
					eta_str = " ~%dm%02d" % [int(eta_s / 60.0), eta_s % 60]
				else:
					eta_str = " ~%ds" % eta_s
		var line_txt: String = (
			"T%d %s %.1f MN %s %s (%.1f MN)%s" if is_fr else "T%d %s %.1fnm %s %s (%.1fnm)%s"
		) % [wp.tube + 1, SimTypes.weapon_short(wp.kind, is_fr), wp.run, st, wire_str, d_away, eta_str]
		RetroTheme.txt(self, line_txt, 320.0, btn_y + 88.0 + float(row) * 18.0, 15.0, RetroTheme.GREEN)
		row += 1
	if row == 0:
		RetroTheme.txt(self, Lang.t("none", "aucune"), 320.0, btn_y + 88.0, 16.0, RetroTheme.DIM_GREEN)
	if any_mk48_wire and p.speed >= 17.0:
		var blink_warn: bool = fmod(float(Time.get_ticks_msec()) / 1000.0 * 3.0, 1.0) < 0.65
		if blink_warn:
			RetroTheme.txt(
				self,
				Lang.t("WARNING: SLOW < 20 KT TO KEEP WIRE!", "ALERTE : RALENTIR < 20 ND POUR LE FIL !"),
				320.0, btn_y + 206.0, 15.0, RetroTheme.RED
			)

	var rx: float = 736.0
	RetroTheme.draw_target_panel(self, world, is_fr, rx, RetroTheme.MAIN_TOP + 40.0)
	if world.target >= 0 and world.target < world.contacts.size():
		var tc: Contact = world.contacts[world.target]
		var tk: SimTypes.Kind = world.vessels[tc.vessel].kind
		if tc.classified and SimTypes.is_neutral(tk):
			RetroTheme.txt(self, Lang.t("NEUTRAL - DO NOT FIRE!", "NEUTRE - NE PAS TIRER !"), rx + 8.0, RetroTheme.MAIN_TOP + 196.0, 15.0, RetroTheme.CYAN)
		elif tc.classified and SimTypes.is_air(tk):
			RetroTheme.txt(self, Lang.t("AIRCRAFT - NO WEAPON LOCK", "AÉRONEF - NON ENGAGEABLE"), rx + 8.0, RetroTheme.MAIN_TOP + 196.0, 15.0, RetroTheme.RED)
	RetroTheme.inset(self, rx, RetroTheme.MAIN_TOP + 230.0, 276.0, 326.0)
	RetroTheme.txt(self, "CONTACTS", rx + 8.0, RetroTheme.MAIN_TOP + 248.0, 16.0, RetroTheme.GREY)
	RetroTheme.draw_contact_rows(self, world, is_fr, rx + 8.0, RetroTheme.MAIN_TOP + 270.0, 260.0, 12, _hits)


func _draw_weapon_shape(x: float, y: float, wlen: float, k: SimTypes.WKind) -> void:
	if wlen < 12.0:
		return
	var c: Color = Color(0.35, 0.40, 0.30, 1.0) if k == SimTypes.WKind.MK48 else Color(0.55, 0.55, 0.60, 1.0)
	draw_rect(Rect2(x, y + 2.0, wlen - 10.0, 16.0), c, true)
	draw_circle(Vector2(x + wlen - 10.0, y + 10.0), 8.0, c)
	draw_rect(Rect2(x, y, 8.0, 20.0), Color(0.2, 0.2, 0.2, 1.0), true)

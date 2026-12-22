class_name SonarStation
extends Control

signal action_requested(action: String, arg: Variant)

var world: SimWorld = null
var _wf_img: Image = null
var _wf_tex: ImageTexture = null
var _hits: Array[Dictionary] = []
var _ping_rect: Rect2 = Rect2(744.0, RetroTheme.MAIN_TOP + 352.0, 268.0, 34.0)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_wf_img = Image.create_empty(360, SimTypes.WATERFALL_ROWS, false, Image.FORMAT_RGBA8)
	_wf_img.fill(Color.BLACK)
	_wf_tex = ImageTexture.create_from_image(_wf_img)


func _gui_input(event: InputEvent) -> void:
	if world == null:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var pos: Vector2 = mb.position
			if _ping_rect.has_point(pos):
				action_requested.emit("ping", null)
				return
			var wf_rect: Rect2 = Rect2(12.0, RetroTheme.MAIN_TOP + 64.0, 720.0, 450.0)
			if wf_rect.has_point(pos):
				var brg_click: float = (pos.x - wf_rect.position.x) / wf_rect.size.x * 360.0
				var best_ci: int = -1
				var best_diff: float = 8.0
				for i: int in range(world.contacts.size()):
					var c: Contact = world.contacts[i]
					if c.sunk or not c.detected:
						continue
					var diff: float = absf(SimTypes.angle_diff(c.bearing, brg_click))
					if diff <= best_diff:
						best_diff = diff
						best_ci = i
				if best_ci >= 0:
					action_requested.emit("contact", best_ci)
					return
			for h: Dictionary in _hits:
				var r: Rect2 = h["rect"]
				if r.has_point(pos):
					action_requested.emit(str(h["action"]), h["arg"])
					return


func _sync_waterfall() -> void:
	if world == null or not world.waterfall_dirty:
		return
	var rows: int = mini(world.waterfall.size(), SimTypes.WATERFALL_ROWS)
	for r: int in range(rows):
		var row: PackedByteArray = world.waterfall[r]
		for b: int in range(360):
			var v: float = float(row[b]) / 255.0
			_wf_img.set_pixel(b, r, Color(v * v * 0.62, v, v * 0.35 + 0.04, 1.0))
	_wf_tex.update(_wf_img)
	world.waterfall_dirty = false


func _draw() -> void:
	_hits.clear()
	if world == null:
		return
	_sync_waterfall()
	var is_fr: bool = Lang.fr
	var mpos: Vector2 = get_local_mouse_position()
	var p: Vessel = world.player()

	RetroTheme.bevel(self, 4.0, RetroTheme.MAIN_TOP + 4.0, 1016.0, RetroTheme.MAIN_BOTTOM - RetroTheme.MAIN_TOP - 4.0, RetroTheme.PANEL)
	RetroTheme.txt(
		self,
		Lang.t("SONAR - PASSIVE BROADBAND WATERFALL", "SONAR - CASCADE PASSIVE LARGE BANDE"),
		16.0, RetroTheme.MAIN_TOP + 26.0, 22.0, RetroTheme.AMBER
	)

	var x: float = 12.0
	var y: float = RetroTheme.MAIN_TOP + 64.0
	var ww: float = 720.0
	var hh: float = 450.0
	RetroTheme.inset(self, x - 4.0, y - 4.0, ww + 8.0, hh + 8.0)
	draw_texture_rect(_wf_tex, Rect2(x, y, ww, hh), false)

	var bx_fn: Callable = func(b: float) -> float: return x + b / 360.0 * ww
	for b: int in range(0, 361, 10):
		var xx: float = float(bx_fn.call(float(b)))
		var is_long: bool = (b % 30 == 0)
		draw_line(Vector2(xx, y - 6.0), Vector2(xx, y - (16.0 if is_long else 10.0)), RetroTheme.TEXT, 1.0)
		if is_long and b < 360:
			RetroTheme.txt_c(self, "%03d" % b, xx, y - 20.0, 14.0, RetroTheme.TEXT)

	var stern: float = SimTypes.wrap360(p.heading + 180.0)
	var b_half: int = int(SimTypes.BAFFLES_HALF)
	for k: int in range(-b_half, b_half + 1):
		var brg_b: float = SimTypes.wrap360(stern + float(k))
		var bxb: float = float(bx_fn.call(brg_b))
		draw_line(Vector2(bxb, y + hh + 4.0), Vector2(bxb + 2.0, y + hh + 4.0), Color(0.6, 0.2, 0.2, 1.0), 4.0)

	var hx: float = float(bx_fn.call(p.heading))
	draw_colored_polygon(
		PackedVector2Array([Vector2(hx, y + hh + 2.0), Vector2(hx - 6.0, y + hh + 12.0), Vector2(hx + 6.0, y + hh + 12.0)]),
		RetroTheme.GREEN
	)
	RetroTheme.txt(self, Lang.t("BAFFLES", "ANGLE MORT"), float(bx_fn.call(stern)) - 24.0, y + hh + 24.0, 14.0, Color(0.8, 0.3, 0.3, 1.0))
	RetroTheme.txt(self, Lang.t("OWN HDG", "NOTRE CAP"), hx - 26.0, y + hh + 24.0, 14.0, RetroTheme.GREEN)

	var wf_labels: Array[Rect2] = []
	for i: int in range(world.contacts.size()):
		var c: Contact = world.contacts[i]
		if c.sunk or not c.detected:
			continue
		var xx: float = float(bx_fn.call(c.bearing))
		var col: Color = RetroTheme.contact_color(c)
		draw_colored_polygon(
			PackedVector2Array([Vector2(xx, y - 2.0), Vector2(xx - 5.0, y - 10.0), Vector2(xx + 5.0, y - 10.0)]),
			col
		)
		if world.target == i:
			draw_rect(Rect2(xx - 8.0, y, 16.0, hh), Color(1.0, 0.72, 0.18, 0.5), false, 1.0)
		var lbl: String = c.name.replace("Sierra ", "S")
		var lw: float = RetroTheme.text_width(lbl, 14.0) + 4.0
		var cands: Array[Vector2] = []
		for k: int in range(6):
			cands.append(Vector2(xx + 5.0, y + 14.0 + float(k) * 14.0))
		var at: Vector2 = RetroTheme.place_label(wf_labels, cands, lw, 13.0)
		RetroTheme.txt(self, lbl, at.x, at.y, 14.0, col)

	var wf_rect: Rect2 = Rect2(x, y, ww, hh)
	if wf_rect.has_point(mpos):
		draw_line(Vector2(mpos.x, y), Vector2(mpos.x, y + hh), Color(1.0, 1.0, 1.0, 0.3), 1.0)
		var brg_cur: float = (mpos.x - x) / ww * 360.0
		var age: int = int((mpos.y - y) / hh * float(SimTypes.WATERFALL_ROWS))
		RetroTheme.txt(
			self,
			(Lang.t("BRG %03.0f  %ds ago", "RLV %03.0f  il y a %d s")) % [brg_cur, age],
			x + 8.0, y + hh - 8.0, 16.0, RetroTheme.TEXT
		)

	RetroTheme.txt(
		self,
		Lang.t(
			"Time flows downward (1 line per second). Bright traces are noise sources.",
			"Le temps descend (1 ligne par seconde). Les traces claires sont des sources de bruit."
		),
		12.0, RetroTheme.MAIN_BOTTOM - 12.0, 16.0, RetroTheme.GREY
	)

	var rx: float = 744.0
	RetroTheme.inset(self, rx, RetroTheme.MAIN_TOP + 40.0, 268.0, 300.0)
	RetroTheme.txt(self, "CONTACTS", rx + 8.0, RetroTheme.MAIN_TOP + 58.0, 16.0, RetroTheme.GREY)
	RetroTheme.draw_contact_rows(self, world, is_fr, rx + 8.0, RetroTheme.MAIN_TOP + 80.0, 252.0, 12, _hits)

	var ping_lbl: String = ("PING (%.0fs)" % ceilf(world.ping_cd)) if world.ping_cd > 0.0 else Lang.t("ACTIVE PING (SPACE)", "PING ACTIF (ESPACE)")
	RetroTheme.draw_button(self, _ping_rect, ping_lbl, false, mpos)

	RetroTheme.inset(self, rx, RetroTheme.MAIN_TOP + 396.0, 268.0, 160.0)
	var thr: float = SimTypes.PLAYER_DT + maxf(p.speed - 10.0, 0.0) * 0.8 + float(maxi(world.sea_state - 1, 0)) * 1.2 + (4.0 if world.local_depth() < 400.0 else 0.0)
	var ldepth: float = world.layer_depth()
	var layer_line: String = (
		Lang.t("Layer %d ft, we are below", "Couche %d pi, nous sommes dessous") % int(ldepth)
	) if p.below_layer(ldepth) else (
		Lang.t("Layer %d ft, we are above", "Couche %d pi, nous sommes dessus") % int(ldepth)
	)
	var info_lines: Array[Array] = [
		[Lang.t("Own noise: %.0f dB", "Notre bruit : %.0f dB") % p.noise(world.periscope_up), RetroTheme.RED if p.cavitating() else RetroTheme.TEXT],
		[Lang.t("Threshold: %.0f (Sea %d)", "Seuil : %.0f (Mer %d)") % [thr, world.sea_state], RetroTheme.TEXT],
		[Lang.t("Flow noise is deafening sonar", "Le bruit d'écoulement assourdit") if p.speed > 10.0 else Lang.t("Sonar conditions good", "Bonnes conditions sonar"), RetroTheme.AMBER if p.speed > 10.0 else RetroTheme.GREEN],
		[layer_line, RetroTheme.CYAN],
		[Lang.t("Bottom: %.0f ft | Terrain: %d", "Fond : %.0f pi | Relief : %d") % [world.local_depth(), world.terrain_echoes.size()], RetroTheme.TEXT],
		[Lang.t("Ping: range on all, but alerts", "Ping : distance de tous, mais"), RetroTheme.GREY],
		[Lang.t("enemies within 25 nm", "alerte l'ennemi à 25 MN"), RetroTheme.GREY],
	]
	for i: int in range(info_lines.size()):
		RetroTheme.txt(self, str(info_lines[i][0]), rx + 8.0, RetroTheme.MAIN_TOP + 418.0 + float(i) * 20.0, 16.0, info_lines[i][1] as Color)

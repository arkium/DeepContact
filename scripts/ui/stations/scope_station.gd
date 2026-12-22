class_name ScopeStation
extends Control

signal action_requested(action: String, arg: Variant)

var world: SimWorld = null
var _dragging: bool = false
var _last_drag_x: float = 0.0
var _total_drag: float = 0.0
var _ship_hits: Array[Dictionary] = []
var _hits: Array[Dictionary] = []
var stadimeter_open: bool = false
var _stadi_px: float = 28.0
var _stadi_kind: SimTypes.Kind = SimTypes.Kind.FREIGHTER
var _toggle_rect: Rect2 = Rect2(752.0, RetroTheme.MAIN_TOP + 44.0, 120.0, 28.0)
var _zoom_rect: Rect2 = Rect2(880.0, RetroTheme.MAIN_TOP + 44.0, 120.0, 28.0)
var _esm_rect: Rect2 = Rect2(752.0, RetroTheme.MAIN_TOP + 78.0, 120.0, 28.0)
var _radar_rect: Rect2 = Rect2(880.0, RetroTheme.MAIN_TOP + 78.0, 120.0, 28.0)
var _stadi_rect: Rect2 = Rect2(752.0, RetroTheme.MAIN_TOP + 112.0, 248.0, 26.0)
var _circle_center: Vector2 = Vector2(370.0, 312.0)
var _circle_r: float = 250.0


func toggle_stadimeter() -> void:
	stadimeter_open = not stadimeter_open
	queue_redraw()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _gui_input(event: InputEvent) -> void:
	if world == null:
		return
	var usable: bool = world.periscope_up and world.player().depth <= SimTypes.SCOPE_MAX_DEPTH
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if stadimeter_open and usable and mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_stadi_px = clampf(_stadi_px + 2.0, 6.0, 120.0)
				queue_redraw()
				return
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_stadi_px = clampf(_stadi_px - 2.0, 6.0, 120.0)
				queue_redraw()
				return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if _toggle_rect.has_point(mb.position):
					action_requested.emit("scope", null)
					return
				if _zoom_rect.has_point(mb.position):
					action_requested.emit("scope_zoom", null)
					return
				if _esm_rect.has_point(mb.position):
					action_requested.emit("esm", null)
					return
				if _radar_rect.has_point(mb.position):
					action_requested.emit("radar", null)
					return
				if _stadi_rect.has_point(mb.position):
					toggle_stadimeter()
					return
				for h: Dictionary in _hits:
					var hr: Rect2 = h["rect"]
					if hr.has_point(mb.position):
						var act: String = str(h["action"])
						if act == "stadi_step":
							_stadi_px = clampf(_stadi_px + float(h["arg"]), 6.0, 120.0)
							queue_redraw()
						elif act == "stadi_class":
							var kinds: Array[SimTypes.Kind] = [SimTypes.Kind.FREIGHTER, SimTypes.Kind.FRIGATE, SimTypes.Kind.NEUTRAL]
							var idx: int = kinds.find(_stadi_kind)
							_stadi_kind = kinds[(idx + 1) % kinds.size()]
							queue_redraw()
						else:
							action_requested.emit(act, h["arg"])
						return
				if usable and mb.position.distance_to(_circle_center) <= _circle_r:
					_dragging = true
					_last_drag_x = mb.position.x
					_total_drag = 0.0
			else:
				if _dragging and _total_drag < 5.0 and usable:
					for sh: Dictionary in _ship_hits:
						var sr: Rect2 = sh["rect"]
						if sr.has_point(mb.position):
							var ci: int = world.contact_of(int(sh["vessel"]))
							if ci >= 0:
								action_requested.emit("contact", ci)
							break
				_dragging = false
	elif event is InputEventMouseMotion and _dragging:
		var mm: InputEventMouseMotion = event
		var dx: float = mm.position.x - _last_drag_x
		_total_drag += absf(dx)
		if absf(dx) > 0.01:
			var k: float = 0.04 if world.scope_zoom else 0.14
			action_requested.emit("scope_turn", dx * k)
			_last_drag_x = mm.position.x


func _draw() -> void:
	_ship_hits.clear()
	_hits.clear()
	if world == null:
		return
	var is_fr: bool = Lang.fr
	var mpos: Vector2 = get_local_mouse_position()
	var p: Vessel = world.player()

	draw_rect(Rect2(0.0, RetroTheme.MAIN_TOP, RetroTheme.W, RetroTheme.MAIN_BOTTOM - RetroTheme.MAIN_TOP + 4.0), Color(0.05, 0.05, 0.06, 1.0), true)

	var cx: float = _circle_center.x
	var cy: float = _circle_center.y
	var r: float = _circle_r
	var usable: bool = world.periscope_up and p.depth <= SimTypes.SCOPE_MAX_DEPTH
	var tm: float = float(Time.get_ticks_msec()) / 1000.0
	var light: float = world.light_factor()

	if usable:
		var fov: float = 10.0 if world.scope_zoom else 40.0
		var swell_amp: float = 2.0 + float(world.sea_state) * 1.6
		var swell: float = sin(tm * (0.9 + float(world.sea_state) * 0.15)) * swell_amp
		var exp_shake: float = 0.0
		for e: SimTypes.Explosion in world.explosions:
			if e.t < 2.5 and SimTypes.dist_nm(p.pos, e.pos) < 14.0:
				exp_shake += sin(tm * 42.0) * (1.0 - e.t / 2.5) * 4.0
		var horizon: float = cy + swell + exp_shake
		var dusk: float = clampf(1.0 - absf(light - 0.62) * 3.0, 0.0, 1.0)
		var fog_col: Color = Color(0.45 * light, 0.48 * light, 0.52 * light, 1.0)
		var yy: float = cy - r
		while yy < cy + r:
			var h: float = 3.0
			var dyc: float = absf(yy + h * 0.5 - cy)
			var half: float = sqrt(maxf(r * r - dyc * dyc, 0.0))
			var col: Color
			if yy < horizon:
				var kt: float = (yy - (cy - r)) / maxf(horizon - (cy - r), 1.0)
				col = Color((0.35 + 0.35 * kt + 0.25 * dusk * kt) * light, (0.50 + 0.30 * kt - 0.05 * dusk) * light, (0.70 + 0.15 * kt - 0.15 * dusk) * light, 1.0)
				col = col.lerp(fog_col, world.fog * kt * 0.75)
			else:
				var kt: float = (yy - horizon) / maxf(cy + r - horizon, 1.0)
				col = Color((0.08 - 0.05 * kt) * light, (0.22 - 0.12 * kt) * light, (0.32 - 0.15 * kt) * light, 1.0)
				col = col.lerp(fog_col, world.fog * (1.0 - kt) * 0.55)
			draw_rect(Rect2(cx - half, yy, half * 2.0, h), col, true)
			yy += h

		var wave_step: float = maxf(24.0, 44.0 - float(world.sea_state) * 4.0)
		for k: int in range(18):
			var wy: float = horizon + 6.0 + float(k * k) * 0.8
			if wy > cy + r - 6.0:
				break
			var dyc: float = absf(wy - cy)
			var half: float = sqrt(maxf(r * r - dyc * dyc, 0.0))
			var off: float = fposmod(sin(tm * 0.7 + float(k) * 1.3) * 20.0 + world.scope_bearing * 3.0, wave_step)
			var xx: float = cx - half + off
			while xx < cx + half - 12.0:
				draw_line(Vector2(xx, wy), Vector2(xx + 10.0 + float(k), wy), Color(0.45 * light, 0.60 * light, 0.70 * light, 0.35), 1.0 + float(world.sea_state) * 0.2)
				xx += wave_step

		# Distant islands on the horizon
		for isl: Dictionary in world.bathymetry.islands:
			var ipos: Vector2 = Vector2(float(isl["x"]), float(isl["y"]))
			var irad: float = float(isl["r"])
			var idist: float = maxf(SimTypes.dist_nm(p.pos, ipos) - irad, 0.5)
			if idist > 22.0:
				continue
			var ibrg: float = SimTypes.bearing(p.pos, ipos)
			var idiff: float = SimTypes.angle_diff(world.scope_bearing, ibrg)
			var ang_w: float = rad_to_deg(atan2(irad, idist))
			if absf(idiff) > fov * 0.5 + ang_w:
				continue
			var isx: float = cx + idiff / (fov * 0.5) * r
			var iw: float = maxf((ang_w * 2.0 / fov) * r, 14.0)
			var ih: float = clampf((60.0 / idist) * (40.0 / fov), 6.0, 42.0)
			var icol: Color = Color(0.14 * light, 0.18 * light, 0.13 * light, 1.0).lerp(fog_col, clampf(world.fog * 0.8 + idist / 30.0, 0.0, 0.85))
			_draw_island_ridge(isx, horizon, iw, ih, icol)

		var vis_max: float = world.visual_range_nm(world.scope_zoom)
		var ships: Array[Array] = []
		for j: int in range(1, world.vessels.size()):
			var v: Vessel = world.vessels[j]
			if not SimTypes.is_sub(v.kind) and (v.alive or v.sink_t < 120.0):
				var d: float = SimTypes.dist_nm(p.pos, v.pos)
				if d < vis_max * 1.4 and not world.bathymetry.line_of_sight_blocked(p.pos, v.pos):
					ships.append([d, j])
		ships.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))

		for item: Array in ships:
			var d: float = float(item[0])
			var j: int = int(item[1])
			var v: Vessel = world.vessels[j]
			var brg: float = SimTypes.bearing(p.pos, v.pos)
			var a: float = SimTypes.angle_diff(world.scope_bearing, brg)
			if absf(a) > fov * 0.5 + 10.0:
				continue
			var sx: float = cx + a / (fov * 0.5) * r
			var size_px: float = (300.0 / maxf(d, 0.3)) * (40.0 / fov)
			var aspect: float = SimTypes.angle_diff(brg + 180.0, v.heading)
			_draw_ship_silhouette(sx, horizon, size_px, v.kind, aspect, v.sink_t, v.alive, light, d, fog_col)
			var slen: float = size_px * (0.25 + 0.75 * absf(sin(deg_to_rad(aspect))))
			var sh: float = size_px * 0.12
			var hit_rect: Rect2 = Rect2(sx - slen * 0.5 - 6.0, horizon - sh * 4.5 - 6.0, slen + 12.0, sh * 5.0 + 12.0)
			if Vector2(sx, horizon).distance_to(_circle_center) < r - 8.0:
				_ship_hits.append({"rect": hit_rect, "vessel": j})
				if world.target >= 0 and world.target < world.contacts.size() and world.contacts[world.target].vessel == j:
					var tc: Contact = world.contacts[world.target]
					var tag_y: float = maxf(horizon - sh * 4.2 - 14.0, cy - r + 26.0)
					RetroTheme.txt_c(self, "%s (%.1f %s)" % [tc.name, d, RetroTheme.nm(is_fr)], sx, tag_y, 14.0, RetroTheme.AMBER)
					draw_colored_polygon(
						PackedVector2Array([Vector2(sx, tag_y + 10.0), Vector2(sx - 5.0, tag_y + 3.0), Vector2(sx + 5.0, tag_y + 3.0)]),
						RetroTheme.AMBER
					)

		for e: SimTypes.Explosion in world.explosions:
			var brg: float = SimTypes.bearing(p.pos, e.pos)
			var a: float = SimTypes.angle_diff(world.scope_bearing, brg)
			var d: float = SimTypes.dist_nm(p.pos, e.pos)
			if absf(a) < fov * 0.5 and e.t < 8.0 and d < 14.0:
				var sx: float = cx + a / (fov * 0.5) * r
				var s_px: float = 60.0 / maxf(d, 0.3) * (40.0 / fov)
				draw_circle(Vector2(sx, horizon - s_px * 0.3), s_px * (0.3 + e.t * 0.1), Color(1.0, 0.85, 0.5, (1.0 - e.t / 8.0) * 0.8))
				draw_circle(Vector2(sx, horizon - s_px * 0.6), s_px * (0.2 + e.t * 0.08), Color(0.3, 0.3, 0.3, (1.0 - e.t / 8.0) * 0.6))

		var ret: Color = Color(0.0, 0.0, 0.0, 0.85) if light > 0.45 else Color(0.35, 0.90, 0.45, 0.55)
		draw_line(Vector2(cx - r, horizon), Vector2(cx + r, horizon), ret, 1.0)
		draw_line(Vector2(cx, cy - r), Vector2(cx, cy + r), ret, 1.0)
		for k: int in range(-4, 5):
			if k == 0:
				continue
			var xx: float = cx + float(k) * r / 5.0
			draw_line(Vector2(xx, horizon - 6.0), Vector2(xx, horizon + 6.0), ret, 1.0)
			var yy_t: float = horizon + float(k) * r / 5.0
			draw_line(Vector2(cx - 6.0, yy_t), Vector2(cx + 6.0, yy_t), ret, 1.0)

		if stadimeter_open:
			var sy_top: float = horizon - _stadi_px
			draw_line(Vector2(cx - 80.0, sy_top), Vector2(cx + 80.0, sy_top), RetroTheme.AMBER, 1.5)
			draw_line(Vector2(cx - 50.0, horizon), Vector2(cx + 50.0, horizon), RetroTheme.AMBER, 1.5)
	else:
		draw_circle(_circle_center, r, Color(0.02, 0.02, 0.03, 1.0))
		var msg: String = (
			Lang.t("TOO DEEP - COME TO %d FT", "TROP PROFOND - REMONTEZ À %d PI") % int(SimTypes.PERISCOPE_DEPTH)
		) if p.depth > SimTypes.SCOPE_MAX_DEPTH else Lang.t("PERISCOPE DOWN - PRESS P", "PÉRISCOPE RENTRÉ - APPUYEZ SUR P")
		RetroTheme.txt_c(self, msg, cx, cy, 24.0, RetroTheme.AMBER)
		RetroTheme.txt_c(
			self,
			Lang.t("Current depth %.0f ft", "Immersion actuelle %.0f pi") % p.depth,
			cx, cy + 30.0, 18.0, RetroTheme.GREY
		)

	for k: int in range(16):
		var g: float = 0.02 + float(k) * 0.008
		draw_arc(_circle_center, r + float(k) * 2.0, 0.0, TAU, 72, Color(g, g, g + 0.01, 1.0), 2.5)

	RetroTheme.txt_c(self, Lang.t("BEARING %03.0f", "RELÈVEMENT %03.0f") % world.scope_bearing, cx, RetroTheme.MAIN_TOP + 24.0, 22.0, RetroTheme.AMBER)
	var rel: float = SimTypes.angle_diff(p.heading, world.scope_bearing)
	RetroTheme.txt_c(self, Lang.t("RELATIVE %+.0f", "GISEMENT %+.0f") % rel, cx, RetroTheme.MAIN_BOTTOM - 4.0, 18.0, RetroTheme.GREY)

	var rx: float = 744.0
	RetroTheme.bevel(self, rx, RetroTheme.MAIN_TOP + 10.0, 268.0, 546.0, RetroTheme.PANEL)
	RetroTheme.txt(self, Lang.t("PERISCOPE & MASTS", "PÉRISCOPE & MÂTS"), rx + 10.0, RetroTheme.MAIN_TOP + 34.0, 19.0, RetroTheme.AMBER)
	RetroTheme.draw_button(
		self, _toggle_rect,
		Lang.t("LOWER (P)", "RENTRER (P)") if world.periscope_up else Lang.t("RAISE (P)", "HISSER (P)"),
		world.periscope_up, mpos
	)
	RetroTheme.draw_button(
		self, _zoom_rect,
		"ZOOM 6x (Z)" if world.scope_zoom else "ZOOM 1.5x (Z)",
		world.scope_zoom, mpos
	)
	RetroTheme.draw_button(self, _esm_rect, "ESM (X)", world.esm_up, mpos)
	RetroTheme.draw_button(self, _radar_rect, "RADAR (R)", world.radar_up, mpos)
	RetroTheme.draw_button(
		self, _stadi_rect,
		Lang.t("STADIMETER ON (G)", "STADIMÈTRE ACTIF (G)") if stadimeter_open else Lang.t("STADIMETER (G)", "STADIMÈTRE (G)"),
		stadimeter_open, mpos
	)

	if stadimeter_open:
		var est_nm: float = _stadimeter_distance_nm()
		RetroTheme.inset(self, rx + 8.0, RetroTheme.MAIN_TOP + 144.0, 252.0, 148.0)
		RetroTheme.txt(self, Lang.t("STADIMETER RANGEFINDER", "TÉLÉMÈTRE STADIMÉTRIQUE"), rx + 14.0, RetroTheme.MAIN_TOP + 162.0, 14.0, RetroTheme.AMBER)
		var mast_lbl: String = "%s (%d %s)" % [SimTypes.short_name(_stadi_kind, is_fr), int(SimTypes.mast_height_ft(_stadi_kind)), RetroTheme.ft(is_fr)]
		var cls_rect: Rect2 = Rect2(rx + 14.0, RetroTheme.MAIN_TOP + 170.0, 240.0, 24.0)
		RetroTheme.draw_button(self, cls_rect, mast_lbl, false, mpos)
		_hits.append({"rect": cls_rect, "action": "stadi_class", "arg": null})

		var minus_rect: Rect2 = Rect2(rx + 14.0, RetroTheme.MAIN_TOP + 202.0, 56.0, 26.0)
		var plus_rect: Rect2 = Rect2(rx + 198.0, RetroTheme.MAIN_TOP + 202.0, 56.0, 26.0)
		RetroTheme.draw_button(self, minus_rect, "- H", false, mpos)
		RetroTheme.draw_button(self, plus_rect, "+ H", false, mpos)
		_hits.append({"rect": minus_rect, "action": "stadi_step", "arg": -3.0})
		_hits.append({"rect": plus_rect, "action": "stadi_step", "arg": 3.0})
		RetroTheme.txt_c(self, "%.1f %s" % [est_nm, RetroTheme.nm(is_fr)], rx + 134.0, RetroTheme.MAIN_TOP + 221.0, 19.0, RetroTheme.CYAN)

		var mark_rect: Rect2 = Rect2(rx + 14.0, RetroTheme.MAIN_TOP + 236.0, 240.0, 26.0)
		RetroTheme.draw_button(self, mark_rect, Lang.t("SET RANGE ON TARGET", "VALIDER DISTANCE"), usable, mpos)
		_hits.append({"rect": mark_rect, "action": "stadimeter_mark", "arg": est_nm})
		RetroTheme.txt(self, Lang.t("Wheel or +/-: align masthead", "Molette ou +/- : aligner le mât"), rx + 14.0, RetroTheme.MAIN_TOP + 280.0, 13.0, RetroTheme.GREY)
	else:
		var ch: int = int(world.clock_hours)
		var cm: int = int((world.clock_hours - float(ch)) * 60.0)
		var esm_line: String = Lang.t("ESM: %d emitter(s)", "ESM : %d émetteur(s)") % world.esm_signals.size() if world.esm_up else Lang.t("ESM: mast lowered", "ESM : mât rentré")
		var info: Array[Array] = [
			[Lang.t("Depth %.0f ft  |  Speed %.0f kt", "Imm. %.0f pi  |  Vit. %.0f nd") % [p.depth, p.speed], RetroTheme.TEXT],
			[Lang.t("Time %02d:%02d | Sea %d | Fog %.0f%%", "Heure %02d:%02d | Mer %d | Brume %.0f%%") % [ch, cm, world.sea_state, world.fog * 100.0], RetroTheme.CYAN],
			[esm_line, RetroTheme.CYAN if world.esm_up else RetroTheme.GREY],
			[Lang.t("Vis range: %.1f nm", "Portée optique : %.1f MN") % world.visual_range_nm(world.scope_zoom), RetroTheme.TEXT],
			[Lang.t("Q/E or drag: turn scope", "Q/E ou glisser : tourner"), RetroTheme.GREY],
			[Lang.t("Click ship in view to target", "Cliquer un navire pour cibler"), RetroTheme.GREY],
			[Lang.t("Radar alerts enemy warships!", "Le radar trahit votre position !"), RetroTheme.AMBER if world.radar_up else RetroTheme.GREY],
		]
		for i: int in range(info.size()):
			RetroTheme.txt(
				self, str(info[i][0]), rx + 10.0, RetroTheme.MAIN_TOP + 160.0 + float(i) * 19.0,
				15.0, info[i][1] as Color
			)
	RetroTheme.draw_target_panel(self, world, is_fr, rx, RetroTheme.MAIN_TOP + 300.0)


func _stadimeter_distance_nm() -> float:
	var fov_rad: float = deg_to_rad(10.0 if world.scope_zoom else 40.0)
	var ang_rad: float = (_stadi_px / (_circle_r * 2.0)) * fov_rad
	var mast_ft: float = SimTypes.mast_height_ft(_stadi_kind)
	var dist_ft: float = mast_ft / maxf(tan(ang_rad), 0.0005)
	return clampf(dist_ft / 6076.12, 0.2, 20.0)


func _draw_island_ridge(sx: float, horizon: float, iw: float, ih: float, col: Color) -> void:
	var x0: float = sx - iw * 0.5
	var step: float = maxf(iw / 20.0, 2.0)
	var xx: float = x0
	while xx < sx + iw * 0.5:
		var sw: float = minf(step, sx + iw * 0.5 - xx)
		var u: float = clampf(absf((xx + sw * 0.5 - sx) / maxf(iw * 0.5, 1.0)), 0.0, 1.0)
		var ch: float = ih * (1.0 - u * u)
		if ch >= 1.5:
			var mid: Vector2 = Vector2(xx + sw * 0.5, horizon - ch * 0.5)
			if mid.distance_to(_circle_center) < _circle_r - 2.0:
				draw_rect(Rect2(xx, horizon - ch, sw + 0.5, ch), col, true)
		xx += step


func _draw_ship_silhouette(sx: float, horizon: float, size_px: float, kind: SimTypes.Kind, aspect: float, sink_t: float, alive: bool, light: float, dist_nm: float, fog_col: Color) -> void:
	var slen: float = size_px * (0.25 + 0.75 * absf(sin(deg_to_rad(aspect))))
	var h: float = size_px * 0.12
	var sink: float = 0.0 if alive else minf(sink_t / 60.0, 1.0) * h * 3.0
	var base: float = horizon + sink
	var fade: float = clampf(world.fog * 0.6 + dist_nm / 18.0, 0.0, 0.82)
	var col: Color = Color(0.14 * light, 0.16 * light, 0.19 * light, 1.0).lerp(fog_col, fade)
	var cx: float = _circle_center.x
	var cy: float = _circle_center.y
	var r: float = _circle_r

	var draw_clipped_rect: Callable = func(x: float, y: float, w: float, hh: float, rc: Color) -> void:
		var xx: float = x
		var step: float = maxf(w / 12.0, 1.0)
		while xx < x + w:
			var sw: float = minf(step, x + w - xx)
			var mid: Vector2 = Vector2(xx + sw * 0.5, y + hh * 0.5)
			if mid.distance_to(Vector2(cx, cy)) < r - 2.0:
				draw_rect(Rect2(xx, y, sw, hh), rc, true)
			xx += step

	var facing_right: bool = aspect > 0.0
	var x0: float = sx - slen * 0.5
	if kind == SimTypes.Kind.HELICOPTER:
		var hy: float = horizon - maxf(h * 2.4, 18.0)
		var body_w: float = maxf(slen * 0.45, 14.0)
		var body_h: float = maxf(h * 0.7, 5.0)
		draw_clipped_rect.call(sx - body_w * 0.5, hy, body_w, body_h, col)
		draw_clipped_rect.call(sx - body_w * 0.9, hy - body_h * 0.4, body_w * 1.8, maxf(body_h * 0.25, 1.5), col)
		if light < 0.6 and Vector2(sx, hy).distance_to(Vector2(cx, cy)) < r - 4.0:
			draw_circle(Vector2(sx, hy), 2.5, RetroTheme.RED)
		return
	elif kind == SimTypes.Kind.FREIGHTER or kind == SimTypes.Kind.NEUTRAL:
		var hull_col: Color = Color(0.24 * light, 0.22 * light, 0.20 * light, 1.0).lerp(fog_col, fade) if kind == SimTypes.Kind.NEUTRAL else col
		draw_clipped_rect.call(x0, base - h, slen, minf(h, maxf(base - (base - h), 1.0)), hull_col)
		var sup_x: float = (x0 + slen * 0.08) if facing_right else (x0 + slen * 0.72)
		var sup_col: Color = Color(0.32 * light, 0.34 * light, 0.36 * light, 1.0).lerp(fog_col, fade) if kind == SimTypes.Kind.NEUTRAL else col
		draw_clipped_rect.call(sup_x, base - h * 2.6, slen * 0.2, h * 1.6, sup_col)
		draw_clipped_rect.call(sup_x + slen * 0.07, base - h * 3.4, slen * 0.05, h * 0.8, sup_col)
		for k: float in [0.35, 0.55]:
			draw_clipped_rect.call(x0 + slen * k, base - h * 3.0, maxf(slen * 0.012, 1.0), h * 2.0, sup_col)
	else:
		draw_clipped_rect.call(x0, base - h * 0.8, slen, h * 0.8, col)
		draw_clipped_rect.call(x0 + slen * 0.35, base - h * 2.0, slen * 0.25, h * 1.2, col)
		draw_clipped_rect.call(x0 + slen * 0.45, base - h * 3.6, maxf(slen * 0.02, 1.0), h * 1.6, col)
		var gun_x: float = (x0 + slen * 0.78) if facing_right else (x0 + slen * 0.12)
		draw_clipped_rect.call(gun_x, base - h * 1.3, slen * 0.08, h * 0.5, col)

	if light < 0.65 and alive and Vector2(sx, base - h * 2.0).distance_to(Vector2(cx, cy)) < r - 4.0:
		draw_circle(Vector2(sx, base - h * 3.4), 2.2, Color(1.0, 0.95, 0.75, 0.9))
		draw_circle(Vector2(x0 + slen * 0.85, base - h), 2.0, RetroTheme.GREEN if facing_right else RetroTheme.RED)

	if not alive and sink_t < 90.0 and Vector2(sx, base - h * 3.0).distance_to(Vector2(cx, cy)) < r - 2.0:
		var a: float = 1.0 - sink_t / 90.0
		draw_circle(Vector2(sx, base - h * 2.0), h * 2.0, Color(1.0, 0.5, 0.1, a * 0.7))
		draw_circle(Vector2(sx + h, base - h * 5.0), h * 3.0, Color(0.2, 0.2, 0.2, a * 0.6))

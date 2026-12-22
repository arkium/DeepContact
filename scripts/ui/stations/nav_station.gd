class_name NavStation
extends Control

signal action_requested(action: String, arg: Variant)

var world: SimWorld = null
var zoom: int = 3
var _hits: Array[Dictionary] = []
var _chart_rect: Rect2 = Rect2(10.0, RetroTheme.MAIN_TOP + 10.0, 724.0, RetroTheme.MAIN_BOTTOM - RetroTheme.MAIN_TOP - 20.0)
var _zoom_in_rect: Rect2 = Rect2(744.0, RetroTheme.MAIN_TOP + 64.0, 128.0, 30.0)
var _zoom_out_rect: Rect2 = Rect2(884.0, RetroTheme.MAIN_TOP + 64.0, 128.0, 30.0)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _gui_input(event: InputEvent) -> void:
	if world == null:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP and _chart_rect.has_point(mb.position):
				action_requested.emit("zoom", -1)
				return
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and _chart_rect.has_point(mb.position):
				action_requested.emit("zoom", 1)
				return
			elif mb.button_index == MOUSE_BUTTON_RIGHT and _chart_rect.has_point(mb.position):
				var p: Vessel = world.player()
				var cx: float = _chart_rect.position.x + _chart_rect.size.x * 0.5
				var cy: float = _chart_rect.position.y + _chart_rect.size.y * 0.5
				var rng_nm: float = RetroTheme.ZOOMS[clampi(zoom, 0, RetroTheme.ZOOMS.size() - 1)]
				var scale_px: float = (_chart_rect.size.y * 0.5) / rng_nm
				var world_pt: Vector2 = Vector2(p.pos.x + (mb.position.x - cx) / scale_px, p.pos.y - (mb.position.y - cy) / scale_px)
				action_requested.emit("order_heading", roundf(SimTypes.bearing(p.pos, world_pt)))
				return
			elif mb.button_index == MOUSE_BUTTON_LEFT:
				if _zoom_in_rect.has_point(mb.position):
					action_requested.emit("zoom", -1)
					return
				if _zoom_out_rect.has_point(mb.position):
					action_requested.emit("zoom", 1)
					return
				for h: Dictionary in _hits:
					var r: Rect2 = h["rect"]
					if r.has_point(mb.position):
						action_requested.emit(str(h["action"]), h["arg"])
						return


func _draw() -> void:
	_hits.clear()
	if world == null:
		return
	var is_fr: bool = Lang.fr
	var mpos: Vector2 = get_local_mouse_position()
	var p: Vessel = world.player()

	RetroTheme.bevel(self, 4.0, RetroTheme.MAIN_TOP + 4.0, 1016.0, RetroTheme.MAIN_BOTTOM - RetroTheme.MAIN_TOP - 4.0, RetroTheme.PANEL)

	var x: float = _chart_rect.position.x
	var y: float = _chart_rect.position.y
	var ww: float = _chart_rect.size.x
	var hh: float = _chart_rect.size.y
	draw_rect(_chart_rect, Color(0.03, 0.10, 0.20, 1.0), true)

	var cx: float = x + ww * 0.5
	var cy: float = y + hh * 0.5
	var rng_nm: float = RetroTheme.ZOOMS[clampi(zoom, 0, RetroTheme.ZOOMS.size() - 1)]
	var scale_px: float = (hh * 0.5) / rng_nm
	var to_s: Callable = func(pt: Vector2) -> Vector2:
		return Vector2(cx + (pt.x - p.pos.x) * scale_px, cy - (pt.y - p.pos.y) * scale_px)
	var inside: Callable = func(v: Vector2) -> bool:
		return v.x > x and v.x < x + ww and v.y > y and v.y < y + hh

	var step: float = 10.0
	if rng_nm <= 1.0:
		step = 0.25
	elif rng_nm <= 2.5:
		step = 0.5
	elif rng_nm <= 5.0:
		step = 1.0
	elif rng_nm <= 10.0:
		step = 2.0
	elif rng_nm <= 20.0:
		step = 5.0

	var gx0: int = floori((p.pos.x - rng_nm * 1.5) / step)
	var gx1: int = ceili((p.pos.x + rng_nm * 1.5) / step)
	for g: int in range(gx0, gx1 + 1):
		var sx: float = cx + (float(g) * step - p.pos.x) * scale_px
		if sx > x and sx < x + ww:
			draw_line(Vector2(sx, y), Vector2(sx, y + hh), Color(0.1, 0.2, 0.3, 1.0), 1.0)

	var gy0: int = floori((p.pos.y - rng_nm * 1.2) / step)
	var gy1: int = ceili((p.pos.y + rng_nm * 1.2) / step)
	for g: int in range(gy0, gy1 + 1):
		var sy: float = cy - (float(g) * step - p.pos.y) * scale_px
		if sy > y and sy < y + hh:
			draw_line(Vector2(x, sy), Vector2(x + ww, sy), Color(0.1, 0.2, 0.3, 1.0), 1.0)

	for k: int in range(1, 3):
		draw_arc(Vector2(cx, cy), hh / 4.0 * float(k), 0.0, TAU, 64, Color(0.2, 0.4, 0.5, 0.5), 1.0)

	# Bathymetry: seamounts and islands
	for sm: Dictionary in world.bathymetry.seamounts:
		var sm_pos: Vector2 = to_s.call(Vector2(float(sm["x"]), float(sm["y"])))
		var sm_r: float = float(sm["r"]) * scale_px
		if sm_pos.x + sm_r * 2.0 > x and sm_pos.x - sm_r * 2.0 < x + ww and sm_pos.y + sm_r * 2.0 > y and sm_pos.y - sm_r * 2.0 < y + hh:
			draw_circle(sm_pos, minf(sm_r * 1.4, hh * 0.45), Color(0.05, 0.16, 0.28, 0.45))
			draw_arc(sm_pos, minf(sm_r, hh * 0.35), 0.0, TAU, 32, Color(0.22, 0.48, 0.65, 0.45), 1.0)
			if inside.call(sm_pos):
				RetroTheme.txt_c(self, "%.0f" % float(sm["peak_depth"]), sm_pos.x, sm_pos.y + 4.0, 12.0, Color(0.45, 0.72, 0.85, 0.75))

	for isl: Dictionary in world.bathymetry.islands:
		var isl_pos: Vector2 = to_s.call(Vector2(float(isl["x"]), float(isl["y"])))
		var isl_r: float = float(isl["r"]) * scale_px
		if isl_pos.x + isl_r * 1.6 > x and isl_pos.x - isl_r * 1.6 < x + ww and isl_pos.y + isl_r * 1.6 > y and isl_pos.y - isl_r * 1.6 < y + hh:
			draw_circle(isl_pos, minf(isl_r * 1.35, hh * 0.5), Color(0.06, 0.18, 0.28, 0.5))
			draw_circle(isl_pos, minf(isl_r, hh * 0.45), Color(0.18, 0.24, 0.14, 0.92))
			draw_arc(isl_pos, minf(isl_r, hh * 0.45), 0.0, TAU, 36, Color(0.45, 0.54, 0.34, 0.85), 1.5)
			if inside.call(isl_pos):
				var iname: String = str(isl["name_fr"] if is_fr else isl["name_en"])
				RetroTheme.txt_c(self, iname, isl_pos.x, isl_pos.y + 4.0, 13.0, Color(0.78, 0.84, 0.65, 0.9))

	# Surface radar sweep animation
	if world.radar_up and p.depth <= SimTypes.SCOPE_MAX_DEPTH:
		var sweep_ang: float = fposmod(float(Time.get_ticks_msec()) / 1000.0 * 90.0, 360.0)
		var r_rad: float = minf(SimTypes.RADAR_RANGE * scale_px, hh * 0.48)
		draw_arc(Vector2(cx, cy), r_rad, 0.0, TAU, 64, Color(0.25, 0.9, 0.4, 0.22), 1.0)
		draw_line(Vector2(cx, cy), RetroTheme.polar(cx, cy, r_rad, sweep_ang), Color(0.30, 1.0, 0.45, 0.45), 1.5)

	# ESM bearing lines
	if world.esm_up and p.depth <= SimTypes.SCOPE_MAX_DEPTH:
		for sig: Dictionary in world.esm_signals:
			var s_brg: float = float(sig["bearing"])
			var s_end: Vector2 = RetroTheme.polar(cx, cy, hh * 0.48, s_brg)
			draw_line(Vector2(cx, cy), s_end, Color(0.35, 0.90, 1.0, 0.35), 1.0)

	# Ownship baffles cone (+/- 30 deg astern)
	var b_rad: float = minf(72.0, hh * 0.14)
	var stern_hdg: float = p.heading + 180.0
	var b_pts: PackedVector2Array = PackedVector2Array([Vector2(cx, cy)])
	for bi: int in range(-6, 7):
		var ba: float = stern_hdg + (float(bi) / 6.0) * SimTypes.BAFFLES_HALF
		b_pts.append(RetroTheme.polar(cx, cy, b_rad, ba))
	draw_colored_polygon(b_pts, Color(0.85, 0.20, 0.20, 0.12))
	draw_line(Vector2(cx, cy), RetroTheme.polar(cx, cy, b_rad, stern_hdg - SimTypes.BAFFLES_HALF), Color(0.85, 0.25, 0.25, 0.35), 1.0)
	draw_line(Vector2(cx, cy), RetroTheme.polar(cx, cy, b_rad, stern_hdg + SimTypes.BAFFLES_HALF), Color(0.85, 0.25, 0.25, 0.35), 1.0)

	# Ownship trail
	if p.trail.size() >= 1:
		var prev_pt: Vector2 = to_s.call(p.trail[0])
		for ti: int in range(1, p.trail.size()):
			var next_pt: Vector2 = to_s.call(p.trail[ti])
			if inside.call(prev_pt) or inside.call(next_pt):
				draw_line(prev_pt, next_pt, Color(0.30, 1.0, 0.45, 0.35), 1.5)
			prev_pt = next_pt
		if inside.call(prev_pt):
			draw_line(prev_pt, Vector2(cx, cy), Color(0.30, 1.0, 0.45, 0.35), 1.5)

	for e: SimTypes.Explosion in world.explosions:
		var s: Vector2 = to_s.call(e.pos)
		if inside.call(s):
			var a: float = maxf(1.0 - e.t / 30.0, 0.0)
			draw_arc(s, 6.0 + e.t * 1.5, 0.0, TAU, 32, Color(1.0, 0.5, 0.1, a), 2.0)

	var labels: Array[Rect2] = [Rect2(cx - 14.0, cy - 14.0, 28.0, 28.0)]
	var bearing_only: Array[int] = []

	for i: int in range(world.contacts.size()):
		var c: Contact = world.contacts[i]
		var kind: SimTypes.Kind = world.vessels[c.vessel].kind
		var col: Color = RetroTheme.contact_color(c, kind)
		if c.range_known or c.sunk:
			if c.range_known and not c.sunk and c.trail.size() >= 1:
				var tr_col: Color = Color(col.r, col.g, col.b, 0.30)
				var t_prev: Vector2 = to_s.call(c.trail[0])
				for ti: int in range(1, c.trail.size()):
					var t_next: Vector2 = to_s.call(c.trail[ti])
					if inside.call(t_prev) or inside.call(t_next):
						draw_line(t_prev, t_next, tr_col, 1.0)
					t_prev = t_next
				var cur_s: Vector2 = to_s.call(c.est)
				if inside.call(t_prev) or inside.call(cur_s):
					draw_line(t_prev, cur_s, tr_col, 1.0)
			var s: Vector2 = to_s.call(c.est)
			if not inside.call(s):
				continue
			if c.sunk:
				draw_line(s + Vector2(-6.0, -6.0), s + Vector2(6.0, 6.0), RetroTheme.GREY, 2.0)
				draw_line(s + Vector2(-6.0, 6.0), s + Vector2(6.0, -6.0), RetroTheme.GREY, 2.0)
			else:
				_draw_symbol(s, kind, c.classified, col)
				if c.est_speed > 0.5:
					var tip: Vector2 = RetroTheme.polar(s.x, s.y, 10.0 + c.est_speed, c.est_course)
					draw_line(s, tip, col, 1.0)
			var lw: float = RetroTheme.text_width(c.name, 14.0) + 4.0
			var cands: Array[Vector2] = [
				Vector2(s.x + 10.0, s.y - 8.0),
				Vector2(s.x + 10.0, s.y + 14.0),
				Vector2(s.x - 10.0 - lw, s.y - 8.0),
				Vector2(s.x - 10.0 - lw, s.y + 14.0),
				Vector2(s.x + 10.0, s.y - 22.0),
				Vector2(s.x + 10.0, s.y + 28.0),
				Vector2(s.x - 10.0 - lw, s.y - 22.0),
				Vector2(s.x - 10.0 - lw, s.y + 28.0),
			]
			var at: Vector2 = RetroTheme.place_label(labels, cands, lw, 13.0)
			RetroTheme.txt(self, c.name, at.x, at.y, 14.0, col)
			var hit_box: Rect2 = Rect2(s.x - 12.0, s.y - 12.0, 24.0, 24.0)
			if world.target == i:
				draw_rect(hit_box, RetroTheme.AMBER, false, 2.0)
			_hits.append({"rect": hit_box, "action": "contact", "arg": i})
		elif not c.lost and c.detected:
			bearing_only.append(i)

	bearing_only.sort_custom(func(a: int, b: int) -> bool:
		return world.contacts[a].bearing < world.contacts[b].bearing
	)
	var groups: Array[Array] = []
	for i: int in bearing_only:
		if not groups.is_empty():
			var last_g: Array = groups[groups.size() - 1]
			var first_idx: int = int(last_g[0])
			if absf(SimTypes.angle_diff(world.contacts[first_idx].bearing, world.contacts[i].bearing)) < 2.5:
				last_g.append(i)
				continue
		groups.append([i])
	if groups.size() > 1:
		var f_idx: int = int(groups[0][0])
		var l_idx: int = int(groups[groups.size() - 1][0])
		if absf(SimTypes.angle_diff(world.contacts[l_idx].bearing, world.contacts[f_idx].bearing)) < 2.5:
			var tail_g: Array = groups.pop_back()
			for elem: Variant in tail_g:
				groups[0].append(elem)

	for g: Array in groups:
		var g0: int = int(g[0])
		var brg: float = world.contacts[g0].bearing
		var targeted: bool = false
		var any_cls: bool = false
		for idx_var: Variant in g:
			var ci: int = int(idx_var)
			if world.target == ci:
				targeted = true
			if world.contacts[ci].classified:
				any_cls = true
		var col: Color = RetroTheme.RED if any_cls else RetroTheme.AMBER
		if not targeted:
			col.a = 0.75
		var a: float = deg_to_rad(brg)
		var dx: float = sin(a)
		var dy: float = -cos(a)
		var lx: float = ((x + ww - cx) / dx) if dx > 1e-4 else (((x - cx) / dx) if dx < -1e-4 else 1e9)
		var ly: float = ((y + hh - cy) / dy) if dy > 1e-4 else (((y - cy) / dy) if dy < -1e-4 else 1e9)
		var rlen: float = minf(lx, ly) - 2.0
		var d: float = 16.0
		while d < rlen:
			var e: float = minf(d + 9.0, rlen)
			draw_line(Vector2(cx + dx * d, cy + dy * d), Vector2(cx + dx * e, cy + dy * e), col, 2.0 if targeted else 1.0)
			d += 16.0

		var ids: Array[int] = []
		for idx_var: Variant in g:
			var ci: int = int(idx_var)
			var num_str: String = world.contacts[ci].name.replace("Sierra ", "")
			if num_str.is_valid_int():
				ids.append(num_str.to_int())
		ids.sort()
		var nums: PackedStringArray = PackedStringArray()
		for n_id: int in ids:
			nums.append(str(n_id))
		var lbl: String = "Sierra %s" % "/".join(nums)
		var lw: float = RetroTheme.text_width(lbl, 14.0) + 4.0
		var cands: Array[Vector2] = []
		for frac: float in [0.45, 0.32, 0.58, 0.22, 0.70, 0.82, 0.14]:
			var pt: Vector2 = Vector2(cx + dx * rlen * frac, cy + dy * rlen * frac)
			cands.append(Vector2(clampf(pt.x + 8.0, x + 4.0, x + ww - lw - 4.0), clampf(pt.y + 4.0, y + 16.0, y + hh - 4.0)))
		var at: Vector2 = RetroTheme.place_label(labels, cands, lw, 13.0)
		RetroTheme.txt(self, lbl, at.x, at.y, 14.0, col)

	for wp: Weapon in world.weapons:
		var s: Vector2 = to_s.call(wp.pos)
		if not inside.call(s):
			continue
		if wp.kind == SimTypes.WKind.DECOY:
			draw_arc(s, 5.0, 0.0, TAU, 16, RetroTheme.CYAN, 1.0)
		elif wp.kind == SimTypes.WKind.SONOBUOY:
			draw_arc(s, 5.0, 0.0, TAU, 12, RetroTheme.AMBER, 1.5)
			draw_circle(s, 2.0, RetroTheme.RED)
		elif wp.player_side:
			var tail: Vector2 = RetroTheme.polar(s.x, s.y, 10.0, wp.heading + 180.0)
			draw_line(tail, s, RetroTheme.GREEN, 2.0)
			draw_circle(s, 3.0, RetroTheme.GREEN)
			if wp.wire:
				var o: Vector2 = to_s.call(p.pos)
				draw_line(o, s, Color(0.3, 1.0, 0.45, 0.25), 1.0)
		elif wp.warned:
			var tail: Vector2 = RetroTheme.polar(s.x, s.y, 10.0, wp.heading + 180.0)
			draw_line(tail, s, RetroTheme.RED, 2.0)
			draw_circle(s, 3.0, RetroTheme.RED)

	var bow: Vector2 = RetroTheme.polar(cx, cy, 12.0, p.heading)
	var pl: Vector2 = RetroTheme.polar(cx, cy, 8.0, p.heading + 140.0)
	var pr: Vector2 = RetroTheme.polar(cx, cy, 8.0, p.heading - 140.0)
	draw_colored_polygon(PackedVector2Array([bow, pl, pr]), RetroTheme.GREEN)
	var lead: Vector2 = RetroTheme.polar(cx, cy, 20.0 + p.speed * 2.0, p.heading)
	draw_line(Vector2(cx, cy), lead, RetroTheme.GREEN, 1.0)
	if absf(SimTypes.angle_diff(p.heading, p.ord_heading)) > 2.0:
		var ord_pt: Vector2 = RetroTheme.polar(cx, cy, 36.0, p.ord_heading)
		draw_line(Vector2(cx, cy), ord_pt, Color(1.0, 0.72, 0.18, 0.55), 1.5)

	draw_rect(_chart_rect, RetroTheme.EDGE_LIGHT, false, 2.0)
	RetroTheme.txt(self, "POS N %.1f  E %.1f" % [p.pos.y, p.pos.x], x + 8.0, y + 18.0, 16.0, RetroTheme.TEXT)
	RetroTheme.txt(self, "N", cx - 5.0, y + 18.0, 20.0, RetroTheme.AMBER)
	draw_line(Vector2(x + 10.0, y + hh - 14.0), Vector2(x + 10.0 + step * scale_px, y + hh - 14.0), RetroTheme.TEXT, 2.0)
	RetroTheme.txt(self, "%s %s" % [str(step), RetroTheme.nm(is_fr)], x + 14.0 + step * scale_px, y + hh - 9.0, 16.0, RetroTheme.TEXT)
	RetroTheme.txt(self, Lang.t("RMB: order heading", "Clic D : ordonner cap"), x + 180.0, y + hh - 9.0, 14.0, RetroTheme.GREY)

	# 2D improvement: live cursor bearing & range readout on the tactical chart
	if _chart_rect.has_point(mpos):
		var world_pt: Vector2 = Vector2(p.pos.x + (mpos.x - cx) / scale_px, p.pos.y - (mpos.y - cy) / scale_px)
		var cur_brg: float = SimTypes.bearing(p.pos, world_pt)
		var cur_rng: float = SimTypes.dist_nm(p.pos, world_pt)
		RetroTheme.txt(
			self,
			("%03.0f° / %.1f %s" % [cur_brg, cur_rng, RetroTheme.nm(is_fr)]),
			x + ww - 130.0, y + hh - 9.0, 15.0, RetroTheme.CYAN
		)

	var rx: float = 744.0
	RetroTheme.txt(self, "NAVIGATION", rx, RetroTheme.MAIN_TOP + 30.0, 22.0, RetroTheme.AMBER)
	RetroTheme.txt(
		self,
		(Lang.t("Chart radius %s nm", "Rayon de carte %s MN")) % str(rng_nm),
		rx, RetroTheme.MAIN_TOP + 54.0, 18.0, RetroTheme.TEXT
	)
	RetroTheme.draw_button(self, _zoom_in_rect, Lang.t("ZOOM IN", "ZOOM +"), false, mpos)
	RetroTheme.draw_button(self, _zoom_out_rect, Lang.t("ZOOM OUT", "ZOOM -"), false, mpos)

	RetroTheme.inset(self, rx, RetroTheme.MAIN_TOP + 104.0, 268.0, 150.0)
	var legend: Array[Array] = [
		[Lang.t("Square: unknown   Circle: neutral", "Carré : inconnu   Cercle : neutre"), RetroTheme.AMBER],
		[Lang.t("Diamond: ship     Triangle: sub", "Losange : navire  Triangle : SNA"), RetroTheme.RED],
		[Lang.t("Cross: helo       Dashed: BRG/ESM", "Croix : hélico    Tirets : RLV/ESM"), Color(1.0, 0.45, 0.90, 1.0)],
		[Lang.t("Our torpedo (wire)", "Notre torpille (fil)"), RetroTheme.GREEN],
		[Lang.t("Enemy torpedo / Sonobuoy", "Torpille ennemie / Bouée"), RetroTheme.RED],
		[Lang.t("Noisemaker decoy", "Leurre acoustique"), RetroTheme.CYAN],
	]
	for i: int in range(legend.size()):
		RetroTheme.txt(self, str(legend[i][0]), rx + 10.0, RetroTheme.MAIN_TOP + 126.0 + float(i) * 20.0, 14.0, legend[i][1] as Color)

	RetroTheme.draw_target_panel(self, world, is_fr, rx, RetroTheme.MAIN_TOP + 266.0)
	var m: MissionDB.MissionDef = MissionDB.get_mission(world.mission)
	RetroTheme.txt(self, m.objective(is_fr), rx, RetroTheme.MAIN_BOTTOM - 36.0, 16.0, RetroTheme.GREEN)
	RetroTheme.txt(self, MissionDB.objective_progress(world, is_fr), rx, RetroTheme.MAIN_BOTTOM - 16.0, 16.0, RetroTheme.GREEN)


func _draw_symbol(s: Vector2, kind: SimTypes.Kind, classified: bool, col: Color) -> void:
	if not classified:
		draw_rect(Rect2(s.x - 6.0, s.y - 6.0, 12.0, 12.0), col, false, 2.0)
		return
	if SimTypes.is_air(kind):
		draw_line(Vector2(s.x - 7.0, s.y - 7.0), Vector2(s.x + 7.0, s.y + 7.0), col, 2.0)
		draw_line(Vector2(s.x - 7.0, s.y + 7.0), Vector2(s.x + 7.0, s.y - 7.0), col, 2.0)
		draw_arc(s, 8.0, 0.0, TAU, 16, col, 1.0)
	elif SimTypes.is_neutral(kind):
		draw_arc(s, 7.0, 0.0, TAU, 20, col, 2.0)
	elif SimTypes.is_sub(kind):
		draw_line(Vector2(s.x - 8.0, s.y), Vector2(s.x, s.y + 8.0), col, 2.0)
		draw_line(Vector2(s.x, s.y + 8.0), Vector2(s.x + 8.0, s.y), col, 2.0)
		draw_line(Vector2(s.x - 8.0, s.y), Vector2(s.x + 8.0, s.y), col, 2.0)
	else:
		var pts: PackedVector2Array = PackedVector2Array([
			Vector2(s.x, s.y - 8.0),
			Vector2(s.x + 8.0, s.y),
			Vector2(s.x, s.y + 8.0),
			Vector2(s.x - 8.0, s.y),
			Vector2(s.x, s.y - 8.0),
		])
		draw_polyline(pts, col, 2.0)

class_name ConnStation
extends Control

signal action_requested(action: String, arg: Variant)

var world: SimWorld = null
var _hits: Array[Dictionary] = []
var _compass_center: Vector2 = Vector2(200.0, 282.0)
var _compass_r: float = 156.0
var _speed_center: Vector2 = Vector2(500.0, 174.0)
var _depth_center: Vector2 = Vector2(500.0, 404.0)
var _gauge_r: float = 98.0
var _profile_rect: Rect2 = Rect2(640.0, RetroTheme.MAIN_TOP + 14.0, 368.0, 300.0)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _gui_input(event: InputEvent) -> void:
	if world == null:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var pos: Vector2 = mb.position
			for h: Dictionary in _hits:
				var r: Rect2 = h["rect"]
				if r.has_point(pos):
					action_requested.emit(str(h["action"]), h["arg"])
					return
			# Clickable compass -> order heading
			if pos.distance_to(_compass_center) <= _compass_r + 14.0:
				var d: Vector2 = pos - _compass_center
				var hdg: float = SimTypes.wrap360(rad_to_deg(atan2(d.x, -d.y)))
				action_requested.emit("order_heading", roundf(hdg))
				return
			# Clickable speed gauge -> order speed
			var spd_max_g: float = 45.0 if world.player_kind == SimTypes.Kind.PLAYER_ALFA else 35.0
			var dep_max_g: float = 2400.0 if world.player_kind == SimTypes.Kind.PLAYER_ALFA else 1500.0
			var prof_bot: float = 2400.0 if world.player_kind == SimTypes.Kind.PLAYER_ALFA else SimTypes.BOTTOM_DEPTH
			if pos.distance_to(_speed_center) <= _gauge_r + 10.0:
				var val_s: float = _gauge_value_from_point(_speed_center, pos, spd_max_g)
				if val_s >= 0.0:
					action_requested.emit("order_speed", clampf(roundf(val_s), 0.0, SimTypes.player_max_speed(world.player_kind)))
					return
			# Clickable depth gauge -> order depth
			if pos.distance_to(_depth_center) <= _gauge_r + 10.0:
				var val_d: float = _gauge_value_from_point(_depth_center, pos, dep_max_g)
				if val_d >= 0.0:
					var snapped: float = clampf(roundf(val_d / 25.0) * 25.0, 0.0, SimTypes.player_max_depth_order(world.player_kind))
					action_requested.emit("order_depth", snapped)
					return
			# Clickable depth profile -> order depth
			var prof_top: float = _profile_rect.position.y + 30.0
			var prof_scale: float = (_profile_rect.size.y - 40.0) / prof_bot
			if _profile_rect.has_point(pos) and pos.y >= prof_top:
				var d_ord: float = clampf((pos.y - prof_top) / prof_scale, 0.0, SimTypes.player_max_depth_order(world.player_kind))
				action_requested.emit("order_depth", roundf(d_ord / 10.0) * 10.0)


func _gauge_value_from_point(center: Vector2, pos: Vector2, max_val: float) -> float:
	var d: Vector2 = pos - center
	if d.length() < 12.0:
		return -1.0
	var deg: float = rad_to_deg(atan2(d.x, -d.y))
	if deg < -135.0 or deg > 135.0:
		return -1.0
	return ((deg + 135.0) / 270.0) * max_val


func _draw() -> void:
	_hits.clear()
	if world == null:
		return
	var is_fr: bool = Lang.fr
	var p: Vessel = world.player()
	RetroTheme.bevel(self, 4.0, RetroTheme.MAIN_TOP + 4.0, 1016.0, RetroTheme.MAIN_BOTTOM - RetroTheme.MAIN_TOP - 4.0, RetroTheme.PANEL)
	RetroTheme.txt(self, Lang.t("CONTROL ROOM", "POSTE CENTRAL"), 16.0, RetroTheme.MAIN_TOP + 26.0, 22.0, RetroTheme.AMBER)

	# Compass
	var cx: float = _compass_center.x
	var cy: float = _compass_center.y
	var r: float = _compass_r
	draw_circle(_compass_center, r + 14.0, RetroTheme.PANEL_DARK)
	draw_arc(_compass_center, r + 14.0, 0.0, TAU, 72, RetroTheme.EDGE_LIGHT, 3.0)
	for d: int in range(0, 360, 5):
		var is_long: bool = (d % 30 == 0)
		var tick_in: float = r - 16.0 if is_long else (r - 9.0 if d % 10 == 0 else r - 5.0)
		var a: Vector2 = RetroTheme.polar(cx, cy, r, float(d))
		var b: Vector2 = RetroTheme.polar(cx, cy, tick_in, float(d))
		draw_line(a, b, RetroTheme.TEXT, 2.0 if is_long else 1.0)
		if is_long:
			var lbl: String = ""
			match d:
				0:
					lbl = "N"
				90:
					lbl = "E"
				180:
					lbl = "S"
				270:
					lbl = "O" if is_fr else "W"
				_:
					lbl = str(int(d / 10.0))
			var q: Vector2 = RetroTheme.polar(cx, cy, r - 30.0, float(d))
			RetroTheme.txt_c(self, lbl, q.x, q.y + 7.0, 20.0, RetroTheme.AMBER if d % 90 == 0 else RetroTheme.TEXT)

	for c: Contact in world.contacts:
		if c.sunk or c.lost:
			continue
		var ca: Vector2 = RetroTheme.polar(cx, cy, r + 8.0, c.bearing)
		draw_circle(ca, 4.0, RetroTheme.contact_color(c, world.vessels[c.vessel].kind))

	var o0: Vector2 = RetroTheme.polar(cx, cy, r + 2.0, p.ord_heading)
	var o1: Vector2 = RetroTheme.polar(cx, cy, r + 14.0, p.ord_heading - 4.0)
	var o2: Vector2 = RetroTheme.polar(cx, cy, r + 14.0, p.ord_heading + 4.0)
	draw_colored_polygon(PackedVector2Array([o0, o1, o2]), RetroTheme.AMBER)

	var tip: Vector2 = RetroTheme.polar(cx, cy, r - 40.0, p.heading)
	var tail: Vector2 = RetroTheme.polar(cx, cy, 30.0, p.heading + 180.0)
	draw_line(tail, tip, RetroTheme.GREEN, 4.0)
	draw_colored_polygon(
		PackedVector2Array([
			tip,
			RetroTheme.polar(cx, cy, r - 60.0, p.heading - 5.0),
			RetroTheme.polar(cx, cy, r - 60.0, p.heading + 5.0),
		]),
		RetroTheme.GREEN
	)
	draw_circle(_compass_center, 8.0, RetroTheme.EDGE_LIGHT)
	RetroTheme.txt_c(self, (Lang.t("HDG %03.0f", "CAP %03.0f")) % p.heading, cx, cy + r + 44.0, 24.0, RetroTheme.GREEN)

	var rud: float = SimTypes.angle_diff(p.heading, p.ord_heading)
	var rs: String = ""
	if absf(rud) < 0.5:
		rs = Lang.t("RUDDER AMIDSHIPS", "BARRE À ZÉRO")
	elif rud > 0.0:
		rs = Lang.t("RIGHT RUDDER", "BARRE À DROITE")
	else:
		rs = Lang.t("LEFT RUDDER", "BARRE À GAUCHE")
	RetroTheme.txt_c(self, rs, cx, cy + r + 66.0, 18.0, RetroTheme.AMBER)

	var is_alfa: bool = (world.player_kind == SimTypes.Kind.PLAYER_ALFA)
	var spd_max_g: float = 45.0 if is_alfa else 35.0
	var spd_labels: PackedInt32Array = PackedInt32Array([0, 10, 20, 30, 40, 45]) if is_alfa else PackedInt32Array([0, 5, 10, 15, 20, 25, 30, 35])
	var cav_thr: float = clampf(8.0 + p.depth / 60.0, 0.0, spd_max_g)
	_draw_gauge(
		_speed_center.x, _speed_center.y, _gauge_r,
		p.speed, p.ord_speed, spd_max_g,
		spd_labels,
		cav_thr,
		Lang.t("SPEED kt", "VITESSE nd")
	)
	var dep_max_g: float = 2400.0 if is_alfa else 1500.0
	var dep_labels: PackedInt32Array = PackedInt32Array([0, 400, 800, 1200, 1600, 2000, 2400]) if is_alfa else PackedInt32Array([0, 250, 500, 750, 1000, 1250, 1500])
	var test_d: float = SimTypes.player_test_depth(world.player_kind)
	_draw_gauge(
		_depth_center.x, _depth_center.y, _gauge_r,
		p.depth, p.ord_depth, dep_max_g,
		dep_labels,
		test_d,
		Lang.t("DEPTH ft", "IMM. pi")
	)

	# Depth profile with dynamic bathymetry ahead
	var px: float = _profile_rect.position.x
	var py: float = _profile_rect.position.y
	var pw: float = _profile_rect.size.x
	var ph: float = _profile_rect.size.y
	RetroTheme.inset(self, px, py, pw, ph)
	var local_bot: float = world.local_depth()
	RetroTheme.txt(self, Lang.t("DEPTH PROFILE (BOT %.0f ft)", "PROFIL IMMERSION (FOND %.0f pi)") % local_bot, px + 8.0, py + 18.0, 14.0, RetroTheme.GREY)
	var top: float = py + 30.0
	var prof_bot: float = 2400.0 if is_alfa else SimTypes.BOTTOM_DEPTH
	var pscale: float = (ph - 40.0) / prof_bot
	var dy_fn: Callable = func(d: float) -> float: return top + clampf(d, 0.0, prof_bot) * pscale
	var ldepth: float = world.layer_depth()
	var y_layer: float = float(dy_fn.call(ldepth))
	var y_bottom: float = float(dy_fn.call(prof_bot))
	var y_test: float = float(dy_fn.call(test_d))
	var y_scope: float = float(dy_fn.call(SimTypes.PERISCOPE_DEPTH))
	var y_ord: float = float(dy_fn.call(p.ord_depth))
	var y_cur: float = float(dy_fn.call(p.depth))

	draw_rect(Rect2(px + 2.0, top, pw - 4.0, ph - 32.0), Color(0.02, 0.10, 0.18, 1.0), true)
	draw_rect(Rect2(px + 2.0, y_layer, pw - 4.0, y_bottom - y_layer), Color(0.01, 0.05, 0.11, 1.0), true)
	draw_line(Vector2(px + 2.0, top), Vector2(px + pw - 2.0, top), RetroTheme.CYAN, 2.0)

	var lx: float = px + 4.0
	while lx < px + pw - 8.0:
		draw_line(Vector2(lx, y_layer), Vector2(lx + 8.0, y_layer), RetroTheme.CYAN, 1.0)
		lx += 14.0
	RetroTheme.txt(
		self,
		Lang.t("THERMAL LAYER %d ft", "THERMOCLINE %d pi") % int(ldepth),
		px + pw - 170.0, y_layer - 4.0, 14.0, RetroTheme.CYAN
	)
	draw_line(Vector2(px + 2.0, y_test), Vector2(px + pw - 2.0, y_test), RetroTheme.RED, 1.0)
	RetroTheme.txt(
		self,
		Lang.t("TEST DEPTH %d ft", "IMMERSION MAX %d pi") % int(test_d),
		px + pw - 170.0, y_test - 4.0, 14.0, RetroTheme.RED
	)

	# Draw seabed relief profile from -0.5 nm astern to +2.0 nm ahead
	var h_rad: float = deg_to_rad(p.heading)
	var h_dir: Vector2 = Vector2(sin(h_rad), cos(h_rad))
	var seabed_pts: PackedVector2Array = PackedVector2Array([Vector2(px + 2.0, y_bottom)])
	var samples: int = 24
	for si: int in range(samples + 1):
		var frac: float = float(si) / float(samples)
		var sx_pt: float = lerpf(px + 2.0, px + pw - 2.0, frac)
		var dist_ahead: float = lerpf(-0.6, 2.0, frac)
		var d_val: float = world.bathymetry.depth_at(p.pos + h_dir * dist_ahead)
		seabed_pts.append(Vector2(sx_pt, float(dy_fn.call(d_val))))
	seabed_pts.append(Vector2(px + pw - 2.0, y_bottom))
	draw_colored_polygon(seabed_pts, Color(0.28, 0.22, 0.11, 1.0))
	RetroTheme.txt(self, Lang.t("SEABED", "FOND"), px + 8.0, y_bottom - 10.0, 14.0, Color(0.65, 0.55, 0.35, 1.0))
	draw_line(Vector2(px + 2.0, y_scope), Vector2(px + 40.0, y_scope), RetroTheme.AMBER, 1.0)

	var sx: float = px + pw * 0.45
	draw_line(Vector2(px + 2.0, y_ord), Vector2(px + pw - 2.0, y_ord), Color(1.0, 0.72, 0.18, 0.5), 1.0)
	_draw_ellipse(Vector2(sx, y_cur), 34.0, 6.0, RetroTheme.GREEN)
	draw_rect(Rect2(sx - 2.0, y_cur - 12.0, 12.0, 8.0), RetroTheme.GREEN, true)
	if world.periscope_up:
		draw_line(Vector2(sx + 4.0, y_cur - 12.0), Vector2(sx + 4.0, top - 6.0), RetroTheme.AMBER, 2.0)
	if absf(p.depth - p.ord_depth) > 5.0:
		var arrow_str: String = "▼" if p.ord_depth > p.depth else "▲"
		RetroTheme.txt(self, arrow_str, sx + 40.0, y_cur + 5.0, 18.0, RetroTheme.AMBER)

	var tx: float = 640.0
	var ty: float = py + ph + 10.0
	RetroTheme.inset(self, tx, ty, pw, RetroTheme.MAIN_BOTTOM - ty - 10.0)
	RetroTheme.txt(self, "CONTACTS", tx + 8.0, ty + 18.0, 16.0, RetroTheme.GREY)
	RetroTheme.draw_contact_rows(self, world, is_fr, tx + 8.0, ty + 38.0, pw - 16.0, 8, _hits)

	var mpos: Vector2 = get_local_mouse_position()
	var quick_orders: Array[Array] = [
		[Rect2(16.0, 534.0, 80.0, 26.0), "STOP", is_equal_approx(p.ord_speed, 0.0), "order_speed", 0.0],
		[Rect2(102.0, 534.0, 82.0, 26.0), Lang.t("5 KT", "5 ND"), is_equal_approx(p.ord_speed, 5.0), "order_speed", 5.0],
		[Rect2(190.0, 534.0, 80.0, 26.0), "FLANK", is_equal_approx(p.ord_speed, SimTypes.player_max_speed(world.player_kind)), "order_speed", SimTypes.player_max_speed(world.player_kind)],
		[Rect2(276.0, 534.0, 108.0, 26.0), Lang.t("SCOPE 60", "PÉRI 60"), is_equal_approx(p.ord_depth, SimTypes.PERISCOPE_DEPTH), "order_depth", SimTypes.PERISCOPE_DEPTH],
		[Rect2(390.0, 534.0, 120.0, 26.0), Lang.t("LAYER 450", "COUCHE 450"), is_equal_approx(p.ord_depth, 450.0), "order_depth", 450.0],
		[Rect2(516.0, 534.0, 114.0, 26.0), Lang.t("DEEP 900", "PROF 900"), is_equal_approx(p.ord_depth, 900.0), "order_depth", 900.0],
	]
	for q: Array in quick_orders:
		var qr: Rect2 = q[0]
		RetroTheme.draw_button(self, qr, str(q[1]), bool(q[2]), mpos)
		_hits.append({"rect": qr, "action": str(q[3]), "arg": q[4]})

	RetroTheme.txt(
		self,
		Lang.t(
			"Arrows: heading / speed    PgUp / PgDn: depth    (or click instruments)",
			"Flèches : cap/vitesse   PgPréc/PgSuiv : immersion   (ou clic instruments)"
		),
		86.0, 582.0, 16.0, RetroTheme.GREY
	)


func _draw_ellipse(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(24):
		var a: float = TAU * float(i) / 24.0
		pts.append(Vector2(center.x + cos(a) * rx, center.y + sin(a) * ry))
	draw_colored_polygon(pts, col)


func _draw_gauge(
	cx: float,
	cy: float,
	r: float,
	v: float,
	ord: float,
	max_val: float,
	labels: PackedInt32Array,
	red_from: float,
	title: String
) -> void:
	var ang_fn: Callable = func(val: float) -> float:
		return -135.0 + 270.0 * clampf(val / max_val, 0.0, 1.0)
	var center: Vector2 = Vector2(cx, cy)
	draw_circle(center, r + 10.0, RetroTheme.PANEL_DARK)
	draw_arc(center, r + 10.0, 0.0, TAU, 64, RetroTheme.EDGE_LIGHT, 3.0)
	if red_from >= 0.0:
		var a: float = float(ang_fn.call(red_from))
		while a < 135.0:
			var p1: Vector2 = RetroTheme.polar(cx, cy, r, a)
			var p2: Vector2 = RetroTheme.polar(cx, cy, r - 8.0, a)
			draw_line(p1, p2, RetroTheme.RED, 3.0)
			a += 2.0
	for l: int in labels:
		var la: float = float(ang_fn.call(float(l)))
		var p1: Vector2 = RetroTheme.polar(cx, cy, r, la)
		var p2: Vector2 = RetroTheme.polar(cx, cy, r - 12.0, la)
		draw_line(p1, p2, RetroTheme.TEXT, 2.0)
		var q: Vector2 = RetroTheme.polar(cx, cy, r - 28.0, la)
		RetroTheme.txt_c(self, str(l), q.x, q.y + 6.0, 16.0, RetroTheme.TEXT)

	var oa: float = float(ang_fn.call(ord))
	draw_colored_polygon(
		PackedVector2Array([
			RetroTheme.polar(cx, cy, r + 1.0, oa),
			RetroTheme.polar(cx, cy, r + 10.0, oa - 5.0),
			RetroTheme.polar(cx, cy, r + 10.0, oa + 5.0),
		]),
		RetroTheme.AMBER
	)
	var va: float = float(ang_fn.call(v))
	var tip: Vector2 = RetroTheme.polar(cx, cy, r - 14.0, va)
	draw_line(center, tip, RetroTheme.GREEN, 3.0)
	draw_circle(center, 6.0, RetroTheme.EDGE_LIGHT)
	RetroTheme.txt_c(self, title, cx, cy + r * 0.55, 16.0, RetroTheme.GREY)
	RetroTheme.txt_c(self, "%.0f" % v, cx, cy + r * 0.55 + 22.0, 22.0, RetroTheme.GREEN)

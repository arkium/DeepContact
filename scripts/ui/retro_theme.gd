class_name RetroTheme
extends RefCounted

const W: float = 1024.0
const H: float = 768.0
const MAIN_TOP: float = 32.0
const MAIN_BOTTOM: float = 596.0

const BG: Color = Color(0.02, 0.04, 0.08, 1.0)
const PANEL: Color = Color(0.09, 0.12, 0.17, 1.0)
const PANEL_DARK: Color = Color(0.03, 0.06, 0.09, 1.0)
const EDGE_LIGHT: Color = Color(0.45, 0.50, 0.55, 1.0)
const EDGE_DARK: Color = Color(0.0, 0.0, 0.0, 1.0)
const AMBER: Color = Color(1.0, 0.72, 0.18, 1.0)
const GREEN: Color = Color(0.30, 1.0, 0.45, 1.0)
const DIM_GREEN: Color = Color(0.10, 0.45, 0.20, 1.0)
const CYAN: Color = Color(0.35, 0.90, 1.0, 1.0)
const RED: Color = Color(1.0, 0.25, 0.20, 1.0)
const TEXT: Color = Color(0.85, 0.88, 0.90, 1.0)
const GREY: Color = Color(0.45, 0.48, 0.52, 1.0)

const ZOOMS: Array[float] = [1.0, 2.5, 5.0, 10.0, 20.0, 40.0]

enum Station {
	CONN,
	SONAR,
	NAV,
	WEAPONS,
	SCOPE,
	RADIO,
}

const STATION_TABS_EN: PackedStringArray = [
	"F1 CONN", "F2 SONAR", "F3 NAV", "F4 WEAPONS", "F5 SCOPE", "F6 RADIO"
]
const STATION_TABS_FR: PackedStringArray = [
	"F1 CENTRAL", "F2 SONAR", "F3 CARTE", "F4 ARMES", "F5 PÉRISCOPE", "F6 RADIO"
]


static func fs(size: float) -> int:
	return maxi(10, roundi(size * 0.78))


static func text_width(s: String, size: float) -> float:
	var font: Font = ThemeDB.fallback_font
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(size)).x


static func txt(ci: CanvasItem, s: String, x: float, y: float, size: float, c: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	ci.draw_string(font, Vector2(roundf(x), roundf(y)), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(size), c)


static func txt_c(ci: CanvasItem, s: String, cx: float, y: float, size: float, c: Color) -> void:
	var w: float = text_width(s, size)
	txt(ci, s, cx - w * 0.5, y, size, c)


static func bevel(ci: CanvasItem, x: float, y: float, w: float, h: float, fill: Color) -> void:
	ci.draw_rect(Rect2(x, y, w, h), fill, true)
	ci.draw_line(Vector2(x, y), Vector2(x + w, y), EDGE_LIGHT, 2.0)
	ci.draw_line(Vector2(x, y), Vector2(x, y + h), EDGE_LIGHT, 2.0)
	ci.draw_line(Vector2(x, y + h), Vector2(x + w, y + h), EDGE_DARK, 2.0)
	ci.draw_line(Vector2(x + w, y), Vector2(x + w, y + h), EDGE_DARK, 2.0)


static func inset(ci: CanvasItem, x: float, y: float, w: float, h: float) -> void:
	ci.draw_rect(Rect2(x, y, w, h), PANEL_DARK, true)
	ci.draw_line(Vector2(x, y), Vector2(x + w, y), EDGE_DARK, 2.0)
	ci.draw_line(Vector2(x, y), Vector2(x, y + h), EDGE_DARK, 2.0)
	ci.draw_line(Vector2(x, y + h), Vector2(x + w, y + h), EDGE_LIGHT, 1.0)
	ci.draw_line(Vector2(x + w, y), Vector2(x + w, y + h), EDGE_LIGHT, 1.0)


static func bar(ci: CanvasItem, x: float, y: float, w: float, h: float, frac: float, c: Color) -> void:
	inset(ci, x, y, w, h)
	var fw: float = maxf(0.0, (w - 4.0) * clampf(frac, 0.0, 1.0))
	if fw > 0.0:
		ci.draw_rect(Rect2(x + 2.0, y + 2.0, fw, h - 4.0), c, true)


static func draw_button(
	ci: CanvasItem,
	rect: Rect2,
	label: String,
	active: bool,
	mouse_pos: Vector2
) -> void:
	var hover: bool = rect.has_point(mouse_pos)
	var fill: Color = PANEL
	if active:
		fill = Color(0.25, 0.32, 0.20, 1.0)
	elif hover:
		fill = Color(0.16, 0.20, 0.27, 1.0)
	bevel(ci, rect.position.x, rect.position.y, rect.size.x, rect.size.y, fill)
	txt_c(ci, label, rect.position.x + rect.size.x * 0.5, rect.position.y + rect.size.y * 0.5 + 6.0, 18.0, GREEN if active else AMBER)


static func draw_lang_button(ci: CanvasItem, x: float, y: float, is_fr: bool, mouse_pos: Vector2) -> Rect2:
	var rect: Rect2 = Rect2(x, y, 64.0, 24.0)
	var hover: bool = rect.has_point(mouse_pos)
	bevel(ci, x, y, rect.size.x, rect.size.y, Color(0.16, 0.20, 0.27, 1.0) if hover else PANEL)
	txt(ci, "FR", x + 8.0, y + 17.0, 18.0, GREEN if is_fr else GREY)
	txt(ci, "|", x + 29.0, y + 17.0, 18.0, GREY)
	txt(ci, "EN", x + 38.0, y + 17.0, 18.0, GREY if is_fr else GREEN)
	return rect


static func polar(cx: float, cy: float, r: float, deg: float) -> Vector2:
	var a: float = deg_to_rad(deg)
	return Vector2(cx + r * sin(a), cy - r * cos(a))


static func fmt_time(t: float) -> String:
	var s: int = int(t)
	return "%02d:%02d:%02d" % [int(s / 3600.0), int(s / 60.0) % 60, s % 60]


static func contact_color(c: Contact, kind: SimTypes.Kind = SimTypes.Kind.FREIGHTER) -> Color:
	if c.sunk or c.lost:
		return GREY
	if c.classified:
		if SimTypes.is_neutral(kind):
			return Color(0.82, 0.94, 1.0, 1.0)
		if SimTypes.is_air(kind):
			return Color(1.0, 0.45, 0.90, 1.0)
		return RED
	return AMBER


static func kt(is_fr: bool) -> String:
	return "nd" if is_fr else "kt"


static func ft(is_fr: bool) -> String:
	return "pi" if is_fr else "ft"


static func nm(is_fr: bool) -> String:
	return "MN" if is_fr else "nm"


static func place_label(placed: Array[Rect2], candidates: Array[Vector2], w: float, h: float) -> Vector2:
	var pick: Vector2 = candidates[0]
	for cand: Vector2 in candidates:
		var r: Rect2 = Rect2(cand.x, cand.y - h, w, h)
		var overlaps: bool = false
		for p: Rect2 in placed:
			if p.intersects(r):
				overlaps = true
				break
		if not overlaps:
			pick = cand
			break
	placed.append(Rect2(pick.x, pick.y - h, w, h))
	return pick


static func wrap_text(s: String, width: float, size: float) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var cur: String = ""
	for word: String in s.split(" "):
		var cand: String = word if cur.is_empty() else "%s %s" % [cur, word]
		if text_width(cand, size) > width and not cur.is_empty():
			out.append(cur)
			cur = "         %s" % word
		else:
			cur = cand
	if not cur.is_empty():
		out.append(cur)
	return out


static func draw_contact_rows(
	ci: CanvasItem,
	w: SimWorld,
	is_fr: bool,
	x: float,
	y: float,
	width: float,
	max_rows: int,
	hits_out: Array[Dictionary]
) -> void:
	var p: Vessel = w.player()
	txt(ci, "NOM" if is_fr else "NAME", x, y, 16.0, GREY)
	txt(ci, "RLV" if is_fr else "BRG", x + width * 0.50, y, 16.0, GREY)
	txt(ci, "DIST" if is_fr else "RNG", x + width * 0.64, y, 16.0, GREY)
	txt(ci, "ÉTAT" if is_fr else "STATUS", x + width * 0.80, y, 16.0, GREY)
	if w.contacts.is_empty():
		txt(ci, "aucun contact" if is_fr else "no contacts", x, y + 22.0, 16.0, DIM_GREEN)
		return
	var limit: int = mini(w.contacts.size(), max_rows)
	for i: int in range(limit):
		var c: Contact = w.contacts[i]
		var ry: float = y + 22.0 + float(i) * 20.0
		var row_rect: Rect2 = Rect2(x - 4.0, ry - 15.0, width + 8.0, 19.0)
		if w.target == i:
			ci.draw_rect(row_rect, Color(0.25, 0.30, 0.15, 1.0), true)
		var kind: SimTypes.Kind = w.vessels[c.vessel].kind
		var col: Color = contact_color(c, kind)
		var short_n: String = SimTypes.short_name(kind, is_fr) if c.classified else "???"
		txt(ci, "%s %s" % [c.name, short_n], x, ry, 16.0, col)
		txt(ci, "%03.0f" % c.bearing, x + width * 0.50, ry, 16.0, col)
		var rng_str: String = ("%.1f" % SimTypes.dist_nm(p.pos, c.est)) if (c.range_known and not c.sunk) else "--"
		txt(ci, rng_str, x + width * 0.64, ry, 16.0, col)
		var st: String = ""
		if c.sunk:
			st = "COULÉ" if is_fr else "SUNK"
		elif c.lost:
			st = "PERDU" if is_fr else "LOST"
		elif c.detected:
			st = "SUIVI" if is_fr else "TRACK"
		else:
			st = "FAIBLE" if is_fr else "FADE"
		txt(ci, st, x + width * 0.80, ry, 16.0, col)
		if not c.sunk and not c.lost:
			var frac: float = 1.0
			var bar_col: Color = GREEN
			if not c.classified:
				frac = clampf(c.track_time / SimTypes.CLASSIFY_TIME, 0.0, 1.0)
				bar_col = AMBER
			elif not c.range_known:
				frac = clampf(c.track_time / SimTypes.TMA_TIME, 0.0, 1.0)
				bar_col = CYAN
			var bar_y: float = ry + 3.0
			ci.draw_rect(Rect2(x, bar_y, width, 2.0), Color(0.12, 0.16, 0.20, 1.0), true)
			if frac > 0.0:
				ci.draw_rect(Rect2(x, bar_y, width * frac, 2.0), bar_col, true)
		hits_out.append({"rect": row_rect, "action": "contact", "arg": i})


static func draw_target_panel(ci: CanvasItem, w: SimWorld, is_fr: bool, x: float, y: float) -> void:
	var p: Vessel = w.player()
	inset(ci, x, y, 268.0, 180.0)
	txt(ci, "DONNÉES CIBLE" if is_fr else "TARGET DATA", x + 8.0, y + 20.0, 16.0, GREY)
	if w.target < 0 or w.target >= w.contacts.size():
		txt(ci, "Aucune cible choisie" if is_fr else "No target selected", x + 8.0, y + 44.0, 16.0, GREY)
		txt(ci, "T ou clic sur un contact" if is_fr else "Press T or click a contact", x + 8.0, y + 64.0, 16.0, GREY)
		return
	var c: Contact = w.contacts[w.target]
	var kind: SimTypes.Kind = w.vessels[c.vessel].kind
	var col: Color = contact_color(c, kind)
	txt(ci, c.name, x + 8.0, y + 44.0, 20.0, col)
	var cls: String = SimTypes.class_name_for(kind, is_fr) if c.classified else ("inconnue" if is_fr else "unknown")
	txt(ci, ("Classe :     %s" if is_fr else "Class:   %s") % cls, x + 8.0, y + 66.0, 16.0, TEXT)
	txt(ci, ("Relèvement : %03.0f" if is_fr else "Bearing: %03.0f") % c.bearing, x + 8.0, y + 86.0, 16.0, TEXT)
	if c.sunk:
		txt(ci, "COULÉ" if is_fr else "SUNK", x + 8.0, y + 106.0, 18.0, GREY)
	elif c.range_known:
		txt(ci, ("Distance :   %.2f MN" if is_fr else "Range:   %.2f nm") % SimTypes.dist_nm(p.pos, c.est), x + 8.0, y + 106.0, 16.0, TEXT)
		txt(ci, ("Route :      %03.0f" if is_fr else "Course:  %03.0f") % c.est_course, x + 8.0, y + 126.0, 16.0, TEXT)
		txt(ci, ("Vitesse :    %.0f nd" if is_fr else "Speed:   %.0f kt") % c.est_speed, x + 8.0, y + 146.0, 16.0, TEXT)
		txt(ci, "SOLUTION DE TIR" if is_fr else "FIRING SOLUTION", x + 8.0, y + 170.0, 16.0, GREEN)
	else:
		txt(ci, "Distance :   inconnue" if is_fr else "Range:   unknown", x + 8.0, y + 106.0, 16.0, TEXT)
		txt(ci, ("Suivi %.0f s / %.0f s" if is_fr else "Tracking %.0fs / %.0fs") % [c.track_time, SimTypes.TMA_TIME], x + 8.0, y + 126.0, 16.0, AMBER)
		txt(ci, "RELÈVEMENT SEUL" if is_fr else "BEARING ONLY", x + 8.0, y + 170.0, 16.0, AMBER)


static func load_texture_safe(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is Texture2D:
			return res as Texture2D
	if FileAccess.file_exists(path):
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null

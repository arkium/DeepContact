class_name TitleScreen
extends Control

signal mission_chosen(index: int)
signal lang_toggled
signal crt_toggled
signal faction_changed(faction: String)
signal campaign_new_requested
signal campaign_continue_requested

var selected: int = 0
var faction: String = "US_688"
var campaign: CampaignState = null
var _title_tex: Texture2D = null
var _mission_rects: Array[Rect2] = []
var _lang_rect: Rect2 = Rect2()
var _crt_rect: Rect2 = Rect2()
var _faction_688_rect: Rect2 = Rect2()
var _faction_alfa_rect: Rect2 = Rect2()
var _camp_new_rect: Rect2 = Rect2()
var _camp_cont_rect: Rect2 = Rect2()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_title_tex = RetroTheme.load_texture_safe("res://assets/textures/title.png")


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var pos: Vector2 = mb.position
			if _lang_rect.has_point(pos):
				lang_toggled.emit()
				return
			if _crt_rect.has_point(pos):
				crt_toggled.emit()
				return
			if _faction_688_rect.has_point(pos):
				faction = "US_688"
				faction_changed.emit(faction)
				return
			if _faction_alfa_rect.has_point(pos):
				faction = "USSR_ALFA"
				faction_changed.emit(faction)
				return
			if _camp_new_rect.has_point(pos):
				campaign_new_requested.emit()
				return
			if campaign != null and campaign.active and _camp_cont_rect.has_point(pos):
				campaign_continue_requested.emit()
				return
			for i: int in range(_mission_rects.size()):
				if _mission_rects[i].has_point(pos):
					selected = i
					mission_chosen.emit(i)
					return


func _draw() -> void:
	draw_rect(Rect2(0.0, 0.0, RetroTheme.W, RetroTheme.H), RetroTheme.BG, true)
	var mpos: Vector2 = get_local_mouse_position()
	var is_fr: bool = Lang.fr

	if _title_tex != null:
		var tw: float = _title_tex.get_width()
		var th: float = _title_tex.get_height()
		var src: Rect2 = Rect2(tw * 0.13, th * 0.08, tw * 0.74, th * 0.85)
		draw_texture_rect_region(_title_tex, Rect2(0.0, 0.0, RetroTheme.W, 308.0), src)

	RetroTheme.txt_c(self, "DEEP CONTACT", 514.0, 74.0, 66.0, Color(0.0, 0.0, 0.0, 0.7))
	RetroTheme.txt_c(self, "DEEP CONTACT", 512.0, 70.0, 66.0, RetroTheme.AMBER)
	RetroTheme.txt_c(
		self,
		Lang.t("688 & Alfa Attack Submarine Simulation", "Simulation de sous-marins d'attaque 688 & Alfa"),
		512.0, 104.0, 22.0, RetroTheme.TEXT
	)

	_crt_rect = Rect2(14.0, 10.0, 104.0, 24.0)
	RetroTheme.draw_button(self, _crt_rect, "CRT (F9)", Lang.crt_enabled, mpos)

	RetroTheme.txt(self, Lang.t("LANGUAGE", "LANGUE"), 868.0, 26.0, 16.0, RetroTheme.TEXT)
	_lang_rect = RetroTheme.draw_lang_button(self, 948.0, 10.0, is_fr, mpos)

	RetroTheme.bevel(self, 62.0, 314.0, 900.0, 396.0, RetroTheme.PANEL)

	# Boat / faction row
	RetroTheme.txt(self, Lang.t("BOAT:", "BÂTIMENT :"), 84.0, 344.0, 17.0, RetroTheme.GREY)
	_faction_688_rect = Rect2(184.0, 324.0, 240.0, 28.0)
	_faction_alfa_rect = Rect2(436.0, 324.0, 240.0, 28.0)
	RetroTheme.draw_button(
		self, _faction_688_rect,
		Lang.t("USS 688 (33kt / 1300ft)", "USS 688 (33nd / 1300pi)"),
		faction == "US_688", mpos
	)
	RetroTheme.draw_button(
		self, _faction_alfa_rect,
		Lang.t("K-123 ALFA (42kt / 2000ft)", "K-123 ALFA (42nd / 2000pi)"),
		faction == "USSR_ALFA", mpos
	)

	# Campaign row
	_camp_new_rect = Rect2(84.0, 360.0, 240.0, 28.0)
	_camp_cont_rect = Rect2(336.0, 360.0, 606.0, 28.0)
	RetroTheme.draw_button(
		self, _camp_new_rect,
		Lang.t("NEW CAMPAIGN", "NOUVELLE CAMPAGNE"),
		false, mpos
	)
	if campaign != null and campaign.active:
		var cont_lbl: String = Lang.t(
			"CONTINUE: %s | M%d | Hull %.0f%% | %s",
			"CONTINUER : %s | M%d | Coque %.0f%% | %s"
		) % [campaign.rank_name(is_fr), campaign.mission_idx + 1, campaign.hull_hp, campaign.sub_label(is_fr)]
		RetroTheme.draw_button(self, _camp_cont_rect, cont_lbl, true, mpos)
	else:
		RetroTheme.inset(self, _camp_cont_rect.position.x, _camp_cont_rect.position.y, _camp_cont_rect.size.x, _camp_cont_rect.size.y)
		var no_camp: String = Lang.t("No active campaign saved", "Aucune campagne en cours")
		if campaign != null and campaign.completed:
			no_camp = Lang.t("Campaign completed! Score %d (%s)", "Campagne terminée ! Score %d (%s)") % [campaign.total_score, campaign.rank_name(is_fr)]
		RetroTheme.txt_c(self, no_camp, _camp_cont_rect.position.x + _camp_cont_rect.size.x * 0.5, _camp_cont_rect.position.y + 19.0, 15.0, RetroTheme.GREY)

	RetroTheme.txt_c(self, Lang.t("SINGLE MISSIONS", "MISSIONS INDIVIDUELLES"), 512.0, 412.0, 22.0, RetroTheme.AMBER)

	_mission_rects.clear()
	var missions: Array[MissionDB.MissionDef] = MissionDB.load_all()
	var cols: int = 2
	var card_w: float = 420.0
	var card_h: float = 82.0
	for i: int in range(missions.size()):
		var m: MissionDB.MissionDef = missions[i]
		var col_i: int = i % cols
		var row_i: int = int(i / float(cols))
		var x: float = 84.0 + float(col_i) * 438.0
		var y: float = 426.0 + float(row_i) * 90.0
		var r: Rect2 = Rect2(x, y, card_w, card_h)
		_mission_rects.append(r)
		var is_sel: bool = (i == selected)
		var fill: Color = RetroTheme.PANEL_DARK
		if is_sel:
			fill = Color(0.20, 0.30, 0.22, 1.0)
		elif r.has_point(mpos):
			fill = Color(0.16, 0.20, 0.27, 1.0)
		RetroTheme.bevel(self, r.position.x, r.position.y, r.size.x, r.size.y, fill)
		RetroTheme.txt(self, m.title(is_fr), x + 12.0, y + 24.0, 19.0, RetroTheme.GREEN if is_sel else RetroTheme.TEXT)
		RetroTheme.txt(self, m.area(is_fr), x + 12.0, y + 44.0, 14.0, RetroTheme.GREY)
		var tags: PackedStringArray = m.tags_fr if is_fr else m.tags_en
		var tag_str: String = " · ".join(tags) if not tags.is_empty() else Lang.t("OPEN OCEAN", "HAUTE MER")
		if m.recommended_faction == "USSR_ALFA":
			tag_str += " · REC: ALFA"
		RetroTheme.txt(self, tag_str, x + 12.0, y + 66.0, 14.0, RetroTheme.CYAN if not tags.is_empty() else RetroTheme.DIM_GREEN)

	RetroTheme.txt_c(
		self,
		Lang.t("Up/Down + Enter or click a mission.   F7: Voice  F8: Sound  F9: CRT  F10: Lang", "Haut/Bas + Entrée ou clic.   F7 : Voix  F8 : Son  F9 : CRT  F10 : Langue"),
		512.0, 730.0, 16.0, RetroTheme.GREY
	)
	RetroTheme.txt_c(
		self,
		Lang.t("Choose US 688 or Soviet Alfa, single mission or dynamic campaign.", "Choisissez SNA 688 ou Alfa soviétique, mission libre ou campagne dynamique."),
		512.0, 754.0, 15.0, RetroTheme.DIM_GREEN
	)

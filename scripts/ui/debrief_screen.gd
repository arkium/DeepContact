class_name DebriefScreen
extends Control

signal return_requested
signal next_mission_requested

var world: SimWorld = null
var campaign: CampaignState = null
var campaign_summary: Dictionary = {}
var can_continue_campaign: bool = false
var _next_rect: Rect2 = Rect2(352.0, 556.0, 320.0, 32.0)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if can_continue_campaign and _next_rect.has_point(mb.position):
				next_mission_requested.emit()
				return
			return_requested.emit()


func _draw() -> void:
	draw_rect(Rect2(0.0, 0.0, RetroTheme.W, RetroTheme.H), RetroTheme.BG, true)
	if world == null:
		return
	var is_fr: bool = Lang.fr
	var mpos: Vector2 = get_local_mouse_position()
	RetroTheme.bevel(self, 142.0, 84.0, 740.0, 580.0, RetroTheme.PANEL)

	var status_str: String = Lang.t("MISSION ABORTED", "MISSION ABANDONNÉE")
	var status_col: Color = RetroTheme.AMBER
	if world.outcome == SimTypes.Outcome.WON:
		status_str = Lang.t("MISSION ACCOMPLISHED", "MISSION ACCOMPLIE")
		status_col = RetroTheme.GREEN
	elif world.outcome == SimTypes.Outcome.LOST:
		status_str = Lang.t("SUBMARINE LOST", "SOUS-MARIN PERDU")
		status_col = RetroTheme.RED

	RetroTheme.txt_c(self, Lang.t("DEBRIEFING", "COMPTE RENDU"), 512.0, 126.0, 28.0, RetroTheme.AMBER)
	RetroTheme.txt_c(self, status_str, 512.0, 174.0, 34.0, status_col)
	RetroTheme.txt_c(
		self,
		"%s  (%s)" % [MissionDB.get_mission(world.mission).title(is_fr), SimTypes.class_name_for(world.player_kind, is_fr)],
		512.0, 208.0, 20.0, RetroTheme.TEXT
	)

	var count_kind: Callable = func(k: SimTypes.Kind) -> int:
		var n: int = 0
		for s: SimTypes.Kind in world.sunk:
			if s == k:
				n += 1
		return n

	var sub_kills: int = int(count_kind.call(SimTypes.Kind.ALFA)) + int(count_kind.call(SimTypes.Kind.KILO)) + int(count_kind.call(SimTypes.Kind.AKULA)) + int(count_kind.call(SimTypes.Kind.TYPHOON))
	var lines: Array[Array] = [
		[Lang.t("Mission time: %s", "Durée de mission : %s") % RetroTheme.fmt_time(world.time), RetroTheme.TEXT],
		[Lang.t("Weapons fired: %d    Hits: %d", "Armes tirées : %d    Au but : %d") % [world.shots_fired, world.hits], RetroTheme.TEXT],
		[Lang.t("Merchants sunk: %d    Frigates sunk: %d", "Cargos coulés : %d    Frégates coulées : %d") % [int(count_kind.call(SimTypes.Kind.FREIGHTER)), int(count_kind.call(SimTypes.Kind.FRIGATE))], RetroTheme.TEXT],
		[Lang.t("Enemy submarines sunk: %d", "Sous-marins ennemis coulés : %d") % sub_kills, RetroTheme.TEXT],
		[Lang.t("Neutral ships sunk: %d", "Navires neutres coulés : %d") % world.neutrals_sunk, RetroTheme.RED if world.neutrals_sunk > 0 else RetroTheme.TEXT],
		[Lang.t("Hull integrity: %.0f%%", "Intégrité de la coque : %.0f %%") % maxf(world.player().hp, 0.0), RetroTheme.TEXT],
	]
	var y: float = 250.0
	for item: Array in lines:
		RetroTheme.txt_c(self, str(item[0]), 512.0, y, 20.0, item[1] as Color)
		y += 28.0

	RetroTheme.txt_c(self, "SCORE %d" % world.score, 512.0, y + 14.0, 30.0, RetroTheme.AMBER)

	if not campaign_summary.is_empty() and campaign != null:
		var cy: float = y + 54.0
		var camp_line: String = Lang.t(
			"CAMPAIGN: %s | Total %d pts | Hull refit %.0f%%",
			"CAMPAGNE : %s | Total %d pts | Coque après radoub %.0f %%"
		) % [campaign.rank_name(is_fr), campaign.total_score, float(campaign_summary.get("hull_after", 0.0))]
		RetroTheme.txt_c(self, camp_line, 512.0, cy, 18.0, RetroTheme.CYAN)
		if bool(campaign_summary.get("promoted", false)):
			RetroTheme.txt_c(self, Lang.t("PROMOTED TO %s!", "PROMU %s !") % campaign.rank_name(is_fr).to_upper(), 512.0, cy + 26.0, 18.0, RetroTheme.GREEN)
		elif bool(campaign_summary.get("completed", false)):
			RetroTheme.txt_c(self, Lang.t("CAMPAIGN VICTORY - ALL PATROLS COMPLETED!", "CAMPAGNE VICTORIEUSE - TOUTES PATROUILLES ACCOMPLIES !"), 512.0, cy + 26.0, 18.0, RetroTheme.GREEN)

	if can_continue_campaign:
		RetroTheme.draw_button(self, _next_rect, Lang.t("NEXT CAMPAIGN MISSION (ENTER)", "MISSION SUIVANTE (ENTRÉE)"), true, mpos)
		RetroTheme.txt_c(
			self,
			Lang.t("Esc or click outside: return to mission list", "Échap ou clic ailleurs : revenir au menu"),
			512.0, 624.0, 17.0, RetroTheme.GREY
		)
	else:
		RetroTheme.txt_c(
			self,
			Lang.t("Press Enter to return to the mission list", "Entrée pour revenir à la liste des missions"),
			512.0, 624.0, 20.0, RetroTheme.GREEN
		)

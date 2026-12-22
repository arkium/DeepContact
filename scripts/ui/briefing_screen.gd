class_name BriefingScreen
extends Control

signal launch_requested
signal back_requested
signal read_briefing_requested

var mission: int = 0
var player_kind: SimTypes.Kind = SimTypes.Kind.PLAYER_688
var campaign_note: String = ""
var _listen_rect: Rect2 = Rect2(382.0, 564.0, 260.0, 28.0)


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
			if _listen_rect.has_point(mb.position):
				read_briefing_requested.emit()
				return
			launch_requested.emit()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			back_requested.emit()


func _draw() -> void:
	draw_rect(Rect2(0.0, 0.0, RetroTheme.W, RetroTheme.H), RetroTheme.BG, true)
	var is_fr: bool = Lang.fr
	var m: MissionDB.MissionDef = MissionDB.get_mission(mission)
	RetroTheme.bevel(self, 112.0, 80.0, 800.0, 560.0, RetroTheme.PANEL)
	RetroTheme.txt_c(self, Lang.t("MISSION BRIEFING", "BRIEFING DE MISSION"), 512.0, 124.0, 32.0, RetroTheme.AMBER)
	RetroTheme.txt_c(self, m.title(is_fr), 512.0, 170.0, 28.0, RetroTheme.GREEN)
	RetroTheme.txt_c(self, m.area(is_fr), 512.0, 196.0, 18.0, RetroTheme.GREY)
	RetroTheme.inset(self, 152.0, 220.0, 720.0, 200.0)
	var orders: PackedStringArray = m.orders(is_fr)
	for i: int in range(orders.size()):
		RetroTheme.txt(self, orders[i], 172.0, 252.0 + float(i) * 30.0, 20.0, RetroTheme.TEXT)
	RetroTheme.txt_c(
		self,
		(Lang.t("OBJECTIVE: %s", "OBJECTIF : %s")) % m.objective(is_fr),
		512.0, 456.0, 22.0, RetroTheme.AMBER
	)
	var boat_str: String = SimTypes.class_name_for(player_kind, is_fr)
	var hour_i: int = int(m.clock_hours)
	var min_i: int = int((m.clock_hours - float(hour_i)) * 60.0)
	var env_str: String = Lang.t(
		"Boat: %s  |  Local %02d:%02d  |  Sea %d  |  Fog %.0f%%",
		"Bâtiment : %s  |  Heure %02d:%02d  |  Mer %d  |  Brume %.0f %%"
	) % [boat_str, hour_i, min_i, m.sea_state, m.fog * 100.0]
	RetroTheme.txt_c(self, env_str, 512.0, 488.0, 16.0, RetroTheme.CYAN)
	RetroTheme.txt_c(
		self,
		campaign_note if not campaign_note.is_empty() else Lang.t(
			"Loadout: 4 tubes (3 Mk48 + 1 Harpoon loaded), 14 Mk48, 4 Harpoon, 10 noisemakers",
			"Dotation : 4 tubes (3 Mk48 + 1 Harpoon chargés), 14 Mk48, 4 Harpoon, 10 leurres"
		),
		512.0, 514.0, 16.0, RetroTheme.GREY
	)
	RetroTheme.txt_c(
		self,
		Lang.t("Start: 150 ft, 5 knots, heading north", "Départ : 150 pieds, 5 nœuds, cap au nord"),
		512.0, 538.0, 16.0, RetroTheme.GREY
	)
	var mpos: Vector2 = get_local_mouse_position()
	var speaking: bool = AudioManager.is_speaking()
	var listen_lbl: String = Lang.t("STOP VOICE (V)", "ARRÊTER VOIX (V)") if speaking else Lang.t("LISTEN BRIEFING (V)", "ÉCOUTER BRIEFING (V)")
	RetroTheme.draw_button(self, _listen_rect, listen_lbl, speaking, mpos)
	RetroTheme.txt_c(
		self,
		Lang.t("Press Enter (or click) to take command   -   Esc: back", "Entrée (ou clic) pour prendre le commandement   -   Échap : retour"),
		512.0, 622.0, 20.0, RetroTheme.GREEN
	)

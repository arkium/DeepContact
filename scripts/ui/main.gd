extends Control

enum Screen {
	TITLE,
	BRIEFING,
	PLAYING,
	DEBRIEF,
}

const COMPS: Array[int] = [1, 2, 4, 8, 16, 32]
const HOLD_DELAY: float = 0.35

var screen: Screen = Screen.TITLE
var selected_mission: int = 0
var selected_faction: String = "US_688"
var campaign: CampaignState = null
var campaign_mode: bool = false
var world: SimWorld = null
var comp_idx: int = 0
var paused: bool = false
var _hold: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0])
var _ballast_cd: float = 0.0
var _ack_timer: float = 0.0
var _ack_hdg_dirty: bool = false
var _ack_spd_dirty: bool = false
var _ack_dep_dirty: bool = false
var _shake_t: float = 0.0
var _shake_dur: float = 0.0
var _shake_amp: float = 0.0
var _shake_rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _title_screen: TitleScreen = null
var _briefing_screen: BriefingScreen = null
var _game_hud: GameHud = null
var _debrief_screen: DebriefScreen = null
var _overlay_layer: Control = null
var _crt_rect: ColorRect = null


class OverlayCanvas:
	extends Control
	var hud: GameHud = null

	func _draw() -> void:
		if hud != null and hud.visible:
			hud.draw_overlays(self)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	campaign = CampaignState.load_saved()
	world = SimWorld.new(0)

	_title_screen = TitleScreen.new()
	_title_screen.faction = selected_faction
	_title_screen.campaign = campaign
	_title_screen.mission_chosen.connect(_on_mission_chosen)
	_title_screen.lang_toggled.connect(_on_toggle_lang)
	_title_screen.crt_toggled.connect(_on_toggle_crt)
	_title_screen.faction_changed.connect(_on_faction_changed)
	_title_screen.campaign_new_requested.connect(_on_campaign_new)
	_title_screen.campaign_continue_requested.connect(_on_campaign_continue)
	add_child(_title_screen)

	_briefing_screen = BriefingScreen.new()
	_briefing_screen.launch_requested.connect(_on_launch_mission)
	_briefing_screen.back_requested.connect(_on_back_to_title)
	_briefing_screen.read_briefing_requested.connect(_on_read_briefing)
	add_child(_briefing_screen)

	_game_hud = GameHud.new()
	_game_hud.action_requested.connect(_on_hud_action)
	_game_hud.set_world(world)
	add_child(_game_hud)

	_debrief_screen = DebriefScreen.new()
	_debrief_screen.return_requested.connect(_on_back_to_title)
	_debrief_screen.next_mission_requested.connect(_on_campaign_next_mission)
	_debrief_screen.world = world
	add_child(_debrief_screen)

	var ov: OverlayCanvas = OverlayCanvas.new()
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.hud = _game_hud
	add_child(ov)
	_overlay_layer = ov

	_crt_rect = ColorRect.new()
	_crt_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_crt_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader: Shader = load("res://assets/shaders/crt_retro.gdshader") as Shader
	if shader != null:
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = shader
		_crt_rect.material = mat
	_crt_rect.visible = Lang.crt_enabled
	add_child(_crt_rect)

	_set_screen(Screen.TITLE)


func _set_screen(s: Screen) -> void:
	screen = s
	_title_screen.visible = (s == Screen.TITLE)
	_briefing_screen.visible = (s == Screen.BRIEFING)
	_game_hud.visible = (s == Screen.PLAYING)
	_debrief_screen.visible = (s == Screen.DEBRIEF)
	_overlay_layer.visible = (s == Screen.PLAYING)


func start_mission(mission_idx: int) -> void:
	AudioManager.stop_speech()
	selected_mission = mission_idx
	var pk: SimTypes.Kind = _active_player_kind()
	world = SimWorld.new(mission_idx, -1, pk)
	if campaign_mode and campaign != null:
		world.apply_campaign_loadout(campaign)
	comp_idx = 0
	AudioManager.time_comp = COMPS[comp_idx]
	paused = false
	_ack_timer = 0.0
	_ack_hdg_dirty = false
	_ack_spd_dirty = false
	_ack_dep_dirty = false
	_shake_t = 0.0
	_game_hud.position = Vector2.ZERO
	_game_hud.comp = COMPS[comp_idx]
	_game_hud.paused = false
	_game_hud.help_open = false
	_game_hud.torp_danger = 0.0
	_game_hud.clear_tab_alerts()
	_game_hud.set_world(world)
	_game_hud.set_station(RetroTheme.Station.CONN)
	_debrief_screen.world = world
	_debrief_screen.campaign_summary = {}
	_debrief_screen.can_continue_campaign = false
	_set_screen(Screen.PLAYING)


func _active_player_kind() -> SimTypes.Kind:
	if campaign_mode and campaign != null:
		return campaign.player_kind()
	return SimTypes.Kind.PLAYER_ALFA if selected_faction == "USSR_ALFA" else SimTypes.Kind.PLAYER_688


func _sync_briefing(idx: int) -> void:
	selected_mission = idx
	_briefing_screen.mission = idx
	_briefing_screen.player_kind = _active_player_kind()
	if campaign_mode and campaign != null:
		_briefing_screen.campaign_note = Lang.t(
			"Campaign (%s) | Hull %.0f%% | Mk48:%d Harpoon:%d Decoys:%d",
			"Campagne (%s) | Coque %.0f%% | Mk48:%d Harpoon:%d Leurres:%d"
		) % [campaign.rank_name(Lang.fr), campaign.hull_hp, campaign.mk48_stock, campaign.harpoon_stock, campaign.decoy_stock]
	else:
		_briefing_screen.campaign_note = ""


func set_station(idx: int) -> void:
	_game_hud.set_station(clampi(idx, 0, 5) as RetroTheme.Station)


func _on_faction_changed(f: String) -> void:
	selected_faction = f
	AudioManager.play_sfx(SimTypes.Sfx.CLICK)


func _on_campaign_new() -> void:
	if campaign == null:
		campaign = CampaignState.new()
	campaign.start_new(selected_faction)
	campaign_mode = true
	_title_screen.campaign = campaign
	_sync_briefing(campaign.mission_idx)
	AudioManager.play_sfx(SimTypes.Sfx.CLICK)
	_set_screen(Screen.BRIEFING)


func _on_campaign_continue() -> void:
	if campaign == null or not campaign.active:
		return
	campaign_mode = true
	selected_faction = campaign.faction
	_title_screen.faction = campaign.faction
	_sync_briefing(campaign.mission_idx)
	AudioManager.play_sfx(SimTypes.Sfx.CLICK)
	_set_screen(Screen.BRIEFING)


func _on_campaign_next_mission() -> void:
	if campaign == null or not campaign.active:
		_on_back_to_title()
		return
	campaign_mode = true
	_sync_briefing(campaign.mission_idx)
	AudioManager.play_sfx(SimTypes.Sfx.CLICK)
	_set_screen(Screen.BRIEFING)


func _enter_debrief() -> void:
	if campaign_mode and campaign != null:
		var total_m: int = MissionDB.load_all().size()
		var res: Dictionary = campaign.apply_mission_result(world, total_m)
		_debrief_screen.campaign = campaign
		_debrief_screen.campaign_summary = res
		_debrief_screen.can_continue_campaign = (world.outcome == SimTypes.Outcome.WON and campaign.active and not campaign.completed)
		_title_screen.campaign = campaign
	else:
		_debrief_screen.campaign_summary = {}
		_debrief_screen.can_continue_campaign = false
	_set_screen(Screen.DEBRIEF)


func _on_mission_chosen(idx: int) -> void:
	campaign_mode = false
	_sync_briefing(idx)
	AudioManager.play_sfx(SimTypes.Sfx.CLICK)
	_set_screen(Screen.BRIEFING)


func _on_launch_mission() -> void:
	start_mission(selected_mission)
	AudioManager.play_sfx(SimTypes.Sfx.DIVE_KLAXON)


func _on_back_to_title() -> void:
	AudioManager.stop_speech()
	AudioManager.play_sfx(SimTypes.Sfx.CLICK)
	_set_screen(Screen.TITLE)


func _on_read_briefing() -> void:
	if AudioManager.is_speaking():
		AudioManager.stop_speech()
		return
	var is_fr: bool = Lang.fr
	var m: MissionDB.MissionDef = MissionDB.get_mission(selected_mission)
	var parts: PackedStringArray = PackedStringArray()
	parts.append(m.title(is_fr))
	parts.append(m.area(is_fr))
	for line: String in m.orders(is_fr):
		parts.append(line)
	parts.append((Lang.t("Objective: %s", "Objectif : %s")) % m.objective(is_fr))
	AudioManager.speak(". ".join(parts), "radio", 2, is_fr)


func _on_read_radio_orders() -> void:
	if AudioManager.is_speaking():
		AudioManager.stop_speech()
		return
	var is_fr: bool = Lang.fr
	var m: MissionDB.MissionDef = MissionDB.get_mission(world.mission)
	var parts: PackedStringArray = PackedStringArray()
	parts.append(m.title(is_fr))
	for line: String in m.orders(is_fr):
		parts.append(line)
	parts.append((Lang.t("Objective: %s", "Objectif : %s")) % m.objective(is_fr))
	AudioManager.speak(". ".join(parts), "radio", 2, is_fr)


func _toggle_voice() -> void:
	Lang.toggle_voice()
	if not Lang.voice_enabled:
		AudioManager.stop_speech()
	AudioManager.play_sfx(SimTypes.Sfx.CLICK)
	_game_hud.refresh()


func _on_toggle_lang() -> void:
	Lang.toggle()
	AudioManager.play_sfx(SimTypes.Sfx.CLICK)
	_game_hud.refresh()


func _on_toggle_crt() -> void:
	Lang.toggle_crt()
	_crt_rect.visible = Lang.crt_enabled
	AudioManager.play_sfx(SimTypes.Sfx.CLICK)


func _on_hud_action(action: String, arg: Variant) -> void:
	if paused:
		if action == "lang":
			_on_toggle_lang()
		elif action == "crt":
			_on_toggle_crt()
		elif action == "mute":
			AudioManager.toggle_mute()
		elif action == "voice":
			_toggle_voice()
		return
	_apply_action(action, arg)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var k: InputEventKey = event
	if not k.pressed or k.echo:
		return

	if k.keycode == KEY_F7:
		_toggle_voice()
		return
	if k.keycode == KEY_F8:
		AudioManager.toggle_mute()
		_game_hud.refresh()
		return
	if k.keycode == KEY_F9:
		_on_toggle_crt()
		_game_hud.refresh()
		return
	if k.keycode == KEY_F10:
		_on_toggle_lang()
		return

	match screen:
		Screen.TITLE:
			var m_count: int = maxi(MissionDB.load_all().size(), 1)
			if k.keycode == KEY_UP:
				selected_mission = posmod(selected_mission - 1, m_count)
				_title_screen.selected = selected_mission
				AudioManager.play_sfx(SimTypes.Sfx.CLICK)
			elif k.keycode == KEY_DOWN:
				selected_mission = posmod(selected_mission + 1, m_count)
				_title_screen.selected = selected_mission
				AudioManager.play_sfx(SimTypes.Sfx.CLICK)
			elif k.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				_on_mission_chosen(selected_mission)
			elif k.keycode == KEY_ESCAPE:
				get_tree().quit()
		Screen.BRIEFING:
			if k.keycode == KEY_V:
				_on_read_briefing()
			elif k.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				_on_launch_mission()
			elif k.keycode == KEY_ESCAPE:
				_on_back_to_title()
		Screen.PLAYING:
			_handle_playing_key(k)
		Screen.DEBRIEF:
			if k.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and _debrief_screen.can_continue_campaign:
				_on_campaign_next_mission()
			elif k.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE, KEY_SPACE]:
				_on_back_to_title()


func _handle_playing_key(k: InputEventKey) -> void:
	if k.keycode == KEY_H:
		_apply_action("help", null)
		return
	if k.keycode == KEY_ESCAPE and world.outcome == SimTypes.Outcome.NONE:
		paused = not paused
		_game_hud.paused = paused
		_overlay_layer.queue_redraw()
		return
	if paused:
		if k.keycode == KEY_Q:
			paused = false
			_game_hud.paused = false
			_enter_debrief()
		return
	if world.outcome != SimTypes.Outcome.NONE and k.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		_enter_debrief()
		return

	var st_keys: Array[Key] = [KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6]
	for i: int in range(6):
		if k.keycode == st_keys[i]:
			_apply_action("station", i)
			return
	if k.keycode == KEY_TAB:
		_apply_action("station", (int(_game_hud.station) + 1) % 6)
	elif k.keycode in [KEY_0, KEY_KP_0]:
		_apply_action("set_speed", 0.0)
	elif k.keycode in [KEY_9, KEY_KP_9]:
		_apply_action("set_speed", SimTypes.player_max_speed(world.player_kind))
	elif k.keycode in [KEY_EQUAL, KEY_KP_ADD]:
		_apply_action("comp", 1)
	elif k.keycode in [KEY_MINUS, KEY_KP_SUBTRACT]:
		_apply_action("comp", -1)
	elif k.keycode == KEY_T:
		_apply_action("target", -1 if k.shift_pressed else 1)
	elif k.keycode == KEY_SPACE:
		_apply_action("ping", null)
	elif k.keycode in [KEY_1, KEY_2, KEY_3, KEY_4]:
		var tube_idx: int = [KEY_1, KEY_2, KEY_3, KEY_4].find(k.keycode)
		_apply_action("tube", tube_idx)
	elif k.keycode == KEY_M:
		_apply_action("choose", SimTypes.WKind.MK48)
	elif k.keycode == KEY_N:
		_apply_action("choose", SimTypes.WKind.HARPOON)
	elif k.keycode == KEY_L:
		_apply_action("load", null)
	elif k.keycode in [KEY_F, KEY_ENTER, KEY_KP_ENTER]:
		_apply_action("fire", null)
	elif k.keycode == KEY_D:
		_apply_action("decoy", null)
	elif k.keycode == KEY_P:
		_apply_action("scope", null)
	elif k.keycode == KEY_Z:
		if _game_hud.station == RetroTheme.Station.NAV:
			_apply_action("zoom", RetroTheme.ZOOMS.size() if _game_hud.zoom == 0 else -1)
		else:
			_apply_action("scope_zoom", null)
	elif k.keycode == KEY_V:
		_apply_action("radio_read_orders", null)
	elif k.keycode == KEY_X:
		_apply_action("esm", null)
	elif k.keycode == KEY_R:
		_apply_action("radar", null)
	elif k.keycode == KEY_G:
		_apply_action("stadimeter_toggle", null)


func _held_step(slot: int, neg_down: bool, pos_down: bool, step: float, rate: float, dt: float) -> float:
	var dir: float = 1.0 if (pos_down and not neg_down) else (-1.0 if (neg_down and not pos_down) else 0.0)
	if dir == 0.0:
		_hold[slot] = 0.0
		return 0.0
	var first: bool = (_hold[slot] == 0.0)
	_hold[slot] += dt
	if first:
		return dir * step
	if _hold[slot] > HOLD_DELAY:
		return dir * rate * dt
	return 0.0


func _process(delta: float) -> void:
	if screen == Screen.PLAYING and not paused:
		_ballast_cd -= delta
		if world.outcome == SimTypes.Outcome.NONE:
			var steer: float = _held_step(0, Input.is_key_pressed(KEY_LEFT), Input.is_key_pressed(KEY_RIGHT), 5.0, 45.0, delta)
			if steer != 0.0:
				_apply_action("steer", steer)
			var spd: float = _held_step(1, Input.is_key_pressed(KEY_DOWN), Input.is_key_pressed(KEY_UP), 1.0, 6.0, delta)
			if spd != 0.0:
				_apply_action("speed", spd)
			var dep_up: bool = Input.is_key_pressed(KEY_PAGEUP) or Input.is_key_pressed(KEY_W)
			var dep_dn: bool = Input.is_key_pressed(KEY_PAGEDOWN) or Input.is_key_pressed(KEY_S)
			var dep: float = _held_step(2, dep_up, dep_dn, 50.0, 150.0, delta)
			if dep != 0.0:
				_apply_action("depth", dep)
			var turn: float = -1.0 if Input.is_key_pressed(KEY_Q) else (1.0 if Input.is_key_pressed(KEY_E) else 0.0)
			if turn != 0.0:
				var rate: float = 15.0 if world.scope_zoom else 45.0
				_apply_action("scope_turn", turn * rate * delta)

		step_sim(delta)
		_process_ack_debounce(delta)
		_process_shake(delta)
		_game_hud.refresh()
		_overlay_layer.queue_redraw()
	else:
		_game_hud.position = Vector2.ZERO

	_update_ambient()


func _process_ack_debounce(delta: float) -> void:
	if _ack_timer <= 0.0:
		return
	_ack_timer -= delta
	if _ack_timer <= 0.0:
		_emit_pending_ack()


func _emit_pending_ack() -> void:
	var p: Vessel = world.player()
	var parts: PackedStringArray = PackedStringArray()
	if _ack_hdg_dirty:
		parts.append(Lang.t("Helm, heading %03.0f", "Barre, cap %03.0f") % p.ord_heading)
		_ack_hdg_dirty = false
	if _ack_spd_dirty:
		parts.append(Lang.t("speed %.0f knots", "vitesse %.0f nœuds") % p.ord_speed)
		_ack_spd_dirty = false
	if _ack_dep_dirty:
		parts.append(Lang.t("ordered depth %.0f feet", "immersion %.0f pieds") % p.ord_depth)
		_ack_dep_dirty = false
	if not parts.is_empty():
		AudioManager.speak(", ".join(parts), "conn", 0, Lang.fr)


func _process_shake(delta: float) -> void:
	if _shake_t <= 0.0:
		_game_hud.position = Vector2.ZERO
		return
	_shake_t = maxf(_shake_t - delta, 0.0)
	if _shake_t <= 0.0 or _shake_dur <= 0.0:
		_game_hud.position = Vector2.ZERO
		return
	var k: float = _shake_t / _shake_dur
	var amp: float = _shake_amp * k
	_game_hud.position = Vector2(_shake_rng.randf_range(-amp, amp), _shake_rng.randf_range(-amp, amp))


func _trigger_shake(amp: float, dur: float) -> void:
	if amp >= _shake_amp * (_shake_t / maxf(_shake_dur, 0.01)) or _shake_t <= 0.0:
		_shake_amp = amp
		_shake_dur = dur
		_shake_t = dur


func step_sim(dt_real: float) -> void:
	var sim_dt: float = minf(dt_real, 0.1) * float(COMPS[comp_idx])
	var n: int = maxi(1, ceili(sim_dt / 0.25))
	for _i: int in range(n):
		world.update(sim_dt / float(n))
	if world.urgent:
		world.urgent = false
		comp_idx = 0
		AudioManager.time_comp = COMPS[comp_idx]
		_game_hud.comp = COMPS[comp_idx]
	for e: SimTypes.Sfx in world.events:
		AudioManager.play_sfx(e)
		if e == SimTypes.Sfx.HIT:
			_trigger_shake(10.0, 0.55)
		elif e == SimTypes.Sfx.EXPLOSION and not world.explosions.is_empty():
			var last_exp: SimTypes.Explosion = world.explosions[world.explosions.size() - 1]
			var exp_d: float = SimTypes.dist_nm(world.player().pos, last_exp.pos)
			if exp_d < 8.0:
				_trigger_shake(clampf(7.0 - exp_d * 0.5, 2.5, 7.0), 0.35)
	world.events.clear()

	for ve: Dictionary in world.voice_events:
		var msg: String = str(ve.get("fr", "")) if Lang.fr else str(ve.get("en", ""))
		AudioManager.speak(msg, str(ve.get("role", "conn")), int(ve.get("priority", 1)), Lang.fr)
	world.voice_events.clear()

	for cat: SimTypes.LogCategory in world.new_log_categories:
		match cat:
			SimTypes.LogCategory.SONAR:
				_game_hud.flag_tab_alert(int(RetroTheme.Station.SONAR), false)
			SimTypes.LogCategory.WEAPONS:
				_game_hud.flag_tab_alert(int(RetroTheme.Station.WEAPONS), false)
			SimTypes.LogCategory.RADIO:
				_game_hud.flag_tab_alert(int(RetroTheme.Station.RADIO), false)
			SimTypes.LogCategory.ALERT:
				_game_hud.flag_tab_alert(int(RetroTheme.Station.CONN), true)
				_game_hud.flag_tab_alert(int(RetroTheme.Station.SONAR), true)
	world.new_log_categories.clear()


func _update_ambient() -> void:
	var playing: bool = (screen == Screen.PLAYING and not paused and world.outcome == SimTypes.Outcome.NONE)
	var ppos: Vector2 = world.player().pos
	var torp: float = 0.0
	for w: Weapon in world.weapons:
		if not w.player_side and w.warned and w.kind == SimTypes.WKind.ENEMY_TORP:
			torp = maxf(torp, 1.0 - SimTypes.dist_nm(ppos, w.pos) / 3.0)
	_game_hud.torp_danger = torp if playing else 0.0
	AudioManager.update_ambient(playing, world.player().speed, torp)


func _apply_action(action: String, arg: Variant) -> void:
	if action in ["tube", "choose", "target", "contact", "zoom", "scope_zoom", "comp", "comp_cycle", "lang", "help", "crt", "mute", "voice"]:
		world.events.append(SimTypes.Sfx.CLICK)
	elif action == "station" and int(arg) != int(_game_hud.station):
		world.events.append(SimTypes.Sfx.CLICK)

	if world.outcome != SimTypes.Outcome.NONE and not (action in ["station", "lang", "help", "crt", "mute", "voice", "radio_read_orders", "speak_text"]):
		return

	var p: Vessel = world.player()
	match action:
		"steer":
			p.ord_heading = SimTypes.wrap360(p.ord_heading + float(arg))
			_ack_hdg_dirty = true
			_ack_timer = 0.65
		"order_heading":
			p.ord_heading = SimTypes.wrap360(float(arg))
			world.events.append(SimTypes.Sfx.CLICK)
			_ack_hdg_dirty = true
			_ack_spd_dirty = false
			_ack_dep_dirty = false
			_ack_timer = 0.0
			_emit_pending_ack()
		"speed":
			p.ord_speed = clampf(p.ord_speed + float(arg), 0.0, SimTypes.player_max_speed(world.player_kind))
			_ack_spd_dirty = true
			_ack_timer = 0.65
		"set_speed", "order_speed":
			p.ord_speed = clampf(float(arg), 0.0, SimTypes.player_max_speed(world.player_kind))
			if action == "order_speed":
				world.events.append(SimTypes.Sfx.CLICK)
			_ack_spd_dirty = true
			_ack_hdg_dirty = false
			_ack_dep_dirty = false
			_ack_timer = 0.0
			_emit_pending_ack()
		"depth":
			_set_ordered_depth(p.ord_depth + float(arg))
			_ack_dep_dirty = true
			_ack_timer = 0.65
		"order_depth":
			_set_ordered_depth(float(arg))
			world.events.append(SimTypes.Sfx.CLICK)
			_ack_dep_dirty = true
			_ack_hdg_dirty = false
			_ack_spd_dirty = false
			_ack_timer = 0.0
			_emit_pending_ack()
		"station":
			_game_hud.set_station(clampi(int(arg), 0, 5) as RetroTheme.Station)
		"ping":
			world.ping()
		"target":
			world.cycle_target(int(arg))
		"contact":
			var ci: int = int(arg)
			if ci >= 0 and ci < world.contacts.size():
				world.target = ci
		"fire":
			world.fire()
		"load":
			world.load_tube()
		"tube":
			world.selected_tube = clampi(int(arg), 0, 3)
		"choose":
			world.load_choice = int(arg) as SimTypes.WKind
		"decoy":
			world.launch_decoy()
		"scope":
			world.toggle_periscope()
		"esm":
			world.toggle_esm()
		"radar":
			world.toggle_radar()
		"stadimeter_toggle":
			var scope_st: ScopeStation = _game_hud.get_station_control(RetroTheme.Station.SCOPE) as ScopeStation
			if scope_st != null:
				scope_st.toggle_stadimeter()
		"stadimeter_mark":
			world.apply_stadimeter_range(float(arg))
		"scope_zoom":
			world.scope_zoom = not world.scope_zoom
		"scope_turn":
			world.scope_bearing = SimTypes.wrap360(world.scope_bearing + float(arg))
		"comp":
			comp_idx = clampi(comp_idx + int(arg), 0, COMPS.size() - 1)
			AudioManager.time_comp = COMPS[comp_idx]
			_game_hud.comp = COMPS[comp_idx]
		"comp_cycle":
			comp_idx = (comp_idx + 1) % COMPS.size()
			AudioManager.time_comp = COMPS[comp_idx]
			_game_hud.comp = COMPS[comp_idx]
		"zoom":
			_game_hud.set_zoom(clampi(_game_hud.zoom + int(arg), 0, RetroTheme.ZOOMS.size() - 1))
		"lang":
			Lang.toggle()
		"crt":
			_on_toggle_crt()
		"mute":
			AudioManager.toggle_mute()
		"voice":
			_toggle_voice()
		"radio_read_orders":
			_on_read_radio_orders()
		"speak_text":
			var txt_to_speak: String = str(arg)
			if AudioManager.is_speaking():
				AudioManager.stop_speech()
			else:
				AudioManager.speak(txt_to_speak, "radio", 2, Lang.fr)
		"help":
			_game_hud.help_open = not _game_hud.help_open
			_overlay_layer.queue_redraw()


func _set_ordered_depth(new_raw: float) -> void:
	var p: Vessel = world.player()
	var old_d: float = p.ord_depth
	var new_d: float = clampf(new_raw, 0.0, SimTypes.player_max_depth_order(world.player_kind))
	if old_d <= SimTypes.SCOPE_MAX_DEPTH + 5.0 and new_d > SimTypes.SCOPE_MAX_DEPTH + 5.0:
		world.events.append(SimTypes.Sfx.DIVE_KLAXON)
	elif new_d != old_d and _ballast_cd <= 0.0:
		world.events.append(SimTypes.Sfx.BALLAST)
	if new_d != old_d:
		_ballast_cd = 2.0
	p.ord_depth = new_d

extends SceneTree


func _init() -> void:
	call_deferred("_run_smoke")


func _run_smoke() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		printerr("UI SMOKE FAILED: could not load res://scenes/main.tscn")
		quit(1)
		return

	var main_node: Node = packed.instantiate()
	if main_node == null or main_node.get_script() == null:
		printerr("UI SMOKE FAILED: could not instantiate Main scene with script")
		quit(1)
		return

	root.add_child(main_node)
	await process_frame

	var hud: Variant = main_node.get("_game_hud")
	if hud == null:
		printerr("UI SMOKE FAILED: _game_hud not initialized (script compile error?)")
		quit(1)
		return

	# Cycle briefing, faction, campaign, voice TTS (headless-safe), playing (all 6 stations + Phase 3), and debrief
	main_node.call("_on_faction_changed", "USSR_ALFA")
	main_node.call("_on_campaign_new")
	await process_frame
	main_node.call("_on_read_briefing")
	await process_frame

	# Start Mission 3 (Strait Ambush: bathymetry, neutrals, ESM/Radar/stadimeter)
	main_node.call("start_mission", 3)
	main_node.call("_apply_action", "order_heading", 120.0)
	main_node.call("_apply_action", "order_speed", 10.0)
	main_node.call("_apply_action", "order_depth", 60.0)
	var sim_w: Variant = main_node.get("world")
	sim_w.call("player").set("depth", 60.0)
	main_node.call("_apply_action", "scope", null)
	main_node.call("_apply_action", "esm", null)
	main_node.call("_apply_action", "radar", null)
	main_node.call("_apply_action", "stadimeter_toggle", null)
	main_node.call("_apply_action", "stadimeter_mark", 5.5)
	main_node.call("_apply_action", "radio_read_orders", null)
	main_node.call("_apply_action", "speak_text", "Test radio message")
	main_node.call("_apply_action", "voice", null)
	main_node.call("_apply_action", "voice", null)
	hud.set("torp_danger", 0.75)

	for st: int in range(6):
		main_node.call("set_station", st)
		main_node.call("step_sim", 0.05)
		await process_frame

	# Also smoke Mission 4 (Typhoon + Helicopter + Night)
	main_node.call("start_mission", 4)
	main_node.call("set_station", 2)
	main_node.call("step_sim", 0.05)
	await process_frame

	var am: Node = root.get_node_or_null("AudioManager")
	if am != null:
		am.call("stop_speech")
	if FileAccess.file_exists(CampaignState.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CampaignState.SAVE_PATH))

	main_node.call("_on_toggle_lang")
	await process_frame
	main_node.call("_on_toggle_crt")
	await process_frame
	main_node.call("_on_toggle_lang")
	main_node.call("_on_toggle_crt")
	await process_frame

	main_node.call("_set_screen", 3) # DEBRIEF
	await process_frame

	print("UI SMOKE TEST PASSED")
	quit(0)

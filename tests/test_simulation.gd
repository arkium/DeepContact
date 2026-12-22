extends SceneTree

var _failures: int = 0


func _assert_true(cond: bool, msg: String) -> void:
	if not cond:
		push_error("ASSERT FAILED: " + msg)
		printerr("ASSERT FAILED: " + msg)
		_failures += 1


func _init() -> void:
	_test_missions_play_out()
	_test_physics_and_sensors()
	_test_radio_trails_and_voice()
	_test_phase3_environment_units_and_campaign()
	if _failures == 0:
		print("ALL SIMULATION TESTS PASSED")
		quit(0)
	else:
		printerr("SIMULATION TESTS FAILED: %d failure(s)" % _failures)
		quit(1)


func _test_missions_play_out() -> void:
	for m: int in range(3):
		var w: SimWorld = SimWorld.new(m, 12345 + m)
		var t: float = 0.0
		while t < 2400.0 and w.outcome == SimTypes.Outcome.NONE:
			if absf(t - 120.0) < 0.1:
				w.ping()
			if t > 200.0 and fmod(t, 60.0) < 0.25:
				if w.target < 0 or w.contacts[w.target].sunk:
					w.cycle_target(1)
				for i: int in range(4):
					var slot: SimTypes.TubeSlot = w.tubes[i]
					if slot.state == SimTypes.TubeState.READY and slot.kind == SimTypes.WKind.MK48:
						w.selected_tube = i
						w.fire()
						break
					elif slot.state == SimTypes.TubeState.EMPTY:
						w.selected_tube = i
						w.load_choice = SimTypes.WKind.MK48
						w.load_tube()
			w.update(0.25)
			t += 0.25

		print("Mission %d -> outcome=%s t=%.0f hp=%.0f sunk=%d" % [m, str(w.outcome), w.time, w.player().hp, w.sunk.size()])
		if m == 0:
			_assert_true(w.outcome == SimTypes.Outcome.WON, "Mission 0 should be won by automated captain")
			_assert_true(w.sunk.size() >= 2, "Mission 0 should sink 2 merchants")


func _test_physics_and_sensors() -> void:
	# 1. Cavitation threshold (8 kt + depth / 60 ft)
	var v: Vessel = Vessel.new(SimTypes.Kind.PLAYER_688, 0.0, 0.0, 0.0, 10.0, 60.0)
	_assert_true(v.cavitating(), "10 kt at 60 ft should cavitate (threshold 9 kt)")
	v.depth = 300.0
	_assert_true(not v.cavitating(), "10 kt at 300 ft should not cavitate (threshold 13 kt)")

	# 2. Thermal layer attenuation
	var same_layer: float = SimTypes.passive_signal(110.0, 4.0, false)
	var cross_layer: float = SimTypes.passive_signal(110.0, 4.0, true)
	_assert_true(is_equal_approx(same_layer - cross_layer, SimTypes.LAYER_LOSS), "Thermal layer should attenuate by LAYER_LOSS")

	# 3. Wire break above 20 kt
	var w: SimWorld = SimWorld.new(0, 99)
	w.selected_tube = 0
	w.ping()
	w.cycle_target(1)
	var fired: bool = w.fire()
	_assert_true(fired, "Tube 0 Mk48 should fire")
	_assert_true(w.weapons.size() == 1 and w.weapons[0].wire, "Mk48 should start on the wire")
	w.player().speed = 25.0
	w.player().ord_speed = 25.0
	w.update(0.25)
	_assert_true(w.weapons.is_empty() or not w.weapons[0].wire, "Wire should part above 20 kt")

	# 4. Periscope depth limit
	var wp: SimWorld = SimWorld.new(0, 77)
	wp.toggle_periscope()
	_assert_true(not wp.periscope_up, "Cannot raise scope at 150 ft")
	wp.player().depth = 60.0
	wp.toggle_periscope()
	_assert_true(wp.periscope_up, "Can raise scope at 60 ft")

	# 5. Decoy launch & depletion
	var wd: SimWorld = SimWorld.new(0, 55)
	wd.launch_decoy()
	_assert_true(wd.decoys_left == 9, "Decoy count should decrement")
	_assert_true(wd.weapons.size() == 1 and wd.weapons[0].kind == SimTypes.WKind.DECOY, "Decoy should spawn in world")


func _test_radio_trails_and_voice() -> void:
	# 1. Log category inference
	_assert_true(SimTypes.infer_category("Sonar: new contact Sierra 1") == SimTypes.LogCategory.SONAR, "Sonar category")
	_assert_true(SimTypes.infer_category("Weapons: tube 1 fired") == SimTypes.LogCategory.WEAPONS, "Weapons category")
	_assert_true(SimTypes.infer_category("Radio: [FLASH] TEST") == SimTypes.LogCategory.RADIO, "Radio category")
	_assert_true(SimTypes.infer_category("SONAR: TORPEDO IN THE WATER! BEARING 090") == SimTypes.LogCategory.ALERT, "Alert category")

	# 2. Radio flashes (time, periscope, half_goal) without duplicates
	var w1: SimWorld = SimWorld.new(1, 101)
	w1.voice_events.clear()
	w1.events.clear()
	for _i: int in range(260):
		w1.update(0.25) # 65s -> triggers 60s time flash
	var time_delivered: int = 0
	for rm: SimTypes.RadioMessage in w1.radio_messages:
		if rm.delivered:
			time_delivered += 1
	_assert_true(time_delivered == 1, "Mission 1 should deliver 60s time flash once")
	var morse_count: int = 0
	for ev: SimTypes.Sfx in w1.events:
		if ev == SimTypes.Sfx.RADIO_MORSE:
			morse_count += 1
	_assert_true(morse_count == 1, "Radio flash should emit RADIO_MORSE sfx")
	w1.player().depth = 60.0
	w1.toggle_periscope()
	w1.update(0.25)
	var scope_delivered: int = 0
	for rm: SimTypes.RadioMessage in w1.radio_messages:
		if rm.delivered:
			scope_delivered += 1
	_assert_true(scope_delivered == 2, "Periscope up at 60 ft should trigger periscope flash")

	# 3. Trail accumulation
	_assert_true(w1.player().trail.size() >= 3, "Player trail should accumulate every 15s")
	var w0: SimWorld = SimWorld.new(0, 101)
	w0.ping()
	for _i: int in range(70):
		w0.update(0.25)
	var has_contact_trail: bool = false
	for c: Contact in w0.contacts:
		if c.range_known and not c.trail.is_empty():
			has_contact_trail = true
			break
	_assert_true(has_contact_trail, "Ranged contact should accumulate trail")

	# 4. Voice events generation
	var wv: SimWorld = SimWorld.new(0, 42)
	wv.voice_events.clear()
	wv.say("SONAR: TORPEDO IN THE WATER! BEARING 180", "SONAR : TORPILLE À L'EAU ! RELÈVEMENT 180")
	_assert_true(wv.voice_events.size() == 1 and int(wv.voice_events[0]["priority"]) == 2, "Critical alert should queue priority-2 voice event")
	wv.say("Weapons: tube 1 is not ready", "Armes : le tube 1 n'est pas paré")
	_assert_true(wv.voice_events.size() == 1, "Minor error log should remain silent")


func _test_phase3_environment_units_and_campaign() -> void:
	# 1. Bathymetry, islands, shoals & LOS masking (Mission 3: Strait Ambush)
	var w3: SimWorld = SimWorld.new(3, 202)
	_assert_true(w3.bathymetry.has_features(), "Mission 3 should load bathymetry features")
	_assert_true(w3.bathymetry.is_land(Vector2(-5.5, 7.5)), "Bear Island center should be land")
	_assert_true(w3.bathymetry.depth_at(Vector2(-1.5, 5.5)) < 300.0, "Seamount should be shallower than 300 ft")
	_assert_true(w3.bathymetry.line_of_sight_blocked(Vector2(-9.0, 7.5), Vector2(0.0, 7.5)), "Island should block acoustic/visual LOS")
	w3.ping()
	_assert_true(w3.terrain_echoes.size() >= 2, "Active ping in strait should return terrain echoes")

	# 2. ESM & Radar masts + auto-retract on deep dive
	w3.player().depth = 60.0
	w3.toggle_esm()
	w3.toggle_radar()
	_assert_true(w3.esm_up and w3.radar_up, "ESM and Radar masts should raise at 60 ft")
	for _i: int in range(4):
		w3.update(0.25)
	_assert_true(not w3.esm_signals.is_empty(), "ESM should detect radar-emitting ships in strait")
	w3.player().depth = 120.0
	w3.update(0.25)
	_assert_true(not w3.esm_up and not w3.radar_up, "ESM and Radar masts should auto-retract deeper than 65 ft")

	# 3. Day/Night/Fog visibility & manual stadimeter
	var w4: SimWorld = SimWorld.new(4, 303) # Typhoon Hunt (night 23:00, fog 0.2)
	_assert_true(w4.light_factor() < 0.4, "Night mission should have low light_factor")
	_assert_true(w4.visual_range_nm(false) < 4.0, "Night + fog should reduce unzoomed visual range")
	w3.player().depth = 60.0
	w3.periscope_up = true
	w3.scope_bearing = SimTypes.bearing(w3.player().pos, w3.vessels[1].pos)
	var stadi_ok: bool = w3.apply_stadimeter_range(6.4)
	_assert_true(stadi_ok and w3.target >= 0 and w3.contacts[w3.target].range_known, "Stadimeter should set range_known on targeted surface contact")

	# 4. Helicopter ASW dipping & sonobuoy drop
	var has_helo: bool = false
	for v: Vessel in w4.vessels:
		if v.kind == SimTypes.Kind.HELICOPTER:
			has_helo = true
			v.has_known = true
			v.known = Vector2(0.5, 11.5)
			v.known_age = 0.0
			v.hover_timer = 0.1
			break
	_assert_true(has_helo, "Mission 4 should include an ASW Helicopter")
	w4.update(0.25)
	var has_buoy: bool = false
	for wp: Weapon in w4.weapons:
		if wp.kind == SimTypes.WKind.SONOBUOY:
			has_buoy = true
			break
	_assert_true(has_buoy, "Dipping helicopter near known datum should deploy a sonobuoy")

	# 5. Neutral penalty & Typhoon double hull (200 HP)
	_assert_true(SimTypes.vessel_spec(SimTypes.Kind.TYPHOON).hp == 200.0, "Typhoon should have 200 HP double hull")
	_assert_true(SimTypes.vessel_spec(SimTypes.Kind.KILO).score == 1200, "Kilo spec loaded")
	_assert_true(SimTypes.vessel_spec(SimTypes.Kind.AKULA).score == 1800, "Akula spec loaded")
	w3.call("_damage", 1, 150.0) # vessel 1 in Mission 3 is Neutral
	_assert_true(w3.neutrals_sunk == 1 and w3.score < 0, "Sinking neutral ship should increment neutrals_sunk and penalize score")

	# 6. Player Alfa capabilities (42 kt, 2000 ft test depth)
	var wa: SimWorld = SimWorld.new(5, 404, SimTypes.Kind.PLAYER_ALFA)
	_assert_true(SimTypes.player_max_speed(wa.player_kind) == 42.0, "Player Alfa max speed should be 42 kt")
	_assert_true(SimTypes.player_test_depth(wa.player_kind) == 2000.0, "Player Alfa test depth should be 2000 ft")
	wa.player().depth = 1600.0
	wa.update(0.25)
	_assert_true(wa.player().hp == 100.0, "Player Alfa should take zero hull damage at 1600 ft")

	# 7. Dynamic Campaign persistence & progression
	var camp: CampaignState = CampaignState.new()
	camp.start_new("USSR_ALFA")
	_assert_true(camp.active and camp.player_kind() == SimTypes.Kind.PLAYER_ALFA, "Campaign should start with USSR_ALFA")
	wa.outcome = SimTypes.Outcome.WON
	wa.score = 1500
	wa.player().hp = 70.0
	var res: Dictionary = camp.apply_mission_result(wa, 6)
	_assert_true(bool(res["won"]) and bool(res["promoted"]) and camp.mission_idx == 1, "Winning mission should promote and advance campaign")
	_assert_true(is_equal_approx(camp.hull_hp, 100.0), "Hull refit should cap at 100%")
	var reloaded: CampaignState = CampaignState.load_saved()
	_assert_true(reloaded.active and reloaded.faction == "USSR_ALFA" and reloaded.mission_idx == 1, "Campaign should persist to user://campaign.json")
	var camp_path: String = ProjectSettings.globalize_path(CampaignState.SAVE_PATH)
	if FileAccess.file_exists(CampaignState.SAVE_PATH):
		DirAccess.remove_absolute(camp_path)

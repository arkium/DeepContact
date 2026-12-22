extends SceneTree
## Génère les captures d'écran du README dans docs/screenshots/.
## À lancer SANS --headless (le rendu est nécessaire) :
##   .\Godot_v4.7.2-stable_win64_console.exe --path . --script res://tools/capture_screenshots.gd
## Le son, la voix, la langue (FR) et le filtre CRT sont forcés pour la session
## sans modifier les réglages enregistrés du joueur.

const OUT_DIR: String = "res://docs/screenshots/"
const SIM_STEP: float = 0.1
const MAX_COMP_IDX: int = 5

var _main: Node = null


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		printerr("CAPTURE FAILED: could not load res://scenes/main.tscn")
		quit(1)
		return

	var lang: Node = root.get_node_or_null("Lang")
	if lang != null:
		lang.set("fr", true)
		lang.set("crt_enabled", true)
		lang.set("voice_enabled", false)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), true)

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))

	_main = packed.instantiate()
	root.add_child(_main)
	await _settle(10)

	# 1. Écran titre
	await _shot("01_titre.png")

	# 2. Briefing de la mission 2 (Attaque de convoi)
	_main.call("_on_mission_chosen", 1)
	await _shot("02_briefing.png")

	# 3. Mission 2 en cours : on laisse la simulation tourner pour remplir sonar et carte,
	#    puis on tire une Mk48 filoguidée pour qu'elle apparaisse sur la carte et aux armes.
	_main.call("start_mission", 1)
	_main.call("_apply_action", "order_heading", 20.0)
	_main.call("_apply_action", "order_speed", 6.0)
	_main.call("_apply_action", "order_depth", 200.0)
	_advance(420.0)
	_main.call("_apply_action", "target", 1)
	_main.call("_apply_action", "tube", 0)
	_main.call("_apply_action", "fire", null)
	_advance(90.0)
	_main.call("_apply_action", "zoom", 1)

	_main.call("set_station", 0)
	await _shot("03_poste_central.png")
	_main.call("set_station", 1)
	await _shot("04_sonar.png")
	_main.call("set_station", 2)
	await _shot("05_carte_tactique.png")
	_main.call("set_station", 3)
	await _shot("06_armes.png")
	_main.call("set_station", 5)
	await _shot("07_radio.png")

	# 4. Périscope : mission 2 relancée, sous-marin placé à ~3 MN au sud du convoi,
	#    à l'immersion périscopique, périscope pointé sur le premier cargo.
	_main.call("start_mission", 1)
	var world: SimWorld = _main.get("world") as SimWorld
	var me: Vessel = world.player()
	var cargo: Vessel = null
	for v: Vessel in world.vessels:
		if v.kind == SimTypes.Kind.FREIGHTER and v.alive:
			cargo = v
			break
	if cargo != null:
		me.pos = cargo.pos + Vector2(-1.0, -2.8)
	me.depth = 60.0
	me.heading = 20.0
	_main.call("_apply_action", "order_heading", 20.0)
	_main.call("_apply_action", "order_depth", 60.0)
	_main.call("_apply_action", "order_speed", 3.0)
	_advance(60.0)
	me.depth = 60.0
	_main.call("_apply_action", "scope", null)
	_advance(10.0)
	if cargo != null:
		world.scope_bearing = SimTypes.bearing(me.pos, cargo.pos)
	_main.call("set_station", 4)
	await _shot("08_periscope.png")

	me = null
	cargo = null
	world = null
	_main.queue_free()
	_main = null
	await _settle(2)
	print("CAPTURE DONE -> ", ProjectSettings.globalize_path(OUT_DIR))
	quit(0)


## Fait avancer la simulation de `sim_seconds` secondes à compression maximale.
func _advance(sim_seconds: float) -> void:
	var done: float = 0.0
	while done < sim_seconds:
		_main.set("comp_idx", MAX_COMP_IDX)
		_main.call("step_sim", SIM_STEP)
		done += SIM_STEP * 32.0
	_main.set("comp_idx", 0)


func _settle(frames: int) -> void:
	for _i: int in range(frames):
		await process_frame


func _shot(file_name: String) -> void:
	await _settle(6)
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	var path: String = ProjectSettings.globalize_path(OUT_DIR + file_name)
	var err: Error = img.save_png(path)
	if err != OK:
		printerr("CAPTURE FAILED: ", path, " (", error_string(err), ")")
	else:
		print("saved ", path)

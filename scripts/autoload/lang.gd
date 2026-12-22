extends Node

signal language_changed(is_fr: bool)

const SETTINGS_PATH: String = "user://settings.cfg"

var fr: bool = true
var crt_enabled: bool = true
var voice_enabled: bool = true


func _ready() -> void:
	load_settings()


func t(en: String, fr_str: String) -> String:
	return fr_str if fr else en


func toggle() -> void:
	fr = not fr
	save_settings()
	language_changed.emit(fr)


func toggle_crt() -> void:
	crt_enabled = not crt_enabled
	save_settings()


func toggle_voice() -> void:
	voice_enabled = not voice_enabled
	save_settings()


func load_settings() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		fr = bool(cfg.get_value("ui", "fr", true))
		crt_enabled = bool(cfg.get_value("ui", "crt", true))
		voice_enabled = bool(cfg.get_value("ui", "voice", true))


func save_settings() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("ui", "fr", fr)
	cfg.set_value("ui", "crt", crt_enabled)
	cfg.set_value("ui", "voice", voice_enabled)
	cfg.save(SETTINGS_PATH)

extends Node

var muted: bool = false
var time_comp: int = 1
var _headless: bool = false
var _streams: Dictionary = {}
var _sfx_pool: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0
var _hum_player: AudioStreamPlayer = null
var _flow_player: AudioStreamPlayer = null
var _whine_player: AudioStreamPlayer = null
var _ambient_on: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _last_play_ms: Dictionary = {}
var _tts_available: bool = false
var _voice_fr: String = ""
var _voice_en: String = ""
var _last_speak_ms: int = 0
var _speak_queue_est_end_ms: int = 0


func _ready() -> void:
	_rng.randomize()
	_headless = DisplayServer.get_name() == "headless"
	if _headless:
		return

	var keys: PackedStringArray = PackedStringArray([
		"ping", "enemy_ping", "explosion", "hit", "launch", "missile",
		"alarm", "general_alarm", "dive_klaxon", "contact", "click",
		"load", "tube_ready", "decoy", "periscope", "ballast", "creak",
		"won", "lost", "hum", "flow", "whine",
		"radio_squelch", "radio_beep", "radio_morse",
		"radar_sweep", "esm_alert", "helo_dip"
	])
	for k: String in keys:
		var loop: bool = k in ["hum", "flow", "whine"]
		var wav_stream: AudioStreamWAV = _load_wav("res://assets/audio/%s.wav" % k, loop)
		if wav_stream != null:
			_streams[k] = wav_stream

	for _i: int in range(8):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		add_child(p)
		_sfx_pool.append(p)

	_hum_player = _make_loop_player("hum")
	_flow_player = _make_loop_player("flow")
	_whine_player = _make_loop_player("whine")

	_init_tts()


func _init_tts() -> void:
	_tts_available = DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH)
	if not _tts_available:
		return
	var fr_voices: PackedStringArray = DisplayServer.tts_get_voices_for_language("fr")
	if not fr_voices.is_empty():
		_voice_fr = fr_voices[0]
	var en_voices: PackedStringArray = DisplayServer.tts_get_voices_for_language("en")
	if not en_voices.is_empty():
		_voice_en = en_voices[0]
	if _voice_fr.is_empty() or _voice_en.is_empty():
		var all_voices: Array[Dictionary] = DisplayServer.tts_get_voices()
		for v: Dictionary in all_voices:
			var lang_str: String = str(v.get("language", "")).to_lower()
			var vid: String = str(v.get("id", ""))
			if _voice_fr.is_empty() and lang_str.begins_with("fr"):
				_voice_fr = vid
			elif _voice_en.is_empty() and lang_str.begins_with("en"):
				_voice_en = vid
		if _voice_fr.is_empty() and not all_voices.is_empty():
			_voice_fr = str(all_voices[0].get("id", ""))
		if _voice_en.is_empty() and not all_voices.is_empty():
			_voice_en = str(all_voices[0].get("id", ""))


func _make_loop_player(key: String) -> AudioStreamPlayer:
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	if _streams.has(key):
		p.stream = _streams[key] as AudioStream
	p.volume_db = -80.0
	add_child(p)
	return p


func _load_wav(path: String, loop: bool) -> AudioStreamWAV:
	if not FileAccess.file_exists(path):
		return null
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if bytes.size() <= 44:
		return null
	var rate: int = bytes.decode_u32(24)
	var data: PackedByteArray = bytes.slice(44)
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate if rate > 0 else 44100
	stream.stereo = false
	stream.data = data
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = int(data.size() / 2.0)
	return stream


func toggle_mute() -> void:
	muted = not muted
	if muted:
		stop_speech()
		if _ambient_on:
			_stop_ambient()


func play_sfx(s: SimTypes.Sfx) -> void:
	if _headless or muted:
		return
	var key: String = SimTypes.sfx_key(s)
	var vol: float = _sfx_volume(s)
	var critical: bool = s in [
		SimTypes.Sfx.ALARM,
		SimTypes.Sfx.HIT,
		SimTypes.Sfx.EXPLOSION,
		SimTypes.Sfx.WON,
		SimTypes.Sfx.LOST,
		SimTypes.Sfx.DIVE_KLAXON,
		SimTypes.Sfx.RADIO_MORSE,
	]
	var now_ms: int = Time.get_ticks_msec()
	if not critical and time_comp >= 8:
		var last_ms: int = int(_last_play_ms.get(key, -999999))
		if now_ms - last_ms < 400:
			return
		vol *= 0.45 if time_comp >= 16 else 0.65
	_last_play_ms[key] = now_ms

	var pitch: float = 1.0
	if s in [
		SimTypes.Sfx.CREAK,
		SimTypes.Sfx.EXPLOSION,
		SimTypes.Sfx.HIT,
		SimTypes.Sfx.CLICK,
		SimTypes.Sfx.BALLAST,
		SimTypes.Sfx.LOAD,
	]:
		pitch = _rng.randf_range(0.94, 1.06)

	if s == SimTypes.Sfx.HIT:
		_play_key("general_alarm", 0.7, 1.0)
	_play_key(key, vol, pitch)


func _sfx_volume(s: SimTypes.Sfx) -> float:
	match s:
		SimTypes.Sfx.PING:
			return 0.8
		SimTypes.Sfx.ENEMY_PING:
			return 0.6
		SimTypes.Sfx.EXPLOSION:
			return 0.9
		SimTypes.Sfx.HIT:
			return 1.0
		SimTypes.Sfx.LAUNCH, SimTypes.Sfx.MISSILE_LAUNCH, SimTypes.Sfx.CREAK:
			return 0.8
		SimTypes.Sfx.ALARM, SimTypes.Sfx.DIVE_KLAXON, SimTypes.Sfx.DECOY, SimTypes.Sfx.WON, SimTypes.Sfx.LOST:
			return 0.7
		SimTypes.Sfx.LOAD, SimTypes.Sfx.PERISCOPE, SimTypes.Sfx.RADIO_MORSE, SimTypes.Sfx.HELO_DIP:
			return 0.6
		SimTypes.Sfx.ESM_ALERT, SimTypes.Sfx.RADAR_SWEEP:
			return 0.45
		SimTypes.Sfx.RADIO_SQUELCH:
			return 0.38
		SimTypes.Sfx.RADIO_BEEP:
			return 0.25
		_:
			return 0.5


func _play_key(key: String, linear_vol: float, pitch: float = 1.0) -> void:
	if not _streams.has(key) or _sfx_pool.is_empty():
		return
	var p: AudioStreamPlayer = _sfx_pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _sfx_pool.size()
	p.stream = _streams[key] as AudioStream
	p.volume_db = linear_to_db(maxf(linear_vol, 0.001))
	p.pitch_scale = pitch
	p.play()


func is_speaking() -> bool:
	if _headless or not _tts_available:
		return false
	return DisplayServer.tts_is_speaking()


func stop_speech() -> void:
	if _headless or not _tts_available:
		return
	DisplayServer.tts_stop()
	_speak_queue_est_end_ms = 0


func speak(text: String, role: String = "conn", priority: int = 1, is_fr: bool = true, with_squelch: bool = true) -> void:
	if _headless or not _tts_available or muted or not Lang.voice_enabled:
		return
	var clean: String = text.strip_edges()
	if clean.is_empty():
		return
	if priority < 2 and time_comp > 4:
		return

	var voice: String = _voice_fr if is_fr else _voice_en
	if voice.is_empty():
		return

	var now_ms: int = Time.get_ticks_msec()
	var speaking: bool = DisplayServer.tts_is_speaking()
	var prof: Vector2 = _voice_profile(role)
	var formatted: String = _format_for_tts(clean, is_fr)
	var est_dur_ms: int = clampi(formatted.length() * 65, 900, 12000)

	if priority >= 2:
		DisplayServer.tts_stop()
		if with_squelch:
			_play_key("radio_squelch", 0.38, _rng.randf_range(0.96, 1.04))
		DisplayServer.tts_speak(formatted, voice, 85, prof.x, prof.y, 0, true)
		_last_speak_ms = now_ms
		_speak_queue_est_end_ms = now_ms + est_dur_ms
		return

	if priority == 1:
		if speaking and (now_ms - _last_speak_ms < 350 or _speak_queue_est_end_ms - now_ms > 5500):
			return
		if not speaking and with_squelch:
			_play_key("radio_squelch", 0.30, _rng.randf_range(0.96, 1.04))
		DisplayServer.tts_speak(formatted, voice, 78, prof.x, prof.y, 0, false)
		_last_speak_ms = now_ms
		_speak_queue_est_end_ms = maxi(now_ms, _speak_queue_est_end_ms) + est_dur_ms
		return

	# Priority 0: helm / dive acknowledgments
	if speaking or now_ms - _last_speak_ms < 1200:
		return
	if with_squelch:
		_play_key("radio_beep", 0.22, _rng.randf_range(0.97, 1.03))
	DisplayServer.tts_speak(formatted, voice, 72, prof.x, prof.y, 0, false)
	_last_speak_ms = now_ms
	_speak_queue_est_end_ms = now_ms + est_dur_ms


func _voice_profile(role: String) -> Vector2:
	match role:
		"sonar":
			return Vector2(1.05, 1.08)
		"weapons":
			return Vector2(0.92, 1.06)
		"conn":
			return Vector2(0.96, 1.02)
		"damage":
			return Vector2(0.88, 1.15)
		"radio":
			return Vector2(1.00, 1.00)
		"scope":
			return Vector2(1.04, 1.04)
	return Vector2(1.00, 1.02)


func _format_for_tts(text: String, is_fr: bool) -> String:
	var s: String = text.replace("[FLASH]", "Flash,").replace("Mk48", "Mark 48")
	if is_fr:
		s = s.replace(" MN", " milles nautiques") \
			.replace(" nd", " nœuds") \
			.replace(" pi", " pieds") \
			.replace(" %", " pour cent") \
			.replace("%", " pour cent")
	else:
		s = s.replace(" nm", " nautical miles") \
			.replace(" kt", " knots") \
			.replace(" ft", " feet") \
			.replace("%", " percent")
	return s


func update_ambient(playing: bool, speed: float, torp_threat: float) -> void:
	if _headless:
		return
	if not playing or muted:
		if _ambient_on:
			_stop_ambient()
		return
	if not _ambient_on:
		for p: AudioStreamPlayer in [_hum_player, _flow_player, _whine_player]:
			if p != null and p.stream != null:
				p.volume_db = -80.0
				p.play()
		_ambient_on = true

	var k: float = clampf(speed / SimTypes.PLAYER_MAX_SPEED, 0.0, 1.0)
	if _hum_player != null:
		_hum_player.volume_db = linear_to_db(0.25 + 0.35 * k)
	if _flow_player != null:
		_flow_player.volume_db = linear_to_db(0.05 + 0.55 * k * k)
	if _whine_player != null:
		var t_vol: float = clampf(torp_threat, 0.0, 1.0) * 0.6
		_whine_player.volume_db = -80.0 if t_vol <= 0.001 else linear_to_db(t_vol)


func _stop_ambient() -> void:
	for p: AudioStreamPlayer in [_hum_player, _flow_player, _whine_player]:
		if p != null:
			p.stop()
	_ambient_on = false

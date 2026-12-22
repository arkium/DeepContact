extends SceneTree

const RATE: int = 44100


class NoiseGen:
	var state: int = 0x12345678

	func next() -> float:
		state = (state ^ ((state << 13) & 0xFFFFFFFF)) & 0xFFFFFFFF
		state = (state ^ (state >> 17)) & 0xFFFFFFFF
		state = (state ^ ((state << 5) & 0xFFFFFFFF)) & 0xFFFFFFFF
		return (float(state) / 4294967295.0) * 2.0 - 1.0


class LpFilter:
	var value: float = 0.0

	func run(x: float, a: float) -> float:
		value += (x - value) * a
		return value


func _init() -> void:
	var out_dir: String = "res://assets/audio"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))

	_save_wav("ping", _ping())
	_save_wav("enemy_ping", _enemy_ping())
	_save_wav("explosion", _explosion(2.8, 0.05, 1.0))
	_save_wav("hit", _explosion(2.2, 0.12, 1.6))
	_save_wav("launch", _launch())
	_save_wav("missile", _missile())
	_save_wav("alarm", _alarm())
	_save_wav("general_alarm", _general_alarm())
	_save_wav("dive_klaxon", _dive_klaxon())
	_save_wav("contact", _contact())
	_save_wav("click", _click())
	_save_wav("load", _load_clank())
	_save_wav("tube_ready", _tube_ready())
	_save_wav("decoy", _decoy())
	_save_wav("periscope", _periscope())
	_save_wav("ballast", _ballast())
	_save_wav("creak", _creak())
	_save_wav("won", _jingle([[523.0, 0.18], [659.0, 0.18], [784.0, 0.18], [1047.0, 0.5]]))
	_save_wav("lost", _jingle([[392.0, 0.35], [349.0, 0.35], [311.0, 0.35], [262.0, 0.9]]))
	_save_wav("hum", _hum_loop())
	_save_wav("flow", _flow_loop())
	_save_wav("whine", _whine_loop())
	_save_wav("radio_squelch", _radio_squelch())
	_save_wav("radio_beep", _radio_beep())
	_save_wav("radio_morse", _radio_morse())
	_save_wav("radar_sweep", _radar_sweep())
	_save_wav("esm_alert", _esm_alert())
	_save_wav("helo_dip", _helo_dip())

	print("Generated 28 WAV files in assets/audio/")
	quit(0)


func _save_wav(name: String, samples: PackedFloat32Array) -> void:
	var n: int = samples.size()
	var data_len: int = n * 2
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(44 + data_len)

	bytes.encode_u8(0, 82) # R
	bytes.encode_u8(1, 73) # I
	bytes.encode_u8(2, 70) # F
	bytes.encode_u8(3, 70) # F
	bytes.encode_u32(4, 36 + data_len)
	bytes.encode_u8(8, 87) # W
	bytes.encode_u8(9, 65) # A
	bytes.encode_u8(10, 86) # V
	bytes.encode_u8(11, 69) # E
	bytes.encode_u8(12, 102) # f
	bytes.encode_u8(13, 109) # m
	bytes.encode_u8(14, 116) # t
	bytes.encode_u8(15, 32) # space
	bytes.encode_u32(16, 16)
	bytes.encode_u16(20, 1) # PCM
	bytes.encode_u16(22, 1) # mono
	bytes.encode_u32(24, RATE)
	bytes.encode_u32(28, RATE * 2)
	bytes.encode_u16(32, 2)
	bytes.encode_u16(34, 16)
	bytes.encode_u8(36, 100) # d
	bytes.encode_u8(37, 97) # a
	bytes.encode_u8(38, 116) # t
	bytes.encode_u8(39, 97) # a
	bytes.encode_u32(40, data_len)

	for i: int in range(n):
		var v: int = int(clampf(samples[i], -1.0, 1.0) * 32000.0)
		bytes.encode_s16(44 + i * 2, v)

	var path: String = "res://assets/audio/%s.wav" % name
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _sine(f: float, t: float) -> float:
	return sin(TAU * f * t)


func _synth(seconds: float, fn: Callable) -> PackedFloat32Array:
	var n: int = int(seconds * float(RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var noise: NoiseGen = NoiseGen.new()
	for i: int in range(n):
		out[i] = float(fn.call(float(i) / float(RATE), noise))
	return out


func _seamless(seconds: float, fn: Callable) -> PackedFloat32Array:
	var fade: int = int(0.25 * float(RATE))
	var raw: PackedFloat32Array = _synth(seconds + 0.25, fn)
	var length: int = raw.size() - fade
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(length)
	for i: int in range(length):
		out[i] = raw[i]
	for i: int in range(fade):
		var k: float = float(i) / float(fade)
		out[i] = raw[i] * k + raw[length + i] * (1.0 - k)
	return out


func _ping() -> PackedFloat32Array:
	return _synth(2.4, func(t: float, _n: NoiseGen) -> float:
		var main_sig: float = _sine(1450.0, t) * exp(-t * 2.2) * minf(t * 60.0, 1.0)
		var e: float = t - 1.2
		var echo: float = _sine(1450.0, e) * exp(-e * 4.0) * 0.25 if e > 0.0 else 0.0
		return (main_sig + echo) * 0.6
	)


func _enemy_ping() -> PackedFloat32Array:
	return _synth(1.2, func(t: float, _n: NoiseGen) -> float:
		var f: float = 2100.0 - 150.0 * t
		return _sine(f, t) * exp(-t * 4.0) * minf(t * 80.0, 1.0) * 0.3
	)


func _explosion(length: float, cutoff: float, gain: float) -> PackedFloat32Array:
	var a: LpFilter = LpFilter.new()
	var b: LpFilter = LpFilter.new()
	return _synth(length, func(t: float, n: NoiseGen) -> float:
		var x: float = n.next()
		var y: float = b.run(a.run(x, cutoff), cutoff * 1.5)
		var rumble: float = _sine(38.0, t) * 0.4 * exp(-t * 2.0)
		return (y * 5.0 + rumble) * gain * exp(-t * 1.4) * minf(t * 40.0, 1.0)
	)


func _launch() -> PackedFloat32Array:
	var lp: LpFilter = LpFilter.new()
	return _synth(1.6, func(t: float, n: NoiseGen) -> float:
		var air: float = lp.run(n.next(), 0.25) * minf(t * 10.0, 1.0) * exp(-t * 3.5) * 1.4
		var motor: float = 0.0
		if t > 0.3:
			motor = _sine(900.0 + 400.0 * (t - 0.3), t) * 0.08 * exp(-(t - 0.3) * 2.5)
		return air + motor
	)


func _missile() -> PackedFloat32Array:
	var a: LpFilter = LpFilter.new()
	var b: LpFilter = LpFilter.new()
	return _synth(2.5, func(t: float, n: NoiseGen) -> float:
		var x: float = n.next()
		var water: float = a.run(x, 0.15) * exp(-t * 6.0) * 1.2
		var booster: float = 0.0
		if t > 0.6:
			booster = b.run(x, 0.5) * 0.5 * minf((t - 0.6) * 6.0, 1.0) * exp(-(t - 0.6) * 1.3)
		return water + booster
	)


func _alarm() -> PackedFloat32Array:
	return _synth(1.2, func(t: float, _n: NoiseGen) -> float:
		var f: float = 880.0 if int(t * 5.0) % 2 == 0 else 660.0
		return signf(_sine(f, t)) * 0.16
	)


func _general_alarm() -> PackedFloat32Array:
	return _synth(2.0, func(t: float, _n: NoiseGen) -> float:
		var on: bool = fmod(t * 4.0, 1.0) < 0.6
		if on:
			return (signf(_sine(440.0, t)) * 0.5 + signf(_sine(554.0, t)) * 0.5) * 0.14
		return 0.0
	)


func _dive_klaxon() -> PackedFloat32Array:
	return _synth(2.2, func(t: float, _n: NoiseGen) -> float:
		var k: float = fmod(t / 1.1, 1.0) * 1.1
		if k > 0.85:
			return 0.0
		var f: float = 180.0 + 220.0 * pow(k / 0.85, 0.6)
		var ph: float = TAU * f * k
		var saw: float = fmod(ph / TAU, 1.0) * 2.0 - 1.0
		return (saw * 0.6 + sin(ph) * 0.4) * 0.22 * minf(k * 20.0, 1.0)
	)


func _contact() -> PackedFloat32Array:
	return _synth(0.3, func(t: float, _n: NoiseGen) -> float:
		return (_sine(1200.0, t) + 0.5 * _sine(1800.0, t)) * exp(-t * 14.0) * 0.25
	)


func _click() -> PackedFloat32Array:
	var lp: LpFilter = LpFilter.new()
	return _synth(0.06, func(t: float, n: NoiseGen) -> float:
		return (lp.run(n.next(), 0.5) * 0.6 + _sine(2400.0, t) * 0.3) * exp(-t * 90.0)
	)


func _load_clank() -> PackedFloat32Array:
	var lp: LpFilter = LpFilter.new()
	return _synth(1.4, func(t: float, n: NoiseGen) -> float:
		var motor: float = signf(_sine(110.0, t)) * 0.05 * minf(t * 10.0, 1.0) if t < 0.9 else 0.0
		var c: float = t - 0.95
		var clank: float = 0.0
		if c > 0.0:
			clank = (lp.run(n.next(), 0.4) * 0.8 + _sine(330.0, c) * 0.4 + _sine(517.0, c) * 0.3) * exp(-c * 18.0)
		return motor + clank
	)


func _tube_ready() -> PackedFloat32Array:
	return _synth(0.45, func(t: float, _n: NoiseGen) -> float:
		if t >= 0.18 and t < 0.22:
			return 0.0
		var f: float = 990.0 if t < 0.2 else 1320.0
		var k: float = t if t < 0.2 else t - 0.22
		return _sine(f, t) * 0.18 * exp(-k * 6.0)
	)


func _decoy() -> PackedFloat32Array:
	var lp: LpFilter = LpFilter.new()
	return _synth(2.0, func(t: float, n: NoiseGen) -> float:
		var bubbles: float = n.next() if n.next() > 0.96 else 0.0
		var fizz: float = lp.run(n.next(), 0.6) * 0.25
		return (bubbles * 0.8 + fizz) * minf(t * 15.0, 1.0) * exp(-t * 1.2)
	)


func _periscope() -> PackedFloat32Array:
	return _synth(1.6, func(t: float, _n: NoiseGen) -> float:
		var env: float = minf(t * 8.0, 1.0) * minf((1.6 - t) * 6.0, 1.0)
		var f: float = 140.0 + 30.0 * sin(t * 3.0)
		return (_sine(f, t) * 0.5 + _sine(f * 2.0, t) * 0.3 + _sine(f * 3.0, t) * 0.15) * 0.18 * env
	)


func _ballast() -> PackedFloat32Array:
	var a: LpFilter = LpFilter.new()
	var b: LpFilter = LpFilter.new()
	return _synth(2.2, func(t: float, n: NoiseGen) -> float:
		var x: float = n.next()
		var hiss: float = (a.run(x, 0.5) - b.run(x, 0.05)) * 0.7
		return hiss * minf(t * 6.0, 1.0) * minf((2.2 - t) * 1.5, 1.0)
	)


func _creak() -> PackedFloat32Array:
	var lp: LpFilter = LpFilter.new()
	return _synth(1.8, func(t: float, n: NoiseGen) -> float:
		var f: float = 70.0 + 25.0 * sin(t * 2.3) + 10.0 * t
		var rough: float = 1.0 + lp.run(n.next(), 0.02) * 6.0
		var env: float = minf(t * 3.0, 1.0) * minf((1.8 - t) * 2.0, 1.0)
		var ph: float = TAU * f * t
		return (fmod(ph / TAU, 1.0) * 2.0 - 1.0) * rough * 0.12 * env
	)


func _jingle(notes: Array) -> PackedFloat32Array:
	var total: float = 0.0
	for pair: Array in notes:
		total += float(pair[1])
	return _synth(total + 0.6, func(t: float, _n: NoiseGen) -> float:
		var start: float = 0.0
		var out: float = 0.0
		for pair: Array in notes:
			var f: float = float(pair[0])
			var d: float = float(pair[1])
			var k: float = t - start
			if k >= 0.0 and k < d + 0.6:
				out += (_sine(f, t) + 0.3 * _sine(f * 2.0, t)) * 0.16 * minf(k * 40.0, 1.0) * exp(-k * 2.5)
			start += d
		return out
	)


func _hum_loop() -> PackedFloat32Array:
	var lp: LpFilter = LpFilter.new()
	return _seamless(2.0, func(t: float, n: NoiseGen) -> float:
		var beat: float = 0.75 + 0.25 * _sine(2.0, t)
		var tone: float = _sine(50.0, t) * 0.5 + _sine(100.0, t) * 0.3 + _sine(150.0, t) * 0.12 + _sine(400.0, t) * 0.03
		return (tone * beat + lp.run(n.next(), 0.03) * 1.5) * 0.35
	)


func _flow_loop() -> PackedFloat32Array:
	var a: LpFilter = LpFilter.new()
	var b: LpFilter = LpFilter.new()
	return _seamless(3.0, func(t: float, n: NoiseGen) -> float:
		var x: float = n.next()
		var band: float = a.run(x, 0.2) - b.run(x, 0.02)
		return band * (0.8 + 0.2 * _sine(0.33333, t)) * 0.6
	)


func _whine_loop() -> PackedFloat32Array:
	return _seamless(2.0, func(t: float, _n: NoiseGen) -> float:
		var f: float = 1900.0 + 60.0 * _sine(8.0, t)
		return (_sine(f, t) * 0.6 + _sine(f * 0.5, t) * 0.3) * 0.25
	)


func _radio_squelch() -> PackedFloat32Array:
	var a: LpFilter = LpFilter.new()
	var b: LpFilter = LpFilter.new()
	return _synth(0.11, func(t: float, n: NoiseGen) -> float:
		var x: float = n.next()
		var band: float = a.run(x, 0.35) - b.run(x, 0.08)
		var env: float = minf(t * 90.0, 1.0) * exp(-t * 28.0)
		var click_tone: float = _sine(1100.0, t) * exp(-t * 65.0) * 0.16
		return (band * 0.35 * env) + click_tone
	)


func _radio_beep() -> PackedFloat32Array:
	return _synth(0.14, func(t: float, _n: NoiseGen) -> float:
		var f: float = 1050.0 if t < 0.065 else 820.0
		var local_t: float = t if t < 0.065 else (t - 0.065)
		var env: float = minf(local_t * 140.0, 1.0) * exp(-local_t * 28.0)
		return _sine(f, t) * env * 0.16
	)


func _radio_morse() -> PackedFloat32Array:
	var lp: LpFilter = LpFilter.new()
	# Short CW burst ".-. -.." (R D) at 750 Hz with soft key-click envelope and faint static
	var segs: Array[Array] = [
		[0.03, 0.08],
		[0.14, 0.28],
		[0.34, 0.40],
		[0.50, 0.65],
		[0.71, 0.77],
		[0.83, 0.89],
	]
	return _synth(1.05, func(t: float, n: NoiseGen) -> float:
		var gate: float = 0.0
		for seg: Array in segs:
			var s0: float = float(seg[0])
			var s1: float = float(seg[1])
			if t >= s0 and t <= s1:
				var attack: float = minf((t - s0) * 90.0, 1.0)
				var release: float = minf((s1 - t) * 90.0, 1.0)
				gate = maxf(gate, minf(attack, release))
		var cw: float = _sine(750.0, t) * 0.22 * gate
		var hiss: float = lp.run(n.next(), 0.25) * 0.025 * minf(t * 20.0, 1.0) * minf((1.05 - t) * 12.0, 1.0)
		return cw + hiss
	)


func _radar_sweep() -> PackedFloat32Array:
	return _synth(0.35, func(t: float, _n: NoiseGen) -> float:
		var f: float = 1600.0 + 700.0 * (t / 0.35)
		var env: float = minf(t * 40.0, 1.0) * exp(-t * 9.0)
		return (_sine(f, t) * 0.7 + _sine(f * 0.5, t) * 0.2) * env * 0.22
	)


func _esm_alert() -> PackedFloat32Array:
	return _synth(0.28, func(t: float, _n: NoiseGen) -> float:
		var pulse1: bool = t < 0.09
		var pulse2: bool = t >= 0.14 and t < 0.24
		if not pulse1 and not pulse2:
			return 0.0
		var local_t: float = t if pulse1 else (t - 0.14)
		var f: float = 2600.0 if pulse1 else 3100.0
		var env: float = minf(local_t * 120.0, 1.0) * minf(((0.09 if pulse1 else 0.10) - local_t) * 90.0, 1.0)
		return _sine(f, t) * env * 0.20
	)


func _helo_dip() -> PackedFloat32Array:
	var lp: LpFilter = LpFilter.new()
	return _synth(1.1, func(t: float, n: NoiseGen) -> float:
		var chop: float = pow(maxf(sin(TAU * 14.0 * t), 0.0), 3.0)
		var rotor: float = (lp.run(n.next(), 0.08) * 1.4 + _sine(56.0, t) * 0.35) * (0.35 + 0.65 * chop)
		var rotor_env: float = minf(t * 8.0, 1.0) * minf((1.1 - t) * 4.0, 1.0)
		var ping_sig: float = 0.0
		if t > 0.35:
			var pt: float = t - 0.35
			ping_sig = _sine(2800.0, pt) * exp(-pt * 6.5) * minf(pt * 80.0, 1.0) * 0.26
		return rotor * rotor_env * 0.28 + ping_sig
	)

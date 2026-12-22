class_name SimTypes
extends RefCounted

const NM_PER_KN_S: float = 1.0 / 3600.0
const PERISCOPE_DEPTH: float = 60.0
const SCOPE_MAX_DEPTH: float = 65.0
const LAYER_DEPTH: float = 350.0
const TEST_DEPTH: float = 1300.0
const CRUSH_DEPTH: float = 1450.0
const BOTTOM_DEPTH: float = 1800.0
const PLAYER_MAX_SPEED: float = 33.0
const PLAYER_MAX_DEPTH_ORDER: float = 1400.0
const LAYER_LOSS: float = 12.0
const PLAYER_DT: float = 25.0
const PING_RANGE: float = 15.0
const PING_RANGE_CROSS_LAYER: float = 6.0
const PING_COUNTER_DETECT: float = 25.0
const PING_COOLDOWN: float = 10.0
const CLASSIFY_TIME: float = 30.0
const TMA_TIME: float = 90.0
const LOST_TIME: float = 180.0
const LOAD_TIME: float = 30.0
const WIRE_BREAK_SPEED: float = 20.0
const WIRE_LENGTH: float = 12.0
const DECOY_LIFE: float = 90.0
const WATERFALL_ROWS: int = 150
const BAFFLES_HALF: float = 30.0
const LAUNCH_TRANSIENT_RANGE: float = 8.0
const CREAK_DEPTH: float = 800.0
const ESM_RANGE: float = 28.0
const RADAR_RANGE: float = 18.0
const RADAR_COUNTER_DETECT: float = 30.0
const SONOBUOY_LIFE: float = 240.0
const SONOBUOY_RANGE: float = 4.0

enum Kind {
	PLAYER_688,
	PLAYER_ALFA,
	FREIGHTER,
	FRIGATE,
	ALFA,
	NEUTRAL,
	KILO,
	AKULA,
	TYPHOON,
	HELICOPTER,
}

enum AiState {
	TRANSIT,
	ALERTED,
	HUNTING,
	EVADING,
}

enum WKind {
	MK48,
	HARPOON,
	ENEMY_TORP,
	DECOY,
	SONOBUOY,
}

enum HomingType {
	NONE,
	VESSEL,
	DECOY,
}

enum TubeState {
	EMPTY,
	LOADING,
	READY,
}

enum Outcome {
	NONE,
	WON,
	LOST,
}

enum Sfx {
	PING,
	ENEMY_PING,
	LAUNCH,
	MISSILE_LAUNCH,
	EXPLOSION,
	HIT,
	ALARM,
	DIVE_KLAXON,
	CONTACT,
	CLICK,
	LOAD,
	TUBE_READY,
	DECOY,
	PERISCOPE,
	BALLAST,
	CREAK,
	WON,
	LOST,
	RADIO_SQUELCH,
	RADIO_BEEP,
	RADIO_MORSE,
	RADAR_SWEEP,
	ESM_ALERT,
	HELO_DIP,
}

enum LogCategory {
	ALL,
	SONAR,
	WEAPONS,
	CONN,
	RADIO,
	ALERT,
}


class VesselSpec:
	extends RefCounted
	var max_speed: float
	var accel: float
	var turn_rate: float
	var base_noise: float
	var noise_per_kn: float
	var hp: float
	var has_detect_threshold: bool
	var detect_threshold: float
	var torps: int
	var decoys: int
	var score: int

	func _init(
		p_max_speed: float,
		p_accel: float,
		p_turn_rate: float,
		p_base_noise: float,
		p_noise_per_kn: float,
		p_hp: float,
		p_has_dt: bool,
		p_dt: float,
		p_torps: int,
		p_decoys: int,
		p_score: int
	) -> void:
		max_speed = p_max_speed
		accel = p_accel
		turn_rate = p_turn_rate
		base_noise = p_base_noise
		noise_per_kn = p_noise_per_kn
		hp = p_hp
		has_detect_threshold = p_has_dt
		detect_threshold = p_dt
		torps = p_torps
		decoys = p_decoys
		score = p_score


class TubeSlot:
	extends RefCounted
	var state: TubeState = TubeState.EMPTY
	var kind: WKind = WKind.MK48
	var time_left: float = 0.0

	static func ready(k: WKind) -> TubeSlot:
		var slot: TubeSlot = TubeSlot.new()
		slot.state = TubeState.READY
		slot.kind = k
		return slot


class LogLine:
	extends RefCounted
	var t: float
	var en: String
	var fr: String
	var category: LogCategory = LogCategory.CONN

	func _init(p_t: float, p_en: String, p_fr: String) -> void:
		t = p_t
		en = p_en
		fr = p_fr
		category = SimTypes.infer_category(p_en)

	func text(is_fr: bool) -> String:
		return fr if is_fr else en


class RadioMessage:
	extends RefCounted
	var id: String = ""
	var trigger: String = "time"
	var trigger_time: float = 0.0
	var title_en: String = ""
	var title_fr: String = ""
	var body_en: String = ""
	var body_fr: String = ""
	var delivered: bool = false
	var delivered_time: float = 0.0

	func title(is_fr: bool) -> String:
		return title_fr if is_fr else title_en

	func body(is_fr: bool) -> String:
		return body_fr if is_fr else body_en


class Explosion:
	extends RefCounted
	var pos: Vector2
	var t: float = 0.0

	func _init(p_pos: Vector2) -> void:
		pos = p_pos


static func wrap360(a: float) -> float:
	var r: float = fmod(a, 360.0)
	if r < 0.0:
		r += 360.0
	return r


static func angle_diff(a: float, b: float) -> float:
	var d: float = fmod(b - a, 360.0)
	if d > 180.0:
		d -= 360.0
	elif d < -180.0:
		d += 360.0
	return d


static func bearing(from_pos: Vector2, to_pos: Vector2) -> float:
	return wrap360(rad_to_deg(atan2(to_pos.x - from_pos.x, to_pos.y - from_pos.y)))


static func dist_nm(a: Vector2, b: Vector2) -> float:
	return a.distance_to(b)


static func step_heading(h: float, target: float, rate: float, dt: float) -> float:
	var d: float = angle_diff(h, target)
	var m: float = rate * dt
	if absf(d) <= m:
		return wrap360(target)
	return wrap360(h + m * signf(d))


static func approach(v: float, target: float, rate: float, dt: float) -> float:
	if absf(target - v) <= rate * dt:
		return target
	return v + rate * dt * signf(target - v)


static func passive_signal(source: float, d: float, cross_layer: bool) -> float:
	var log10_d: float = log(maxf(d, 0.05)) / log(10.0)
	return source - (20.0 * log10_d + 70.0) - (LAYER_LOSS if cross_layer else 0.0)


static func vessel_spec(k: Kind) -> VesselSpec:
	match k:
		Kind.PLAYER_688:
			return VesselSpec.new(PLAYER_MAX_SPEED, 0.6, 3.0, 95.0, 0.8, 100.0, true, PLAYER_DT, 0, 10, 0)
		Kind.PLAYER_ALFA:
			return VesselSpec.new(42.0, 0.9, 3.4, 100.0, 1.1, 100.0, true, 26.0, 0, 8, 0)
		Kind.FREIGHTER:
			return VesselSpec.new(16.0, 0.15, 1.0, 114.0, 0.6, 100.0, false, 0.0, 0, 0, 500)
		Kind.NEUTRAL:
			return VesselSpec.new(14.0, 0.15, 1.0, 112.0, 0.5, 90.0, false, 0.0, 0, 0, -1500)
		Kind.FRIGATE:
			return VesselSpec.new(30.0, 0.4, 2.5, 104.0, 0.8, 100.0, true, 27.0, 6, 0, 750)
		Kind.KILO:
			return VesselSpec.new(20.0, 0.5, 3.2, 88.0, 0.9, 90.0, true, 23.0, 6, 4, 1200)
		Kind.AKULA:
			return VesselSpec.new(33.0, 0.7, 3.0, 93.0, 0.85, 110.0, true, 21.0, 10, 6, 1800)
		Kind.TYPHOON:
			return VesselSpec.new(25.0, 0.35, 1.6, 98.0, 0.9, 200.0, true, 24.0, 4, 8, 2500)
		Kind.HELICOPTER:
			return VesselSpec.new(110.0, 4.0, 12.0, 116.0, 0.15, 40.0, true, 24.0, 2, 0, 0)
		_:
			return VesselSpec.new(42.0, 0.8, 3.0, 100.0, 1.2, 100.0, true, 22.0, 8, 4, 1500)


static func is_sub(k: Kind) -> bool:
	return k in [Kind.PLAYER_688, Kind.PLAYER_ALFA, Kind.ALFA, Kind.KILO, Kind.AKULA, Kind.TYPHOON]


static func is_air(k: Kind) -> bool:
	return k == Kind.HELICOPTER


static func is_neutral(k: Kind) -> bool:
	return k == Kind.NEUTRAL


static func is_player_kind(k: Kind) -> bool:
	return k == Kind.PLAYER_688 or k == Kind.PLAYER_ALFA


static func player_test_depth(k: Kind) -> float:
	return 2000.0 if k == Kind.PLAYER_ALFA else TEST_DEPTH


static func player_crush_depth(k: Kind) -> float:
	return 2200.0 if k == Kind.PLAYER_ALFA else CRUSH_DEPTH


static func player_max_speed(k: Kind) -> float:
	return 42.0 if k == Kind.PLAYER_ALFA else PLAYER_MAX_SPEED


static func player_max_depth_order(k: Kind) -> float:
	return 2100.0 if k == Kind.PLAYER_ALFA else PLAYER_MAX_DEPTH_ORDER


static func mast_height_ft(k: Kind) -> float:
	match k:
		Kind.FREIGHTER:
			return 85.0
		Kind.FRIGATE:
			return 105.0
		Kind.NEUTRAL:
			return 75.0
		Kind.HELICOPTER:
			return 18.0
	return 85.0


static func short_name(k: Kind, is_fr: bool) -> String:
	match k:
		Kind.PLAYER_688, Kind.PLAYER_ALFA, Kind.ALFA:
			return "SNA" if is_fr else "SSN"
		Kind.KILO:
			return "KILO"
		Kind.AKULA:
			return "AKULA"
		Kind.TYPHOON:
			return "TYPH"
		Kind.FREIGHTER:
			return "CARGO" if is_fr else "MERCH"
		Kind.NEUTRAL:
			return "NEUT"
		Kind.FRIGATE:
			return "FRÉG" if is_fr else "FFG"
		Kind.HELICOPTER:
			return "HÉLO" if is_fr else "HELO"
	return "???"


static func class_en(k: Kind) -> String:
	match k:
		Kind.PLAYER_688:
			return "688 SSN"
		Kind.PLAYER_ALFA:
			return "Alfa SSN"
		Kind.FREIGHTER:
			return "Merchant"
		Kind.NEUTRAL:
			return "Neutral Ship"
		Kind.FRIGATE:
			return "Frigate"
		Kind.ALFA:
			return "Alfa SSN"
		Kind.KILO:
			return "Kilo SSK"
		Kind.AKULA:
			return "Akula SSN"
		Kind.TYPHOON:
			return "Typhoon SSBN"
		Kind.HELICOPTER:
			return "ASW Helicopter"
	return "Unknown"


static func class_fr(k: Kind) -> String:
	match k:
		Kind.PLAYER_688:
			return "SNA 688"
		Kind.PLAYER_ALFA:
			return "SNA Alfa"
		Kind.FREIGHTER:
			return "Cargo"
		Kind.NEUTRAL:
			return "Navire neutre"
		Kind.FRIGATE:
			return "Frégate"
		Kind.ALFA:
			return "SNA Alfa"
		Kind.KILO:
			return "Kilo SSK"
		Kind.AKULA:
			return "SNA Akula"
		Kind.TYPHOON:
			return "SNLE Typhoon"
		Kind.HELICOPTER:
			return "Hélico ASM"
	return "Inconnu"


static func class_name_for(k: Kind, is_fr: bool) -> String:
	return class_fr(k) if is_fr else class_en(k)


static func kind_from_string(s: String) -> Kind:
	match s:
		"Player688":
			return Kind.PLAYER_688
		"PlayerAlfa":
			return Kind.PLAYER_ALFA
		"Freighter":
			return Kind.FREIGHTER
		"Neutral":
			return Kind.NEUTRAL
		"Frigate":
			return Kind.FRIGATE
		"Alfa":
			return Kind.ALFA
		"Kilo":
			return Kind.KILO
		"Akula":
			return Kind.AKULA
		"Typhoon":
			return Kind.TYPHOON
		"Helicopter":
			return Kind.HELICOPTER
	return Kind.FREIGHTER


static func weapon_name_en(w: WKind) -> String:
	match w:
		WKind.MK48:
			return "Mk48 torpedo"
		WKind.HARPOON:
			return "Harpoon missile"
		WKind.ENEMY_TORP:
			return "Torpedo"
		WKind.DECOY:
			return "Noisemaker"
		WKind.SONOBUOY:
			return "Sonobuoy"
	return "Weapon"


static func weapon_name_fr(w: WKind) -> String:
	match w:
		WKind.MK48:
			return "torpille Mk48"
		WKind.HARPOON:
			return "missile Harpoon"
		WKind.ENEMY_TORP:
			return "torpille"
		WKind.DECOY:
			return "leurre"
		WKind.SONOBUOY:
			return "bouée acoustique"
	return "arme"


static func weapon_short(w: WKind, is_fr: bool) -> String:
	match w:
		WKind.MK48:
			return "MK48"
		WKind.HARPOON:
			return "HARPOON"
		WKind.ENEMY_TORP:
			return "TORP"
		WKind.DECOY:
			return "LEURRE" if is_fr else "DECOY"
		WKind.SONOBUOY:
			return "BOUÉE" if is_fr else "BUOY"
	return "?"


static func weapon_speed(w: WKind) -> float:
	match w:
		WKind.MK48:
			return 55.0
		WKind.HARPOON:
			return 500.0
		WKind.ENEMY_TORP:
			return 45.0
	return 0.0


static func weapon_max_run(w: WKind) -> float:
	match w:
		WKind.MK48:
			return 20.0
		WKind.HARPOON:
			return 60.0
		WKind.ENEMY_TORP:
			return 10.0
	return 0.0


static func weapon_seeker(w: WKind) -> Vector4:
	# (enable_run_nm, seeker_range_nm, half_cone_deg, turn_rate_deg_s)
	match w:
		WKind.MK48:
			return Vector4(0.8, 2.0, 40.0, 25.0)
		WKind.HARPOON:
			return Vector4(0.0, 6.0, 30.0, 90.0)
		WKind.ENEMY_TORP:
			return Vector4(0.5, 1.5, 35.0, 20.0)
	return Vector4.ZERO


static func sfx_key(s: Sfx) -> String:
	match s:
		Sfx.PING:
			return "ping"
		Sfx.ENEMY_PING:
			return "enemy_ping"
		Sfx.LAUNCH:
			return "launch"
		Sfx.MISSILE_LAUNCH:
			return "missile"
		Sfx.EXPLOSION:
			return "explosion"
		Sfx.HIT:
			return "hit"
		Sfx.ALARM:
			return "alarm"
		Sfx.DIVE_KLAXON:
			return "dive_klaxon"
		Sfx.CONTACT:
			return "contact"
		Sfx.CLICK:
			return "click"
		Sfx.LOAD:
			return "load"
		Sfx.TUBE_READY:
			return "tube_ready"
		Sfx.DECOY:
			return "decoy"
		Sfx.PERISCOPE:
			return "periscope"
		Sfx.BALLAST:
			return "ballast"
		Sfx.CREAK:
			return "creak"
		Sfx.WON:
			return "won"
		Sfx.LOST:
			return "lost"
		Sfx.RADIO_SQUELCH:
			return "radio_squelch"
		Sfx.RADIO_BEEP:
			return "radio_beep"
		Sfx.RADIO_MORSE:
			return "radio_morse"
		Sfx.RADAR_SWEEP:
			return "radar_sweep"
		Sfx.ESM_ALERT:
			return "esm_alert"
		Sfx.HELO_DIP:
			return "helo_dip"
	return "click"


static func infer_category(en_text: String) -> LogCategory:
	var u: String = en_text.to_upper()
	if (
		"TORPEDO IN THE WATER" in u
		or "WE'VE BEEN HIT" in u
		or "GROANING" in u
		or "GIVES WAY" in u
		or "ALL HANDS LOST" in u
		or "DAMAGE CONTROL" in u
		or "CEASE FIRE" in u
		or "AGROUND" in u
		or "SHOAL" in u
	):
		return LogCategory.ALERT
	if en_text.begins_with("Radio:") or "mission accomplished" in en_text:
		return LogCategory.RADIO
	if en_text.begins_with("Weapons:") or en_text.begins_with("Fire control:") or en_text.begins_with("Countermeasures:"):
		return LogCategory.WEAPONS
	if en_text.begins_with("Sonar:") or en_text.begins_with("SONAR:") or en_text.begins_with("ESM:") or en_text.begins_with("Radar:"):
		return LogCategory.SONAR
	if en_text.begins_with("Conn:") or en_text.begins_with("Periscope:"):
		return LogCategory.CONN
	return LogCategory.CONN

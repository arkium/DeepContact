class_name Vessel
extends RefCounted

var kind: SimTypes.Kind
var pos: Vector2
var heading: float
var speed: float
var depth: float
var ord_heading: float
var ord_speed: float
var ord_depth: float
var hp: float
var alive: bool = true
var sink_t: float = 0.0
var ai: SimTypes.AiState = SimTypes.AiState.TRANSIT
var base_course: float
var cruise_speed: float
var waypoints: Array[Vector2] = []
var wp: int = 0
var leader: int = -1
var offset: Vector2 = Vector2.ZERO
var has_known: bool = false
var known: Vector2 = Vector2.ZERO
var known_age: float = 9999.0
var ping_timer: float = 0.0
var fire_cd: float = 30.0
var torps: int = 0
var decoys: int = 0
var zig_timer: float = 0.0
var evade_timer: float = 0.0
var search_timer: float = 0.0
var hover_timer: float = 0.0
var dipping: bool = false
var sonobuoys: int = 6
var neutral: bool = false
var trail: PackedVector2Array = PackedVector2Array()
var trail_timer: float = 0.0


func _init(
	p_kind: SimTypes.Kind,
	p_x: float,
	p_y: float,
	p_heading: float,
	p_speed: float,
	p_depth: float,
	p_ping_timer: float = 0.0
) -> void:
	var s: SimTypes.VesselSpec = SimTypes.vessel_spec(p_kind)
	kind = p_kind
	neutral = SimTypes.is_neutral(p_kind)
	pos = Vector2(p_x, p_y)
	heading = p_heading
	speed = p_speed
	depth = p_depth
	ord_heading = p_heading
	ord_speed = p_speed
	ord_depth = p_depth
	hp = s.hp
	base_course = p_heading
	cruise_speed = p_speed
	ping_timer = p_ping_timer
	torps = s.torps
	decoys = s.decoys


func cavitating() -> bool:
	return SimTypes.is_sub(kind) and speed > 8.0 + depth / 60.0


func noise(scope_up: bool) -> float:
	var s: SimTypes.VesselSpec = SimTypes.vessel_spec(kind)
	var n: float = s.base_noise + s.noise_per_kn * speed
	if cavitating():
		n += 12.0
	if scope_up and speed > 5.0:
		n += 3.0
	return n


func below_layer(layer_depth: float = SimTypes.LAYER_DEPTH) -> bool:
	return depth > layer_depth

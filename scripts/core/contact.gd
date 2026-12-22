class_name Contact
extends RefCounted

var vessel: int = 0
var name: String = ""
var detected: bool = false
var bearing: float = 0.0
var range_known: bool = false
var classified: bool = false
var track_time: float = 0.0
var last_seen: float = 0.0
var est: Vector2 = Vector2.ZERO
var est_course: float = 0.0
var est_speed: float = 0.0
var lost: bool = false
var sunk: bool = false
var trail: PackedVector2Array = PackedVector2Array()
var trail_timer: float = 0.0


func label(kind: SimTypes.Kind, is_fr: bool) -> String:
	if classified:
		return "%s (%s)" % [name, SimTypes.class_name_for(kind, is_fr)]
	return name

class_name Weapon
extends RefCounted

var kind: SimTypes.WKind
var player_side: bool
var pos: Vector2
var heading: float
var run: float = 0.0
var target: int = -1
var wire: bool = false
var seeker_on: bool = false
var homing_type: SimTypes.HomingType = SimTypes.HomingType.NONE
var homing_id: int = -1
var alive: bool = true
var life: float = 0.0
var warned: bool = false
var tube: int = 9
var id: int = 0
var ping_cd: float = 0.0

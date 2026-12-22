class_name CampaignState
extends RefCounted

const SAVE_PATH: String = "user://campaign.json"

const RANKS_EN: PackedStringArray = [
	"Lieutenant Commander",
	"Commander",
	"Captain",
	"Rear Admiral",
]
const RANKS_FR: PackedStringArray = [
	"Capitaine de corvette",
	"Capitaine de frégate",
	"Capitaine de vaisseau",
	"Contre-amiral",
]

var active: bool = false
var faction: String = "US_688"
var mission_idx: int = 0
var hull_hp: float = 100.0
var mk48_stock: int = 18
var harpoon_stock: int = 6
var decoy_stock: int = 12
var total_score: int = 0
var total_sunk: int = 0
var neutrals_sunk: int = 0
var missions_won: int = 0
var rank_idx: int = 0
var completed: bool = false


func start_new(p_faction: String = "US_688") -> void:
	active = true
	faction = "USSR_ALFA" if p_faction == "USSR_ALFA" else "US_688"
	mission_idx = 0
	hull_hp = 100.0
	mk48_stock = 18
	harpoon_stock = 6
	decoy_stock = 12
	total_score = 0
	total_sunk = 0
	neutrals_sunk = 0
	missions_won = 0
	rank_idx = 0
	completed = false
	save()


func player_kind() -> SimTypes.Kind:
	return SimTypes.Kind.PLAYER_ALFA if faction == "USSR_ALFA" else SimTypes.Kind.PLAYER_688


func sub_label(is_fr: bool) -> String:
	if faction == "USSR_ALFA":
		return "K-123 Alfa" if is_fr else "Project 705 Alfa"
	return "USS Los Angeles (688)"


func rank_name(is_fr: bool) -> String:
	var arr: PackedStringArray = RANKS_FR if is_fr else RANKS_EN
	return arr[clampi(rank_idx, 0, arr.size() - 1)]


func apply_mission_result(world: SimWorld, total_missions: int) -> Dictionary:
	var won: bool = (world.outcome == SimTypes.Outcome.WON)
	var prev_rank: int = rank_idx
	total_score += world.score
	total_sunk += world.sunk.size()
	neutrals_sunk += world.neutrals_sunk

	var repaired_hp: float = clampf(maxf(world.player().hp, 0.0), 0.0, 100.0)
	if won:
		missions_won += 1
		repaired_hp = minf(repaired_hp + 35.0, 100.0)
		hull_hp = repaired_hp
		mk48_stock = clampi(world.mk48_left + 6, 8, 22)
		harpoon_stock = clampi(world.harpoon_left + 2, 2, 8)
		decoy_stock = clampi(world.decoys_left + 4, 4, 14)
		if missions_won >= 4 and neutrals_sunk == 0:
			rank_idx = maxi(rank_idx, 3)
		elif missions_won >= 3:
			rank_idx = maxi(rank_idx, 2)
		elif missions_won >= 1:
			rank_idx = maxi(rank_idx, 1)
		if mission_idx + 1 >= total_missions:
			completed = true
			active = false
		else:
			mission_idx += 1
	else:
		active = false
		completed = false
		hull_hp = 0.0

	save()
	return {
		"won": won,
		"promoted": rank_idx > prev_rank,
		"completed": completed,
		"hull_after": hull_hp,
	}


func to_dict() -> Dictionary:
	return {
		"active": active,
		"faction": faction,
		"mission_idx": mission_idx,
		"hull_hp": hull_hp,
		"mk48_stock": mk48_stock,
		"harpoon_stock": harpoon_stock,
		"decoy_stock": decoy_stock,
		"total_score": total_score,
		"total_sunk": total_sunk,
		"neutrals_sunk": neutrals_sunk,
		"missions_won": missions_won,
		"rank_idx": rank_idx,
		"completed": completed,
	}


func save() -> void:
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(to_dict(), "  "))
		f.close()


static func load_saved() -> CampaignState:
	var c: CampaignState = CampaignState.new()
	if not FileAccess.file_exists(SAVE_PATH):
		return c
	var raw: String = FileAccess.get_file_as_string(SAVE_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return c
	var d: Dictionary = parsed
	c.active = bool(d.get("active", false))
	c.faction = str(d.get("faction", "US_688"))
	c.mission_idx = int(d.get("mission_idx", 0))
	c.hull_hp = clampf(float(d.get("hull_hp", 100.0)), 0.0, 100.0)
	c.mk48_stock = int(d.get("mk48_stock", 18))
	c.harpoon_stock = int(d.get("harpoon_stock", 6))
	c.decoy_stock = int(d.get("decoy_stock", 12))
	c.total_score = int(d.get("total_score", 0))
	c.total_sunk = int(d.get("total_sunk", 0))
	c.neutrals_sunk = int(d.get("neutrals_sunk", 0))
	c.missions_won = int(d.get("missions_won", 0))
	c.rank_idx = int(d.get("rank_idx", 0))
	c.completed = bool(d.get("completed", false))
	return c

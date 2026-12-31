class_name TowerInstance
extends RefCounted

var instance_id: int = 0
var shikigami_id: String = ""
var tier: int = Enums.Tier.PAPER
var infuse_level: int = 0
var cell: Vector2i = Vector2i.ZERO
var is_candidate: bool = false
var attack_cooldown: float = 0.0
var target_priority: int = Enums.TargetPriority.FIRST
var total_damage_dealt: float = 0.0
var kills: int = 0

static func create(
	p_id: int,
	p_shikigami_id: String,
	p_tier: int,
	p_cell: Vector2i,
	p_is_candidate: bool = false,
	p_target_priority: int = Enums.TargetPriority.FIRST
) -> TowerInstance:
	var t := TowerInstance.new()
	t.instance_id = p_id
	t.shikigami_id = p_shikigami_id
	t.tier = p_tier
	t.cell = p_cell
	t.is_candidate = p_is_candidate
	t.target_priority = p_target_priority
	return t

func to_dict() -> Dictionary:
	return {
		"instance_id": instance_id,
		"shikigami_id": shikigami_id,
		"tier": tier,
		"infuse_level": infuse_level,
		"cell_x": cell.x,
		"cell_y": cell.y,
		"is_candidate": is_candidate,
		"target_priority": target_priority,
		"total_damage_dealt": snappedf(total_damage_dealt, 0.1),
		"kills": kills,
	}

static func from_dict(d: Dictionary) -> TowerInstance:
	var t := create(
		int(d.get("instance_id", 0)),
		str(d.get("shikigami_id", "")),
		int(d.get("tier", 0)),
		Vector2i(int(d.get("cell_x", 0)), int(d.get("cell_y", 0))),
		bool(d.get("is_candidate", false)),
		int(d.get("target_priority", Enums.TargetPriority.FIRST))
	)
	t.infuse_level = maxi(0, int(d.get("infuse_level", 0)))
	t.total_damage_dealt = float(d.get("total_damage_dealt", 0.0))
	t.kills = int(d.get("kills", 0))
	return t

class_name RunState
extends RefCounted

# Pure per-run battle state. Services mutate these fields; queries stay side-effect free.

var map_data: MapData
var meta_profile: MetaProfile
var phase: int = Enums.RunPhase.BUILD
var run_mode: int = Enums.RunMode.STANDARD
var wave_number: int = 1
var endless_mode: bool = false
var victory_reward_claimed: bool = false

var spirit: int = 60
var shrine_hp: int = 20
var max_shrine_hp: int = 20
var summon_level: int = 1
var rerolls_remaining: int = 1
var round_spirit_rerolls_used: int = 0
var battle_speed: float = 1.0
var is_paused: bool = false
var auto_countdown_enabled: bool = true
var countdown_suspended: bool = false
var build_countdown: float = 20.0

var towers: Array[TowerInstance] = []
var stone_lanterns: Array[Vector2i] = []
var reclaimed_draws: Array[Dictionary] = []
var enemies: Array[EnemyInstance] = []

var active_wave: WaveData
var pending_spawn_count: int = 0
var spawn_timer: float = 0.0

var next_instance_id: int = 1
var next_enemy_id: int = 1
var last_magatama_earned: int = 0

func get_candidates() -> Array[TowerInstance]:
	var list: Array[TowerInstance] = []
	for t in towers:
		if t.is_candidate:
			list.append(t)
	return list

func get_permanent_towers() -> Array[TowerInstance]:
	var list: Array[TowerInstance] = []
	for t in towers:
		if not t.is_candidate:
			list.append(t)
	return list

func get_mvp_towers(limit: int = 4) -> Array[TowerInstance]:
	var list := get_permanent_towers()
	list.sort_custom(func(a: TowerInstance, b: TowerInstance) -> bool:
		if a.total_damage_dealt != b.total_damage_dealt:
			return a.total_damage_dealt > b.total_damage_dealt
		return a.kills > b.kills
	)
	if list.size() > limit:
		list.resize(limit)
	return list

func get_tower_at(cell: Vector2i) -> TowerInstance:
	for t in towers:
		if t.cell == cell:
			return t
	return null

func get_tower_by_id(id: int) -> TowerInstance:
	for t in towers:
		if t.instance_id == id:
			return t
	return null

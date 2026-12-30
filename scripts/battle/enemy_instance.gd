class_name EnemyInstance
extends RefCounted

var enemy_id: int = 0
var enemy_type_id: String = "ink_wisp"
var enemy_name: String = ""
var max_hp: float = 50.0
var hp: float = 50.0
var base_speed: float = 2.0
var armor: float = 0.0
var is_flying: bool = false
var is_boss: bool = false
var reward_spirit: int = 4

var path: PackedVector2Array = PackedVector2Array()
var path_index: int = 0
var position: Vector2 = Vector2.ZERO
var distance_traveled: float = 0.0

var slow_ratio: float = 0.0
var slow_timer: float = 0.0
var burn_dps: float = 0.0
var burn_timer: float = 0.0
var burn_source_tower_id: int = -1
var shred_ratio: float = 0.0
var shred_timer: float = 0.0

var alive: bool = true
var reached_goal: bool = false

static func from_wave(p_id: int, wave: WaveData, p_path: PackedVector2Array) -> EnemyInstance:
	var e := EnemyInstance.new()
	e.enemy_id = p_id
	e.enemy_type_id = wave.enemy_id
	e.enemy_name = wave.enemy_name
	e.max_hp = wave.hp
	e.hp = wave.hp
	e.base_speed = wave.speed
	e.armor = wave.armor
	e.is_flying = wave.is_flying
	e.is_boss = wave.is_boss
	e.reward_spirit = wave.reward_spirit
	e.path = p_path
	if not p_path.is_empty():
		e.position = p_path[0]
		e.path_index = 1
	return e

func apply_damage(raw_damage: float) -> float:
	if not alive:
		return 0.0
	var eff_armor: float = maxf(0.0, armor * (1.0 - shred_ratio))
	var dmg: float = maxf(1.0, raw_damage - eff_armor)
	dmg *= (1.0 + shred_ratio * 0.5)
	var actual: float = minf(hp, dmg)
	hp -= dmg
	if hp <= 0.0:
		hp = 0.0
		alive = false
	return actual

func apply_slow(ratio: float, duration: float) -> void:
	if ratio >= slow_ratio or slow_timer <= 0.0:
		slow_ratio = clampf(ratio, 0.0, 0.70)
	slow_timer = maxf(slow_timer, duration)

func apply_burn(dps: float, duration: float, source_tower_id: int = -1) -> void:
	if dps >= burn_dps or burn_timer <= 0.0:
		burn_dps = dps
		if source_tower_id != -1:
			burn_source_tower_id = source_tower_id
	burn_timer = maxf(burn_timer, duration)

func apply_shred(ratio: float, duration: float) -> void:
	shred_ratio = maxf(shred_ratio, clampf(ratio, 0.0, 0.75))
	shred_timer = maxf(shred_timer, duration)

# Returns {"burn_damage": float, "burn_killed": bool, "burn_source_id": int}
func step(dt: float) -> Dictionary:
	var result := {
		"burn_damage": 0.0,
		"burn_killed": false,
		"burn_source_id": burn_source_tower_id,
	}
	if not alive:
		return result

	if slow_timer > 0.0:
		slow_timer -= dt
		if slow_timer <= 0.0:
			slow_ratio = 0.0

	if shred_timer > 0.0:
		shred_timer -= dt
		if shred_timer <= 0.0:
			shred_ratio = 0.0

	if burn_timer > 0.0:
		burn_timer -= dt
		var b_dmg := apply_damage(burn_dps * dt)
		result["burn_damage"] = b_dmg
		if not alive:
			result["burn_killed"] = true
			return result
		if burn_timer <= 0.0:
			burn_dps = 0.0

	var move_dist: float = base_speed * (1.0 - slow_ratio) * dt
	while move_dist > 0.0 and path_index < path.size():
		var target: Vector2 = path[path_index]
		var to_target: Vector2 = target - position
		var dist: float = to_target.length()
		if dist <= move_dist:
			position = target
			distance_traveled += dist
			move_dist -= dist
			path_index += 1
		else:
			position += to_target.normalized() * move_dist
			distance_traveled += move_dist
			move_dist = 0.0

	if path_index >= path.size():
		reached_goal = true
		alive = false
	return result

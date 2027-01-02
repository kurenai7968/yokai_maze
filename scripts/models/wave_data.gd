class_name WaveData
extends Resource

@export var wave_number: int = 1
@export var enemy_id: String = "ink_wisp"
var _enemy_name_raw: String = "墨影靈"
@export var enemy_name: String:
	get:
		return get_localized_name()
	set(value):
		_enemy_name_raw = value
@export var count: int = 10
@export var spawn_interval: float = 0.85
@export var hp: float = 40.0
@export var speed: float = 2.1  # tiles per second
@export var armor: float = 0.0
@export var is_flying: bool = false
@export var is_boss: bool = false
@export var reward_spirit: int = 4
@export var clear_bonus_spirit: int = 20

static func create(
	p_wave: int,
	p_enemy_id: String,
	p_enemy_name: String,
	p_count: int,
	p_interval: float,
	p_hp: float,
	p_speed: float,
	p_armor: float,
	p_flying: bool,
	p_boss: bool,
	p_reward: int,
	p_bonus: int
) -> WaveData:
	var w := WaveData.new()
	w.wave_number = p_wave
	w.enemy_id = p_enemy_id
	w.enemy_name = p_enemy_name
	w.count = p_count
	w.spawn_interval = p_interval
	w.hp = p_hp
	w.speed = p_speed
	w.armor = p_armor
	w.is_flying = p_flying
	w.is_boss = p_boss
	w.reward_spirit = p_reward
	w.clear_bonus_spirit = p_bonus
	return w

func get_localized_name() -> String:
	var key := _enemy_l10n_key()
	if App != null and App.l10n != null and not key.is_empty() and App.l10n.has_key(key):
		return App.l10n.t(key)
	return _enemy_name_raw

func _enemy_l10n_key() -> String:
	if enemy_id.begins_with("ink_boss"):
		return "enemy.ink_boss"
	if enemy_id == "ink_wisp":
		return "enemy.ink_wisp"
	if enemy_id == "paper_crane_spirit":
		return "enemy.paper_crane_spirit"
	if enemy_id.begins_with("endless_"):
		if is_boss:
			return "enemy.endless_boss"
		if is_flying:
			return "enemy.endless_flying"
		return "enemy.endless_wisp"
	return ""

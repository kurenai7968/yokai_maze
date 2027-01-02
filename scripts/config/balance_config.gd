class_name BalanceConfig
extends RefCounted

# Loads tunable gameplay balance parameters from res://data/balance_config.json
# and exposes pure balance formulas with safe fallback defaults.

var standard_max_wave: int = 20
var starting_spirit: int = 60
var starting_shrine_hp: int = 20
var draft_count_per_round: int = 4
var valid_speeds: Array[float] = [1.0, 2.0, 3.0]
var build_countdown_seconds: float = 20.0
var build_grace_seconds: float = 8.0
var skip_slot_spirit_base: int = 8
var lantern_remove_cost: int = 15

var summon_upgrade_base_cost: int = 35
var summon_upgrade_linear_cost: int = 25
var summon_upgrade_quad_cost: int = 5
var barrier_damage_bonus_per_level: float = 0.12

var infuse_damage_bonus_per_level: float = 0.18
var infuse_base_cost: int = 25
var infuse_step_cost: int = 20

var spirit_reroll_base_cost: int = 20
var spirit_reroll_step_cost: int = 15

var wave_tier_brackets: Array[Dictionary] = [
	{"min_wave": 19, "odds": [0.05, 0.25, 0.42, 0.28]},
	{"min_wave": 15, "odds": [0.15, 0.35, 0.35, 0.15]},
	{"min_wave": 11, "odds": [0.28, 0.40, 0.25, 0.07]},
	{"min_wave": 7,  "odds": [0.45, 0.38, 0.15, 0.02]},
	{"min_wave": 4,  "odds": [0.65, 0.30, 0.05, 0.00]},
	{"min_wave": 1,  "odds": [0.85, 0.15, 0.00, 0.00]},
]

# Meta progression limits & economy
var starting_magatama: int = 150
var max_tower_upgrade: int = 10
var tower_upgrade_base_cost: int = 30
var tower_upgrade_step_cost: int = 25
var max_weight_talent: int = 5
var weight_talent_bonus_per_level: float = 0.15
var weight_talent_base_cost: int = 25
var weight_talent_step_cost: int = 20
var base_rerolls: int = 1
var max_reroll_upgrade: int = 3
var reroll_upgrade_base_cost: int = 50
var reroll_upgrade_step_cost: int = 45
var max_talisman_slots: int = 2
var talisman_slot_upgrade_cost: int = 120
var max_talisman_power_level: int = 3
var talisman_power_base_cost: int = 60
var talisman_power_step_cost: int = 50
var talisman_bonus_base: float = 0.40
var talisman_bonus_step: float = 0.20
var reward_per_wave: int = 8
var reward_clear_bonus: int = 80

# Random map generator parameters
var map_grid_size: Vector2i = Vector2i(19, 11)
var min_waypoint_manhattan: int = 5
var min_obstacle_waypoint_dist: int = 2
var min_baseline_path_len: int = 26
var random_magatama_multiplier: float = 1.25
var max_generation_attempts: int = 40

static func load_from_json(path: String = AppConfig.BALANCE_CONFIG_JSON_PATH) -> BalanceConfig:
	var cfg := BalanceConfig.new()
	if not FileAccess.file_exists(path):
		return cfg
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return cfg
	var text := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return cfg
	cfg.apply_dict(parsed)
	return cfg

func apply_dict(d: Dictionary) -> void:
	standard_max_wave = int(d.get("standard_max_wave", standard_max_wave))
	starting_spirit = int(d.get("starting_spirit", starting_spirit))
	starting_shrine_hp = int(d.get("starting_shrine_hp", starting_shrine_hp))
	draft_count_per_round = int(d.get("draft_count_per_round", draft_count_per_round))
	if d.has("valid_speeds") and typeof(d["valid_speeds"]) == TYPE_ARRAY:
		valid_speeds.clear()
		for sp in d["valid_speeds"]:
			valid_speeds.append(float(sp))
	build_countdown_seconds = float(d.get("build_countdown_seconds", build_countdown_seconds))
	build_grace_seconds = float(d.get("build_grace_seconds", build_grace_seconds))
	skip_slot_spirit_base = int(d.get("skip_slot_spirit_base", skip_slot_spirit_base))
	lantern_remove_cost = int(d.get("lantern_remove_cost", lantern_remove_cost))

	summon_upgrade_base_cost = int(d.get("summon_upgrade_base_cost", summon_upgrade_base_cost))
	summon_upgrade_linear_cost = int(d.get("summon_upgrade_linear_cost", summon_upgrade_linear_cost))
	summon_upgrade_quad_cost = int(d.get("summon_upgrade_quad_cost", summon_upgrade_quad_cost))
	barrier_damage_bonus_per_level = float(d.get("barrier_damage_bonus_per_level", barrier_damage_bonus_per_level))

	infuse_damage_bonus_per_level = float(d.get("infuse_damage_bonus_per_level", infuse_damage_bonus_per_level))
	infuse_base_cost = int(d.get("infuse_base_cost", infuse_base_cost))
	infuse_step_cost = int(d.get("infuse_step_cost", infuse_step_cost))

	spirit_reroll_base_cost = int(d.get("spirit_reroll_base_cost", spirit_reroll_base_cost))
	spirit_reroll_step_cost = int(d.get("spirit_reroll_step_cost", spirit_reroll_step_cost))

	if d.has("wave_tier_brackets") and typeof(d["wave_tier_brackets"]) == TYPE_ARRAY:
		var brackets: Array[Dictionary] = []
		for item in d["wave_tier_brackets"]:
			if typeof(item) == TYPE_DICTIONARY:
				brackets.append({
					"min_wave": int(item.get("min_wave", 1)),
					"odds": Array(item.get("odds", [0.85, 0.15, 0.0, 0.0])),
				})
		if not brackets.is_empty():
			wave_tier_brackets = brackets

	if d.has("meta") and typeof(d["meta"]) == TYPE_DICTIONARY:
		var m: Dictionary = d["meta"]
		starting_magatama = int(m.get("starting_magatama", starting_magatama))
		max_tower_upgrade = int(m.get("max_tower_upgrade", max_tower_upgrade))
		tower_upgrade_base_cost = int(m.get("tower_upgrade_base_cost", tower_upgrade_base_cost))
		tower_upgrade_step_cost = int(m.get("tower_upgrade_step_cost", tower_upgrade_step_cost))
		max_weight_talent = int(m.get("max_weight_talent", max_weight_talent))
		weight_talent_bonus_per_level = float(m.get("weight_talent_bonus_per_level", weight_talent_bonus_per_level))
		weight_talent_base_cost = int(m.get("weight_talent_base_cost", weight_talent_base_cost))
		weight_talent_step_cost = int(m.get("weight_talent_step_cost", weight_talent_step_cost))
		base_rerolls = int(m.get("base_rerolls", base_rerolls))
		max_reroll_upgrade = int(m.get("max_reroll_upgrade", max_reroll_upgrade))
		reroll_upgrade_base_cost = int(m.get("reroll_upgrade_base_cost", reroll_upgrade_base_cost))
		reroll_upgrade_step_cost = int(m.get("reroll_upgrade_step_cost", reroll_upgrade_step_cost))
		max_talisman_slots = int(m.get("max_talisman_slots", max_talisman_slots))
		talisman_slot_upgrade_cost = int(m.get("talisman_slot_upgrade_cost", talisman_slot_upgrade_cost))
		max_talisman_power_level = int(m.get("max_talisman_power_level", max_talisman_power_level))
		talisman_power_base_cost = int(m.get("talisman_power_base_cost", talisman_power_base_cost))
		talisman_power_step_cost = int(m.get("talisman_power_step_cost", talisman_power_step_cost))
		talisman_bonus_base = float(m.get("talisman_bonus_base", talisman_bonus_base))
		talisman_bonus_step = float(m.get("talisman_bonus_step", talisman_bonus_step))
		reward_per_wave = int(m.get("reward_per_wave", reward_per_wave))
		reward_clear_bonus = int(m.get("reward_clear_bonus", reward_clear_bonus))

	if d.has("map_generator") and typeof(d["map_generator"]) == TYPE_DICTIONARY:
		var mg: Dictionary = d["map_generator"]
		map_grid_size = Vector2i(
			int(mg.get("grid_width", map_grid_size.x)),
			int(mg.get("grid_height", map_grid_size.y))
		)
		min_waypoint_manhattan = int(mg.get("min_waypoint_manhattan", min_waypoint_manhattan))
		min_obstacle_waypoint_dist = int(mg.get("min_obstacle_waypoint_dist", min_obstacle_waypoint_dist))
		min_baseline_path_len = int(mg.get("min_baseline_path_len", min_baseline_path_len))
		random_magatama_multiplier = float(mg.get("random_magatama_multiplier", random_magatama_multiplier))
		max_generation_attempts = int(mg.get("max_generation_attempts", max_generation_attempts))

func get_summon_upgrade_cost(current_level: int) -> int:
	var lv: int = maxi(1, current_level)
	var d: int = lv - 1
	return summon_upgrade_base_cost + d * summon_upgrade_linear_cost + d * d * summon_upgrade_quad_cost

func get_barrier_damage_multiplier(summon_level: int) -> float:
	return 1.0 + float(maxi(0, summon_level - 1)) * barrier_damage_bonus_per_level

func get_tower_infuse_cost(current_infuse_level: int) -> int:
	return infuse_base_cost + maxi(0, current_infuse_level) * infuse_step_cost

func get_infuse_damage_multiplier(infuse_level: int) -> float:
	return 1.0 + float(maxi(0, infuse_level)) * infuse_damage_bonus_per_level

func get_spirit_reroll_cost(round_spirit_rerolls_used: int) -> int:
	return spirit_reroll_base_cost + maxi(0, round_spirit_rerolls_used) * spirit_reroll_step_cost

func get_wave_tier_odds(wave_number: int) -> Array:
	var w: int = maxi(1, wave_number)
	for bracket in wave_tier_brackets:
		if w >= int(bracket["min_wave"]):
			return bracket["odds"]
	return wave_tier_brackets[wave_tier_brackets.size() - 1]["odds"]

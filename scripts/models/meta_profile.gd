class_name MetaProfile
extends RefCounted

const MAX_TOWER_UPGRADE: int = 10
const MAX_WEIGHT_TALENT: int = 5
const WEIGHT_TALENT_BONUS_PER_LEVEL: float = 0.15
const BASE_REROLLS: int = 1
const MAX_REROLL_UPGRADE: int = 3
const MAX_TALISMAN_SLOTS: int = 2
const MAX_TALISMAN_POWER_LEVEL: int = 3

var magatama: int = 150  # Starting currency for immediate testing/progression
var tower_upgrade_levels: Dictionary = {}   # shikigami_id -> int
var unlocked_recipes: Array[String] = []
var weight_talent_levels: Dictionary = {}   # shikigami_id -> int
var weight_talent_spent: int = 0            # Tracks exact spent Magatama for 100% free reset
var talisman_slot_count: int = 1
var talisman_power_level: int = 0           # 0: +40%, 1: +60%, 2: +80%, 3: +100%
var reroll_upgrade_level: int = 0           # 0..3 -> 1..4 rerolls per run
var equipped_talismans: Array[String] = []  # Array of base shikigami_ids
var sfx_muted: bool = false
var bgm_muted: bool = false
var locale: String = ""  # Empty = auto-detect on first boot
var tutorial_completed: bool = false
var map_records: Dictionary = {}            # map_id -> {"best_wave": int, "cleared": bool}

static func create_default(default_recipes: Array[String]) -> MetaProfile:
	var p := MetaProfile.new()
	p.unlocked_recipes = default_recipes.duplicate()
	return p

func get_tower_upgrade_level(shikigami_id: String) -> int:
	return int(tower_upgrade_levels.get(shikigami_id, 0))

func get_tower_upgrade_cost(shikigami_id: String) -> int:
	var lv: int = get_tower_upgrade_level(shikigami_id)
	if lv >= MAX_TOWER_UPGRADE:
		return -1
	return 30 + lv * 25

func upgrade_tower(shikigami_id: String) -> bool:
	var cost: int = get_tower_upgrade_cost(shikigami_id)
	if cost < 0 or magatama < cost:
		return false
	magatama -= cost
	tower_upgrade_levels[shikigami_id] = get_tower_upgrade_level(shikigami_id) + 1
	return true

func is_recipe_unlocked(recipe_id: String) -> bool:
	return unlocked_recipes.has(recipe_id)

func unlock_recipe(recipe: RecipeData) -> bool:
	if is_recipe_unlocked(recipe.id):
		return false
	if magatama < recipe.unlock_cost_magatama:
		return false
	magatama -= recipe.unlock_cost_magatama
	unlocked_recipes.append(recipe.id)
	return true

func get_weight_talent_level(shikigami_id: String) -> int:
	return int(weight_talent_levels.get(shikigami_id, 0))

func get_weight_talent_cost(shikigami_id: String) -> int:
	var lv: int = get_weight_talent_level(shikigami_id)
	if lv >= MAX_WEIGHT_TALENT:
		return -1
	return 25 + lv * 20

func upgrade_weight_talent(shikigami_id: String) -> bool:
	var cost: int = get_weight_talent_cost(shikigami_id)
	if cost < 0 or magatama < cost:
		return false
	magatama -= cost
	weight_talent_spent += cost
	weight_talent_levels[shikigami_id] = get_weight_talent_level(shikigami_id) + 1
	return true

# 100% free reset of all base weight talents
func reset_weight_talents() -> int:
	var refunded: int = weight_talent_spent
	magatama += refunded
	weight_talent_spent = 0
	weight_talent_levels.clear()
	return refunded

func get_talisman_slot_upgrade_cost() -> int:
	if talisman_slot_count >= MAX_TALISMAN_SLOTS:
		return -1
	return 120

func upgrade_talisman_slots() -> bool:
	var cost: int = get_talisman_slot_upgrade_cost()
	if cost < 0 or magatama < cost:
		return false
	magatama -= cost
	talisman_slot_count += 1
	return true

func get_talisman_power_upgrade_cost() -> int:
	if talisman_power_level >= MAX_TALISMAN_POWER_LEVEL:
		return -1
	return 60 + talisman_power_level * 50

func upgrade_talisman_power() -> bool:
	var cost: int = get_talisman_power_upgrade_cost()
	if cost < 0 or magatama < cost:
		return false
	magatama -= cost
	talisman_power_level += 1
	return true

func get_talisman_bonus_multiplier() -> float:
	return 0.40 + float(talisman_power_level) * 0.20

func get_reroll_upgrade_cost() -> int:
	if reroll_upgrade_level >= MAX_REROLL_UPGRADE:
		return -1
	return 50 + reroll_upgrade_level * 45

func upgrade_reroll_count() -> bool:
	var cost: int = get_reroll_upgrade_cost()
	if cost < 0 or magatama < cost:
		return false
	magatama -= cost
	reroll_upgrade_level += 1
	return true

func get_max_rerolls() -> int:
	return BASE_REROLLS + reroll_upgrade_level

func set_equipped_talismans(ids: Array[String]) -> bool:
	var unique: Array[String] = []
	for sid in ids:
		if not unique.has(sid):
			unique.append(sid)
	if unique.size() > talisman_slot_count:
		return false
	equipped_talismans = unique
	return true

static func calculate_run_reward(wave_reached: int, cleared: bool, multiplier: float = 1.0) -> int:
	var base: int = maxi(0, wave_reached) * 8
	if cleared:
		base += 80
	return int(roundf(float(base) * maxf(1.0, multiplier)))

func has_cleared_any() -> bool:
	for mid in map_records.keys():
		var rec = map_records[mid]
		if typeof(rec) == TYPE_DICTIONARY and bool(rec.get("cleared", false)):
			return true
	return false

func record_map_progress(map_id: String, reached_wave: int, cleared: bool) -> void:
	if map_id.is_empty():
		return
	var prev: Dictionary = get_map_record(map_id)
	var best_w: int = maxi(int(prev.get("best_wave", 0)), maxi(0, reached_wave))
	var was_cleared: bool = bool(prev.get("cleared", false)) or cleared
	map_records[map_id] = {
		"best_wave": best_w,
		"cleared": was_cleared,
	}

func get_map_record(map_id: String) -> Dictionary:
	if map_records.has(map_id) and typeof(map_records[map_id]) == TYPE_DICTIONARY:
		var r: Dictionary = map_records[map_id]
		return {
			"best_wave": int(r.get("best_wave", 0)),
			"cleared": bool(r.get("cleared", false)),
		}
	return {"best_wave": 0, "cleared": false}

func get_map_stamp(map_id: String) -> String:
	var r := get_map_record(map_id)
	if int(r["best_wave"]) >= 25:
		return "極"
	if bool(r["cleared"]):
		return "完"
	return ""

func to_dict() -> Dictionary:
	return {
		"magatama": magatama,
		"tower_upgrade_levels": tower_upgrade_levels.duplicate(),
		"unlocked_recipes": unlocked_recipes.duplicate(),
		"weight_talent_levels": weight_talent_levels.duplicate(),
		"weight_talent_spent": weight_talent_spent,
		"talisman_slot_count": talisman_slot_count,
		"talisman_power_level": talisman_power_level,
		"reroll_upgrade_level": reroll_upgrade_level,
		"equipped_talismans": equipped_talismans.duplicate(),
		"sfx_muted": sfx_muted,
		"bgm_muted": bgm_muted,
		"locale": locale,
		"tutorial_completed": tutorial_completed,
		"map_records": map_records.duplicate(true),
	}

static func from_dict(d: Dictionary, default_recipes: Array[String]) -> MetaProfile:
	var p := create_default(default_recipes)
	p.magatama = int(d.get("magatama", 150))
	p.tower_upgrade_levels = Dictionary(d.get("tower_upgrade_levels", {})).duplicate()
	var saved_recipes: Array = d.get("unlocked_recipes", default_recipes)
	p.unlocked_recipes.clear()
	for r in saved_recipes:
		var r_str := str(r)
		if not p.unlocked_recipes.has(r_str):
			p.unlocked_recipes.append(r_str)
	for def_r in default_recipes:
		if not p.unlocked_recipes.has(def_r):
			p.unlocked_recipes.append(def_r)
	p.weight_talent_levels = Dictionary(d.get("weight_talent_levels", {})).duplicate()
	p.weight_talent_spent = int(d.get("weight_talent_spent", 0))
	p.talisman_slot_count = clampi(int(d.get("talisman_slot_count", 1)), 1, MAX_TALISMAN_SLOTS)
	p.talisman_power_level = clampi(int(d.get("talisman_power_level", 0)), 0, MAX_TALISMAN_POWER_LEVEL)
	p.reroll_upgrade_level = clampi(int(d.get("reroll_upgrade_level", 0)), 0, MAX_REROLL_UPGRADE)
	var eq: Array = d.get("equipped_talismans", [])
	p.equipped_talismans.clear()
	for sid in eq:
		if p.equipped_talismans.size() < p.talisman_slot_count:
			p.equipped_talismans.append(str(sid))
	p.sfx_muted = bool(d.get("sfx_muted", false))
	p.bgm_muted = bool(d.get("bgm_muted", false))
	p.locale = str(d.get("locale", ""))
	p.tutorial_completed = bool(d.get("tutorial_completed", false))
	var raw_rec = d.get("map_records", {})
	if typeof(raw_rec) == TYPE_DICTIONARY:
		for mid in raw_rec.keys():
			if typeof(raw_rec[mid]) == TYPE_DICTIONARY:
				p.map_records[str(mid)] = {
					"best_wave": int(raw_rec[mid].get("best_wave", 0)),
					"cleared": bool(raw_rec[mid].get("cleared", false)),
				}
	return p

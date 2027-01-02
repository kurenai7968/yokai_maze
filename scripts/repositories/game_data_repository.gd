class_name GameDataRepository
extends RefCounted

# Repository for static game data loaded from res://data/*.json.
# Owns all JSON deserialization into MapData / ShikigamiData / RecipeData / WaveData.

var balance: BalanceConfig
var base_shikigami_ids: Array[String] = []
var shikigami_by_id: Dictionary = {}  # String -> ShikigamiData
var recipes_by_id: Dictionary = {}    # String -> RecipeData
var recipes_ordered: Array[RecipeData] = []
var maps_by_id: Dictionary = {}       # String -> MapData
var maps_ordered: Array[MapData] = []
var standard_waves: Array[WaveData] = []

var _loaded: bool = false

func _init(p_balance: BalanceConfig = null) -> void:
	balance = p_balance if p_balance != null else BalanceConfig.load_from_json()

func load_all_if_needed() -> void:
	if _loaded:
		return
	load_all()

func load_all() -> void:
	_load_maps(AppConfig.MAPS_JSON_PATH)
	_load_shikigami(AppConfig.SHIKIGAMI_JSON_PATH)
	_load_recipes(AppConfig.RECIPES_JSON_PATH)
	_load_waves(AppConfig.WAVES_JSON_PATH)
	_loaded = true

func get_map(map_id: String) -> MapData:
	load_all_if_needed()
	if maps_by_id.has(map_id):
		return maps_by_id[map_id]
	return maps_by_id.get("shrine_courtyard")

func get_shikigami(shikigami_id: String) -> ShikigamiData:
	load_all_if_needed()
	return shikigami_by_id.get(shikigami_id)

func get_recipe(recipe_id: String) -> RecipeData:
	load_all_if_needed()
	return recipes_by_id.get(recipe_id)

func get_default_unlocked_recipe_ids() -> Array[String]:
	load_all_if_needed()
	var ids: Array[String] = []
	for r in recipes_ordered:
		if r.unlocked_by_default:
			ids.append(r.id)
	return ids

func get_wave(wave_number: int) -> WaveData:
	load_all_if_needed()
	if wave_number >= 1 and wave_number <= standard_waves.size():
		return standard_waves[wave_number - 1]
	return generate_endless_wave(wave_number)

func generate_endless_wave(wave_number: int) -> WaveData:
	var max_std: int = balance.standard_max_wave
	var extra: int = maxi(1, wave_number - max_std)
	var is_boss: bool = (wave_number % 5 == 0)
	var is_flying: bool = (not is_boss) and (wave_number % 4 == 3)
	var w20_hp: float = 42.0 * pow(1.26, max_std - 1)
	var hp: float = w20_hp * pow(1.32, extra)
	var count: int = 1 if is_boss else 16 + mini(14, extra)
	if is_boss:
		hp *= 11.0
	elif is_flying:
		hp *= 0.85
	var e_key: String = "enemy.endless_boss" if is_boss else ("enemy.endless_flying" if is_flying else "enemy.endless_wisp")
	var e_name: String = App.l10n.t(e_key) if (App != null and App.l10n != null) else ("無盡墨王（王）" if is_boss else ("無盡玄鶴（空軍）" if is_flying else "無盡墨靈"))
	return WaveData.create(
		wave_number,
		"endless_%d" % wave_number,
		e_name,
		count,
		0.42,
		roundf(hp),
		1.60 if is_boss else 2.85,
		10.5 + extra * 1.8,
		is_flying,
		is_boss,
		60 if is_boss else 8,
		50 + extra * 5
	)

func get_effective_meta_level(shikigami_id: String, profile: MetaProfile) -> int:
	load_all_if_needed()
	if profile == null:
		return 0
	var sd: ShikigamiData = shikigami_by_id.get(shikigami_id)
	if sd == null or not sd.is_special:
		return profile.get_tower_upgrade_level(shikigami_id)
	for r in recipes_ordered:
		if r.result_tower_id == shikigami_id and not r.ingredients.is_empty():
			var total_lv: float = 0.0
			for ing in r.ingredients:
				total_lv += float(profile.get_tower_upgrade_level(str(ing["shikigami_id"])))
			return int(roundf(total_lv / float(r.ingredients.size())))
	return profile.get_tower_upgrade_level(shikigami_id)

func _read_json_array(path: String) -> Array:
	if not FileAccess.file_exists(path):
		push_error("GameDataRepository: missing JSON file: %s" % path)
		return []
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("GameDataRepository: cannot open JSON file: %s" % path)
		return []
	var text := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_ARRAY:
		push_error("GameDataRepository: expected JSON Array in %s" % path)
		return []
	return parsed

func _to_vec2i(arr: Array) -> Vector2i:
	return Vector2i(int(arr[0]), int(arr[1]))

func _to_vec2i_array(raw: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for item in raw:
		out.append(_to_vec2i(item))
	return out

func _parse_target_mode(mode_name: String) -> int:
	match mode_name:
		"GROUND_ONLY":
			return Enums.TargetMode.GROUND_ONLY
		"AIR_PRIORITY":
			return Enums.TargetMode.AIR_PRIORITY
		_:
			return Enums.TargetMode.AIR_AND_GROUND

func _parse_tier(tier_val) -> int:
	if typeof(tier_val) == TYPE_INT or typeof(tier_val) == TYPE_FLOAT:
		return int(tier_val)
	match str(tier_val):
		"PAPER":
			return Enums.Tier.PAPER
		"VERMILION":
			return Enums.Tier.VERMILION
		"GOLD":
			return Enums.Tier.GOLD
		"DIVINE":
			return Enums.Tier.DIVINE
		_:
			return Enums.Tier.PAPER

func _load_maps(path: String) -> void:
	maps_by_id.clear()
	maps_ordered.clear()
	for raw in _read_json_array(path):
		var d: Dictionary = raw
		var m := MapData.create(
			str(d["id"]),
			str(d["display_name"]),
			_to_vec2i(d["grid_size"]),
			_to_vec2i(d["spawn"]),
			_to_vec2i(d["goal"]),
			_to_vec2i_array(d.get("checkpoints", [])),
			_to_vec2i_array(d.get("natural_obstacles", [])),
			str(d.get("description", "")),
			int(d.get("difficulty", 1))
		)
		maps_by_id[m.id] = m
		maps_ordered.append(m)

func _load_shikigami(path: String) -> void:
	base_shikigami_ids.clear()
	shikigami_by_id.clear()
	for raw in _read_json_array(path):
		var d: Dictionary = raw
		var s := ShikigamiData.create(
			str(d["id"]),
			str(d["display_name"]),
			str(d["kanji"]),
			str(d.get("description", "")),
			bool(d.get("is_special", false)),
			str(d.get("color", "#2B2621")),
			float(d.get("base_damage", 10.0)),
			float(d.get("attack_rate", 1.0)),
			float(d.get("range_cells", 3.0)),
			_parse_target_mode(str(d.get("target_mode", "AIR_AND_GROUND"))),
			str(d.get("effect_type", "none")),
			float(d.get("effect_value", 0.0))
		)
		shikigami_by_id[s.id] = s
		if not s.is_special:
			base_shikigami_ids.append(s.id)

func _load_recipes(path: String) -> void:
	recipes_by_id.clear()
	recipes_ordered.clear()
	for raw in _read_json_array(path):
		var d: Dictionary = raw
		var ings: Array[Dictionary] = []
		for ing in d.get("ingredients", []):
			ings.append({
				"shikigami_id": str(ing["shikigami_id"]),
				"tier": _parse_tier(ing["tier"]),
			})
		var r := RecipeData.create(
			str(d["id"]),
			str(d["result_tower_id"]),
			str(d["display_name"]),
			ings,
			bool(d.get("unlocked_by_default", false)),
			int(d.get("unlock_cost_magatama", 0))
		)
		recipes_by_id[r.id] = r
		recipes_ordered.append(r)

func _load_waves(path: String) -> void:
	standard_waves.clear()
	for raw in _read_json_array(path):
		var d: Dictionary = raw
		standard_waves.append(WaveData.create(
			int(d["wave_number"]),
			str(d["enemy_id"]),
			str(d["enemy_name"]),
			int(d["count"]),
			float(d["spawn_interval"]),
			float(d["hp"]),
			float(d["speed"]),
			float(d["armor"]),
			bool(d.get("is_flying", false)),
			bool(d.get("is_boss", false)),
			int(d.get("spirit_reward", 3)),
			int(d.get("clear_bonus", 20))
		))

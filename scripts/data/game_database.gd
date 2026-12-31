extends Node

# Central data registry (Autoload: GameDatabase)
# Holds all Shikigami, Great Yokai, Recipes, Maps, Waves, and Summon Level odds.

const STANDARD_MAX_WAVE: int = 20
const LANTERN_REMOVE_COST: int = 15

# Global Barrier Array (升陣): infinite scaling global damage aura (+12% per level above Lv.1)
const BARRIER_DAMAGE_BONUS_PER_LEVEL: float = 0.12

# Single-Tower Infuse (單塔灌靈): infinite scaling per-tower damage (+18% per level)
const INFUSE_DAMAGE_BONUS_PER_LEVEL: float = 0.18
const INFUSE_BASE_COST: int = 25
const INFUSE_STEP_COST: int = 20

# Spirit Reroll (改命用完後的靈力重抽): escalates within the same round, resets each wave
const SPIRIT_REROLL_BASE_COST: int = 20
const SPIRIT_REROLL_STEP_COST: int = 15

# Natural Wave-Based Tier Odds -> [PAPER, VERMILION, GOLD, DIVINE]
# Higher waves automatically unlock higher rarity odds; Barrier Array no longer gates rarity.
const WAVE_TIER_BRACKETS: Array[Dictionary] = [
	{"min_wave": 19, "odds": [0.05, 0.25, 0.42, 0.28]},
	{"min_wave": 15, "odds": [0.15, 0.35, 0.35, 0.15]},
	{"min_wave": 11, "odds": [0.28, 0.40, 0.25, 0.07]},
	{"min_wave": 7,  "odds": [0.45, 0.38, 0.15, 0.02]},
	{"min_wave": 4,  "odds": [0.65, 0.30, 0.05, 0.00]},
	{"min_wave": 1,  "odds": [0.85, 0.15, 0.00, 0.00]},
]

var base_shikigami_ids: Array[String] = []
var shikigami_by_id: Dictionary = {}  # String -> ShikigamiData
var recipes_by_id: Dictionary = {}    # String -> RecipeData
var recipes_ordered: Array[RecipeData] = []
var maps_by_id: Dictionary = {}       # String -> MapData
var maps_ordered: Array[MapData] = []
var standard_waves: Array[WaveData] = []

func _ready() -> void:
	initialize_if_needed()

func initialize_if_needed() -> void:
	if not shikigami_by_id.is_empty():
		return
	_register_maps()
	_register_base_shikigami()
	_register_special_yokai_and_recipes()
	_register_standard_waves()

func _register_maps() -> void:
	maps_by_id.clear()
	maps_ordered.clear()
	var list: Array[MapData] = [
		# 1. Default balanced Sumi-e Shrine Courtyard
		MapData.create(
			"shrine_courtyard",
			"古社幽庭",
			Vector2i(19, 11),
			Vector2i(0, 5),
			Vector2i(18, 5),
			[Vector2i(5, 2), Vector2i(9, 8), Vector2i(13, 2)],
			[Vector2i(3, 5), Vector2i(7, 5), Vector2i(11, 5), Vector2i(15, 5)],
			"三座鳥居與四處古庭巨石，結構均衡，適合初入結界與各類流派。",
			1
		),
		# 2. Open Bamboo Scroll (ultimate maze-building freedom)
		MapData.create(
			"bamboo_scroll",
			"翠竹長卷",
			Vector2i(19, 11),
			Vector2i(0, 2),
			Vector2i(18, 8),
			[Vector2i(6, 8), Vector2i(12, 2), Vector2i(12, 8)],
			[],
			"無天然障礙的開闊竹林長卷，能盡情構築超長蛇形迷宮。",
			1
		),
		# 3. Misty Vermilion Bridge (4 Torii + central mist river barrier)
		MapData.create(
			"misty_bridge",
			"霧鎖朱橋",
			Vector2i(19, 11),
			Vector2i(0, 5),
			Vector2i(18, 5),
			[Vector2i(4, 1), Vector2i(9, 9), Vector2i(14, 1), Vector2i(14, 9)],
			[Vector2i(5, 5), Vector2i(6, 5), Vector2i(7, 5), Vector2i(11, 5), Vector2i(12, 5), Vector2i(13, 5)],
			"中央霧沼隔絕南北，四座鳥居迫使穢鬼穿越朱橋反覆折返。",
			2
		),
		# 4. Thousand Torii Labyrinth (4 Torii + scattered steles, tactical challenge)
		MapData.create(
			"torii_labyrinth",
			"千本鳥居",
			Vector2i(19, 11),
			Vector2i(0, 1),
			Vector2i(18, 9),
			[Vector2i(6, 9), Vector2i(9, 1), Vector2i(12, 9), Vector2i(16, 2)],
			[Vector2i(3, 3), Vector2i(3, 7), Vector2i(7, 5), Vector2i(11, 5), Vector2i(15, 6), Vector2i(9, 7)],
			"四座交錯鳥居與六座古碑錯落分佈，考驗緊湊佈局與臨場結印節奏。",
			3
		),
	]
	for m in list:
		maps_by_id[m.id] = m
		maps_ordered.append(m)

func _register_base_shikigami() -> void:
	var list: Array[ShikigamiData] = [
		ShikigamiData.create(
			"kitsune", "白狐", "狐",
			"單體靈火攻擊，附帶灼燒傷害",
			false, "#C84B31", 18.0, 1.15, 3.2,
			Enums.TargetMode.AIR_AND_GROUND, "burn", 0.35
		),
		ShikigamiData.create(
			"yukionna", "雪女", "雪",
			"霜雪清風，緩速範圍內穢鬼",
			false, "#4A7C9B", 11.0, 0.95, 3.4,
			Enums.TargetMode.AIR_AND_GROUND, "slow", 0.30
		),
		ShikigamiData.create(
			"raiju", "雷獸", "雷",
			"疾電連擊，傷害可彈跳至鄰近目標",
			false, "#B88A2E", 14.0, 1.25, 3.0,
			Enums.TargetMode.AIR_AND_GROUND, "chain", 2.0
		),
		ShikigamiData.create(
			"karasu", "鴉天狗", "鴉",
			"遠距羽刃，優先狙擊飛行穢鬼",
			false, "#2F3E46", 16.0, 1.10, 4.6,
			Enums.TargetMode.AIR_PRIORITY, "anti_air", 1.5
		),
		ShikigamiData.create(
			"kodama", "木靈", "木",
			"林間古靈，賦予目標易傷破甲印記",
			false, "#4F772D", 12.0, 1.05, 3.2,
			Enums.TargetMode.GROUND_ONLY, "shred", 0.25
		),
		ShikigamiData.create(
			"kappa", "河童", "河",
			"連發清泉水玉，極高攻速並微幅減速",
			false, "#2A9D8F", 9.0, 2.00, 2.9,
			Enums.TargetMode.AIR_AND_GROUND, "rapid_slow", 0.15
		),
	]
	for s in list:
		base_shikigami_ids.append(s.id)
		shikigami_by_id[s.id] = s

func _register_special_yokai_and_recipes() -> void:
	var specials: Array[ShikigamiData] = [
		ShikigamiData.create(
			"kyubi", "九尾白狐", "九",
			"【大妖怪】狐火霜華交織，高傷灼燒兼減速",
			true, "#D65A31", 72.0, 1.35, 4.0,
			Enums.TargetMode.AIR_AND_GROUND, "burn_slow", 0.45
		),
		ShikigamiData.create(
			"daitengu", "大天狗", "天",
			"【大妖怪】超長射程天雷疾風，空軍剋星",
			true, "#264653", 68.0, 1.45, 5.8,
			Enums.TargetMode.AIR_PRIORITY, "anti_air_chain", 2.0
		),
		ShikigamiData.create(
			"nekomata", "雙尾貓又", "貓",
			"【大妖怪】靈巧雙重連擊，極速連發靈玉",
			true, "#9B5DE5", 46.0, 2.40, 3.6,
			Enums.TargetMode.AIR_AND_GROUND, "double_strike", 2.0
		),
		ShikigamiData.create(
			"yuki_hime", "冰華姬", "冰",
			"【大妖怪】大範圍寒霧領域，強效緩速並附帶易傷",
			true, "#3A86FF", 54.0, 1.10, 4.2,
			Enums.TargetMode.AIR_AND_GROUND, "frost_shred", 0.45
		),
		ShikigamiData.create(
			"raijin", "雷神", "神",
			"【神明】天鼓轟鳴，高傷多目標連鎖落雷",
			true, "#D4A017", 155.0, 1.40, 4.8,
			Enums.TargetMode.AIR_AND_GROUND, "chain", 4.0
		),
		ShikigamiData.create(
			"kirin", "祥瑞麒麟", "麒",
			"【神明】瑞光破甲，對高護甲與 Boss 造成巨額傷害",
			true, "#386641", 170.0, 1.25, 4.6,
			Enums.TargetMode.AIR_AND_GROUND, "shred", 0.50
		),
		ShikigamiData.create(
			"ryujin", "水墨龍神", "龍",
			"【神明】墨浪翻湧，大範圍群體重擊與深層緩速",
			true, "#1D3557", 145.0, 1.30, 5.0,
			Enums.TargetMode.AIR_AND_GROUND, "slow", 0.50
		),
		ShikigamiData.create(
			"amaterasu_avatar", "天照日輪", "照",
			"【神明】日輪神輝普照結界，全場超遠射程灼光",
			true, "#E63946", 210.0, 1.50, 6.2,
			Enums.TargetMode.AIR_AND_GROUND, "burn", 0.60
		),
	]
	for s in specials:
		shikigami_by_id[s.id] = s

	var recipe_list: Array[RecipeData] = [
		# 4 default-unlocked 2-unit recipes
		RecipeData.create(
			"recipe_kyubi", "kyubi", "九尾白狐",
			[
				{"shikigami_id": "kitsune", "tier": Enums.Tier.VERMILION},
				{"shikigami_id": "yukionna", "tier": Enums.Tier.PAPER},
			],
			true, 0
		),
		RecipeData.create(
			"recipe_daitengu", "daitengu", "大天狗",
			[
				{"shikigami_id": "karasu", "tier": Enums.Tier.VERMILION},
				{"shikigami_id": "raiju", "tier": Enums.Tier.PAPER},
			],
			true, 0
		),
		RecipeData.create(
			"recipe_nekomata", "nekomata", "雙尾貓又",
			[
				{"shikigami_id": "kitsune", "tier": Enums.Tier.PAPER},
				{"shikigami_id": "kappa", "tier": Enums.Tier.VERMILION},
			],
			true, 0
		),
		RecipeData.create(
			"recipe_yuki_hime", "yuki_hime", "冰華姬",
			[
				{"shikigami_id": "yukionna", "tier": Enums.Tier.VERMILION},
				{"shikigami_id": "kodama", "tier": Enums.Tier.PAPER},
			],
			true, 0
		),
		# 4 meta-unlockable 3-unit deity recipes
		RecipeData.create(
			"recipe_raijin", "raijin", "雷神",
			[
				{"shikigami_id": "raiju", "tier": Enums.Tier.GOLD},
				{"shikigami_id": "karasu", "tier": Enums.Tier.VERMILION},
				{"shikigami_id": "kappa", "tier": Enums.Tier.VERMILION},
			],
			false, 120
		),
		RecipeData.create(
			"recipe_kirin", "kirin", "祥瑞麒麟",
			[
				{"shikigami_id": "kodama", "tier": Enums.Tier.GOLD},
				{"shikigami_id": "kitsune", "tier": Enums.Tier.VERMILION},
				{"shikigami_id": "yukionna", "tier": Enums.Tier.VERMILION},
			],
			false, 140
		),
		RecipeData.create(
			"recipe_ryujin", "ryujin", "水墨龍神",
			[
				{"shikigami_id": "kappa", "tier": Enums.Tier.GOLD},
				{"shikigami_id": "yukionna", "tier": Enums.Tier.GOLD},
				{"shikigami_id": "raiju", "tier": Enums.Tier.VERMILION},
			],
			false, 160
		),
		RecipeData.create(
			"recipe_amaterasu", "amaterasu_avatar", "天照日輪",
			[
				{"shikigami_id": "kitsune", "tier": Enums.Tier.GOLD},
				{"shikigami_id": "karasu", "tier": Enums.Tier.GOLD},
				{"shikigami_id": "kodama", "tier": Enums.Tier.GOLD},
			],
			false, 200
		),
	]
	for r in recipe_list:
		recipes_by_id[r.id] = r
		recipes_ordered.append(r)

func _register_standard_waves() -> void:
	standard_waves.clear()
	for w in range(1, STANDARD_MAX_WAVE + 1):
		var is_boss: bool = (w % 5 == 0)
		var is_flying: bool = (w == 7 or w == 13 or w == 17)
		var base_hp: float = 42.0 * pow(1.26, w - 1)
		var enemy_id: String = "ink_wisp"
		var enemy_name: String = "墨影靈"
		var count: int = 8 + int(w / 2)
		var interval: float = maxf(0.42, 0.88 - w * 0.018)
		var speed: float = 2.05 + minf(1.25, w * 0.052)
		var armor: float = floorf(float(w) / 3.0) * 1.75
		var reward: int = 3 + int(w / 4)
		var clear_bonus: int = 18 + w * 2

		if is_boss:
			enemy_id = "ink_boss_%d" % w
			enemy_name = "墨雲大靈（王）"
			count = 1
			interval = 1.0
			base_hp *= 10.5
			speed = 1.50
			armor += 4.5
			reward = 32 + w * 2
			clear_bonus = 35 + w * 3
		elif is_flying:
			enemy_id = "paper_crane_spirit"
			enemy_name = "玄鶴飛靈（空軍）"
			count = 8 + int(w / 3)
			base_hp *= 0.84
			speed = 2.65
			armor = maxf(0.0, armor - 1.0)

		standard_waves.append(WaveData.create(
			w, enemy_id, enemy_name, count, interval,
			roundf(base_hp), speed, armor, is_flying, is_boss, reward, clear_bonus
		))

func get_wave(wave_number: int) -> WaveData:
	initialize_if_needed()
	if wave_number >= 1 and wave_number <= standard_waves.size():
		return standard_waves[wave_number - 1]
	return generate_endless_wave(wave_number)

func generate_endless_wave(wave_number: int) -> WaveData:
	var extra: int = maxi(1, wave_number - STANDARD_MAX_WAVE)
	var is_boss: bool = (wave_number % 5 == 0)
	var is_flying: bool = (not is_boss) and (wave_number % 4 == 3)
	var w20_hp: float = 42.0 * pow(1.26, STANDARD_MAX_WAVE - 1)
	var hp: float = w20_hp * pow(1.32, extra)
	var count: int = 1 if is_boss else 16 + mini(14, extra)
	if is_boss:
		hp *= 11.0
	elif is_flying:
		hp *= 0.85
	var e_name: String = "無盡墨王（王）" if is_boss else ("無盡玄鶴（空軍）" if is_flying else "無盡墨靈")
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

func get_default_unlocked_recipe_ids() -> Array[String]:
	initialize_if_needed()
	var ids: Array[String] = []
	for r in recipes_ordered:
		if r.unlocked_by_default:
			ids.append(r.id)
	return ids

func get_map(map_id: String) -> MapData:
	initialize_if_needed()
	if maps_by_id.has(map_id):
		return maps_by_id[map_id]
	return maps_by_id["shrine_courtyard"]

func get_summon_upgrade_cost(current_level: int) -> int:
	var lv: int = maxi(1, current_level)
	var d: int = lv - 1
	return 35 + d * 25 + d * d * 5

func get_barrier_damage_multiplier(summon_level: int) -> float:
	return 1.0 + float(maxi(0, summon_level - 1)) * BARRIER_DAMAGE_BONUS_PER_LEVEL

func get_tower_infuse_cost(current_infuse_level: int) -> int:
	return INFUSE_BASE_COST + maxi(0, current_infuse_level) * INFUSE_STEP_COST

func get_infuse_damage_multiplier(infuse_level: int) -> float:
	return 1.0 + float(maxi(0, infuse_level)) * INFUSE_DAMAGE_BONUS_PER_LEVEL

func get_spirit_reroll_cost(round_spirit_rerolls_used: int) -> int:
	return SPIRIT_REROLL_BASE_COST + maxi(0, round_spirit_rerolls_used) * SPIRIT_REROLL_STEP_COST

func get_wave_tier_odds(wave_number: int) -> Array:
	var w: int = maxi(1, wave_number)
	for bracket in WAVE_TIER_BRACKETS:
		if w >= int(bracket["min_wave"]):
			return bracket["odds"]
	return WAVE_TIER_BRACKETS[WAVE_TIER_BRACKETS.size() - 1]["odds"]

func get_tier_odds(wave_number: int) -> Array:
	return get_wave_tier_odds(wave_number)

# Base shikigami use their own Meta upgrade level; Great Yokai / Deities inherit
# the rounded average Meta upgrade level of their recipe ingredients so late-game builds scale.
func get_effective_meta_level(shikigami_id: String, profile: MetaProfile) -> int:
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

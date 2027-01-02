extends Node

# Transitional proxy delegating to App.data_repo and App.balance.
# Removed once all pages/battle/tests complete migration to App Composition Root.

const STANDARD_MAX_WAVE: int = 20
const LANTERN_REMOVE_COST: int = 15
const BARRIER_DAMAGE_BONUS_PER_LEVEL: float = 0.12
const INFUSE_DAMAGE_BONUS_PER_LEVEL: float = 0.18
const INFUSE_BASE_COST: int = 25
const INFUSE_STEP_COST: int = 20
const SPIRIT_REROLL_BASE_COST: int = 20
const SPIRIT_REROLL_STEP_COST: int = 15

var base_shikigami_ids: Array[String]:
	get:
		App.initialize_if_needed()
		return App.data_repo.base_shikigami_ids

var shikigami_by_id: Dictionary:
	get:
		App.initialize_if_needed()
		return App.data_repo.shikigami_by_id

var recipes_by_id: Dictionary:
	get:
		App.initialize_if_needed()
		return App.data_repo.recipes_by_id

var recipes_ordered: Array[RecipeData]:
	get:
		App.initialize_if_needed()
		return App.data_repo.recipes_ordered

var maps_by_id: Dictionary:
	get:
		App.initialize_if_needed()
		return App.data_repo.maps_by_id

var maps_ordered: Array[MapData]:
	get:
		App.initialize_if_needed()
		return App.data_repo.maps_ordered

var standard_waves: Array[WaveData]:
	get:
		App.initialize_if_needed()
		return App.data_repo.standard_waves

func initialize_if_needed() -> void:
	App.initialize_if_needed()

func get_wave(wave_number: int) -> WaveData:
	App.initialize_if_needed()
	return App.data_repo.get_wave(wave_number)

func generate_endless_wave(wave_number: int) -> WaveData:
	App.initialize_if_needed()
	return App.data_repo.generate_endless_wave(wave_number)

func get_default_unlocked_recipe_ids() -> Array[String]:
	App.initialize_if_needed()
	return App.data_repo.get_default_unlocked_recipe_ids()

func get_map(map_id: String) -> MapData:
	App.initialize_if_needed()
	return App.data_repo.get_map(map_id)

func get_summon_upgrade_cost(current_level: int) -> int:
	App.initialize_if_needed()
	return App.balance.get_summon_upgrade_cost(current_level)

func get_barrier_damage_multiplier(summon_level: int) -> float:
	App.initialize_if_needed()
	return App.balance.get_barrier_damage_multiplier(summon_level)

func get_tower_infuse_cost(current_infuse_level: int) -> int:
	App.initialize_if_needed()
	return App.balance.get_tower_infuse_cost(current_infuse_level)

func get_infuse_damage_multiplier(infuse_level: int) -> float:
	App.initialize_if_needed()
	return App.balance.get_infuse_damage_multiplier(infuse_level)

func get_spirit_reroll_cost(round_spirit_rerolls_used: int) -> int:
	App.initialize_if_needed()
	return App.balance.get_spirit_reroll_cost(round_spirit_rerolls_used)

func get_wave_tier_odds(wave_number: int) -> Array:
	App.initialize_if_needed()
	return App.balance.get_wave_tier_odds(wave_number)

func get_tier_odds(wave_number: int) -> Array:
	return get_wave_tier_odds(wave_number)

func get_effective_meta_level(shikigami_id: String, profile: MetaProfile) -> int:
	App.initialize_if_needed()
	return App.data_repo.get_effective_meta_level(shikigami_id, profile)

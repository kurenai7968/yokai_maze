class_name SynthesisService
extends RefCounted

# Returns Array of Dictionaries:
# {
#   "shikigami_id": String,
#   "from_tier": int,
#   "to_tier": int,
#   "upgrade_steps": int,    # 1 (2-of-a-kind) or 2 (4-of-a-kind)
#   "required_count": int,   # 2 or 4
#   "matching_ids": Array[int]
# }
static func get_same_round_merge_options(candidates: Array[TowerInstance]) -> Array[Dictionary]:
	var groups: Dictionary = {}  # "id:tier" -> Array[TowerInstance]
	for c in candidates:
		var key := "%s:%d" % [c.shikigami_id, c.tier]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(c)

	var options: Array[Dictionary] = []
	for key in groups.keys():
		var list: Array = groups[key]
		if list.size() < 2:
			continue
		var sample: TowerInstance = list[0]
		if sample.tier >= Enums.Tier.DIVINE:
			continue

		var ids: Array[int] = []
		for t in list:
			ids.append(t.instance_id)

		# Standard 2-of-a-kind -> +1 tier
		options.append({
			"shikigami_id": sample.shikigami_id,
			"from_tier": sample.tier,
			"to_tier": mini(Enums.Tier.DIVINE, sample.tier + 1),
			"upgrade_steps": 1,
			"required_count": 2,
			"matching_ids": ids.duplicate(),
		})

		# Rare 4-of-a-kind -> +2 tiers (only when +2 is strictly better than +1)
		if list.size() >= 4 and sample.tier + 2 <= Enums.Tier.DIVINE:
			options.append({
				"shikigami_id": sample.shikigami_id,
				"from_tier": sample.tier,
				"to_tier": sample.tier + 2,
				"upgrade_steps": 2,
				"required_count": 4,
				"matching_ids": ids.duplicate(),
			})

	return options

# Evaluates all unlocked cross-round recipes against permanent board towers
# (plus an optional candidate being considered during PICK).
# Recipe ingredients require tier >= minimum required tier.
# Using a higher-tier material grants +1 bonus infuse level per tier above minimum,
# plus preserves any existing infuse_level on consumed materials.
# Returns:
# {
#   "craftable": Array[{"recipe": RecipeData, "matched_ids": Array[int], "primary_id": int, "over_tier_bonus": int, "total_infuse_bonus": int}],
#   "missing_one": Array[{"recipe": RecipeData, "matched_ids": Array[int], "missing_ingredient": Dictionary}]
# }
static func match_recipe_ingredients(pool: Array[TowerInstance], recipe: RecipeData) -> Dictionary:
	# Sort ingredients by required tier descending so stricter slots match first
	var ordered_ings: Array[Dictionary] = []
	for ing in recipe.ingredients:
		ordered_ings.append(ing)
	ordered_ings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["tier"]) > int(b["tier"])
	)

	var used_ids: Array[int] = []
	var missing_list: Array[Dictionary] = []
	var over_tier_bonus: int = 0
	var inherited_infuse: int = 0

	for ing in ordered_ings:
		var req_sid: String = ing["shikigami_id"]
		var req_tier: int = int(ing["tier"])
		# Prefer the lowest qualifying tier (and lowest infuse_level) to preserve stronger towers
		var best_t: TowerInstance = null
		for t in pool:
			if used_ids.has(t.instance_id):
				continue
			if t.shikigami_id != req_sid or t.tier < req_tier:
				continue
			if best_t == null or t.tier < best_t.tier or (t.tier == best_t.tier and t.infuse_level < best_t.infuse_level):
				best_t = t
		if best_t != null:
			used_ids.append(best_t.instance_id)
			over_tier_bonus += maxi(0, best_t.tier - req_tier)
			inherited_infuse += maxi(0, best_t.infuse_level)
		else:
			missing_list.append(ing)

	return {
		"matched_ids": used_ids,
		"missing_list": missing_list,
		"over_tier_bonus": over_tier_bonus,
		"total_infuse_bonus": over_tier_bonus + inherited_infuse,
	}

static func evaluate_recipes(
	board_towers: Array[TowerInstance],
	recipes: Array[RecipeData],
	unlocked_recipe_ids: Array[String],
	extra_candidate: TowerInstance = null
) -> Dictionary:
	var pool: Array[TowerInstance] = []
	for t in board_towers:
		if not t.is_candidate:
			pool.append(t)
	if extra_candidate != null:
		pool.append(extra_candidate)

	var craftable: Array[Dictionary] = []
	var missing_one: Array[Dictionary] = []

	for recipe in recipes:
		if not unlocked_recipe_ids.has(recipe.id):
			continue
		var res := match_recipe_ingredients(pool, recipe)
		var used_ids: Array[int] = res["matched_ids"]
		var missing_list: Array[Dictionary] = res["missing_list"]

		if missing_list.is_empty():
			craftable.append({
				"recipe": recipe,
				"matched_ids": used_ids,
				"primary_id": used_ids[0],
				"over_tier_bonus": int(res["over_tier_bonus"]),
				"total_infuse_bonus": int(res["total_infuse_bonus"]),
			})
		elif missing_list.size() == 1:
			missing_one.append({
				"recipe": recipe,
				"matched_ids": used_ids,
				"missing_ingredient": missing_list[0],
			})

	return {
		"craftable": craftable,
		"missing_one": missing_one,
	}

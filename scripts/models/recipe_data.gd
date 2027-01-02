class_name RecipeData
extends Resource

@export var id: String = ""
@export var result_tower_id: String = ""
var _display_name_raw: String = ""
@export var display_name: String:
	get:
		return get_localized_name()
	set(value):
		_display_name_raw = value
# Array of {"shikigami_id": String, "tier": int}
@export var ingredients: Array[Dictionary] = []
@export var unlocked_by_default: bool = true
@export var unlock_cost_magatama: int = 0

static func create(
	p_id: String,
	p_result_id: String,
	p_name: String,
	p_ingredients: Array[Dictionary],
	p_unlocked_by_default: bool = true,
	p_unlock_cost: int = 0
) -> RecipeData:
	var r := RecipeData.new()
	r.id = p_id
	r.result_tower_id = p_result_id
	r.display_name = p_name
	r.ingredients = p_ingredients.duplicate(true)
	r.unlocked_by_default = p_unlocked_by_default
	r.unlock_cost_magatama = p_unlock_cost
	return r

func format_ingredients_text(shikigami_lookup: Dictionary) -> String:
	var parts: PackedStringArray = []
	for ing in ingredients:
		var sid: String = ing["shikigami_id"]
		var tier: int = ing["tier"]
		var s_name: String = sid
		if shikigami_lookup.has(sid):
			s_name = shikigami_lookup[sid].display_name
		parts.append("%s(%s)" % [s_name, Enums.tier_name(tier)])
	return " + ".join(parts)

func get_localized_name() -> String:
	var key := "shikigami.%s.name" % result_tower_id
	if App != null and App.l10n != null and not result_tower_id.is_empty() and App.l10n.has_key(key):
		return App.l10n.t(key)
	return _display_name_raw

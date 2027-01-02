class_name ShikigamiData
extends Resource

@export var id: String = ""
var _display_name_raw: String = ""
var _description_raw: String = ""
@export var display_name: String:
	get:
		return get_localized_name()
	set(value):
		_display_name_raw = value
@export var kanji_seal: String = ""
@export var description: String:
	get:
		return get_localized_description()
	set(value):
		_description_raw = value
@export var is_special: bool = false
@export var ink_color: Color = Color("#3A3A3A")
@export var base_damage: float = 10.0
@export var attack_speed: float = 1.0  # attacks per second
@export var attack_range: float = 3.0  # in grid tiles
@export var target_mode: int = Enums.TargetMode.AIR_AND_GROUND
@export var special_effect_id: String = ""
@export var effect_power: float = 0.0
@export var tier_damage_mult: Array[float] = [1.0, 1.85, 3.2, 5.5]
@export var sprite_path: String = ""

static func create(
	p_id: String,
	p_name: String,
	p_kanji: String,
	p_desc: String,
	p_is_special: bool,
	p_color_hex: String,
	p_damage: float,
	p_speed: float,
	p_range: float,
	p_target_mode: int,
	p_effect_id: String,
	p_effect_power: float
) -> ShikigamiData:
	var d := ShikigamiData.new()
	d.id = p_id
	d.display_name = p_name
	d.kanji_seal = p_kanji
	d.description = p_desc
	d.is_special = p_is_special
	d.ink_color = Color(p_color_hex)
	d.base_damage = p_damage
	d.attack_speed = p_speed
	d.attack_range = p_range
	d.target_mode = p_target_mode
	d.special_effect_id = p_effect_id
	d.effect_power = p_effect_power
	return d

func get_damage_for_tier(tier: int, meta_upgrade_level: int = 0) -> float:
	var idx: int = clampi(tier, 0, tier_damage_mult.size() - 1)
	var mult: float = 1.0 if is_special else tier_damage_mult[idx]
	var meta_mult: float = 1.0 + float(meta_upgrade_level) * 0.12
	return base_damage * mult * meta_mult

func get_dps_for_tier(tier: int, meta_upgrade_level: int = 0) -> float:
	return get_damage_for_tier(tier, meta_upgrade_level) * attack_speed

func get_localized_name() -> String:
	var key := "shikigami.%s.name" % id
	if App != null and App.l10n != null and not id.is_empty() and App.l10n.has_key(key):
		return App.l10n.t(key)
	return _display_name_raw

func get_localized_description() -> String:
	var key := "shikigami.%s.desc" % id
	if App != null and App.l10n != null and not id.is_empty() and App.l10n.has_key(key):
		return App.l10n.t(key)
	return _description_raw

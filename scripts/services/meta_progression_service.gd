class_name MetaProgressionService
extends RefCounted

# App-wide service coordinating MetaProfile persistence and audio preference sync.

var data_repo: GameDataRepository
var save_repo: SaveRepository
var balance: BalanceConfig
var audio: AudioService
var l10n: L10nService

var current_profile: MetaProfile:
	get:
		return save_repo.current_profile if save_repo != null else null
	set(value):
		if save_repo != null:
			save_repo.current_profile = value

func _init(
	p_data_repo: GameDataRepository,
	p_save_repo: SaveRepository,
	p_balance: BalanceConfig,
	p_audio: AudioService = null,
	p_l10n: L10nService = null
) -> void:
	data_repo = p_data_repo
	save_repo = p_save_repo
	balance = p_balance
	audio = p_audio
	l10n = p_l10n

func load_or_create_profile() -> MetaProfile:
	var profile := save_repo.load_profile()
	sync_audio_preferences()
	sync_locale_preference()
	return profile

func save_profile(profile: MetaProfile = null) -> bool:
	return save_repo.save_profile(profile)

func sync_audio_preferences() -> void:
	if current_profile != null and audio != null:
		audio.set_muted(current_profile.sfx_muted)
		audio.set_bgm_muted(current_profile.bgm_muted)

func set_sfx_muted(muted: bool) -> void:
	if current_profile != null:
		current_profile.sfx_muted = muted
	if audio != null:
		audio.set_muted(muted)
	save_profile()

func sync_locale_preference() -> void:
	if l10n == null:
		return
	var saved_code: String = current_profile.locale if current_profile != null else ""
	l10n.initialize_locale(saved_code)

func set_locale(code: String) -> void:
	if l10n != null:
		l10n.set_locale(code, true)
	if current_profile != null:
		current_profile.locale = l10n.current_locale if l10n != null else code
	save_profile()

func set_bgm_muted(muted: bool) -> void:
	if current_profile != null:
		current_profile.bgm_muted = muted
	if audio != null:
		audio.set_bgm_muted(muted)
	save_profile()

func has_affordable_shrine_upgrade(profile: MetaProfile = null) -> bool:
	var p := profile if profile != null else current_profile
	if p == null or data_repo == null:
		return false
	for sid in data_repo.base_shikigami_ids:
		var t_cost := p.get_tower_upgrade_cost(sid)
		if t_cost > 0 and p.magatama >= t_cost:
			return true
		var w_cost := p.get_weight_talent_cost(sid)
		if w_cost > 0 and p.magatama >= w_cost:
			return true
	var slot_cost := p.get_talisman_slot_upgrade_cost()
	if slot_cost > 0 and p.magatama >= slot_cost:
		return true
	var pow_cost := p.get_talisman_power_upgrade_cost()
	if pow_cost > 0 and p.magatama >= pow_cost:
		return true
	var reroll_cost := p.get_reroll_upgrade_cost()
	if reroll_cost > 0 and p.magatama >= reroll_cost:
		return true
	return false

func has_affordable_recipe_unlock(profile: MetaProfile = null) -> bool:
	var p := profile if profile != null else current_profile
	if p == null or data_repo == null:
		return false
	for r in data_repo.recipes_ordered:
		if not p.is_recipe_unlocked(r.id) and r.unlock_cost_magatama > 0 and p.magatama >= r.unlock_cost_magatama:
			return true
	return false

class_name MetaProgressionService
extends RefCounted

# App-wide service coordinating MetaProfile persistence and audio preference sync.

var data_repo: GameDataRepository
var save_repo: SaveRepository
var balance: BalanceConfig
var audio: AudioService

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
	p_audio: AudioService = null
) -> void:
	data_repo = p_data_repo
	save_repo = p_save_repo
	balance = p_balance
	audio = p_audio

func load_or_create_profile() -> MetaProfile:
	var profile := save_repo.load_profile()
	sync_audio_preferences()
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

func set_bgm_muted(muted: bool) -> void:
	if current_profile != null:
		current_profile.bgm_muted = muted
	if audio != null:
		audio.set_bgm_muted(muted)
	save_profile()

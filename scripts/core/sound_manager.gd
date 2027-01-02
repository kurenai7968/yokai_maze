extends Node

# Transitional proxy delegating audio calls to App.audio (AudioService).

var muted: bool:
	get:
		App.initialize_if_needed()
		return App.audio.muted
	set(value):
		App.initialize_if_needed()
		App.audio.set_muted(value)

var bgm_muted: bool:
	get:
		App.initialize_if_needed()
		return App.audio.bgm_muted
	set(value):
		App.initialize_if_needed()
		App.audio.set_bgm_muted(value)

func initialize_if_needed() -> void:
	App.initialize_if_needed()
	App.audio.initialize_if_needed()

func set_muted(value: bool) -> void:
	App.initialize_if_needed()
	App.audio.set_muted(value)

func toggle_mute() -> bool:
	App.initialize_if_needed()
	return App.audio.toggle_mute()

func set_bgm_muted(value: bool) -> void:
	App.initialize_if_needed()
	App.audio.set_bgm_muted(value)

func toggle_bgm_mute() -> bool:
	App.initialize_if_needed()
	return App.audio.toggle_bgm_mute()

func set_combat_intensity(in_combat: bool) -> void:
	App.initialize_if_needed()
	App.audio.set_combat_intensity(in_combat)

func ensure_bgm_playing() -> void:
	App.initialize_if_needed()
	App.audio.ensure_bgm_playing()

func is_sound_loaded(sound_id: String) -> bool:
	App.initialize_if_needed()
	return App.audio.is_sound_loaded(sound_id)

func is_bgm_loaded() -> bool:
	App.initialize_if_needed()
	return App.audio.is_bgm_loaded()

func play(sound_id: String, pitch_jitter: float = 0.0) -> void:
	App.initialize_if_needed()
	App.audio.play(sound_id, pitch_jitter)

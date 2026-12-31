extends Node

# Autoload: SaveManager
# Cross-platform JSON persistence (Mobile sandbox + Web IndexedDB via user://)
# Also holds lightweight session navigation state between MainMenu and BattleScene.

var profile_path: String = "user://save_profile.json"
var snapshot_path: String = "user://run_snapshot.json"

var current_profile: MetaProfile

# Session launch parameters (used when navigating from MainMenu -> BattleScene)
var pending_map_id: String = "shrine_courtyard"
var pending_run_mode: int = Enums.RunMode.STANDARD
var pending_random_seed: int = 0
var resume_snapshot_requested: bool = false

func _ready() -> void:
	load_profile()

func load_profile() -> MetaProfile:
	var defaults: Array[String] = GameDatabase.get_default_unlocked_recipe_ids()
	if not FileAccess.file_exists(profile_path):
		current_profile = MetaProfile.create_default(defaults)
		_sync_sound_pref()
		return current_profile

	var f := FileAccess.open(profile_path, FileAccess.READ)
	if f == null:
		current_profile = MetaProfile.create_default(defaults)
		_sync_sound_pref()
		return current_profile

	var text := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) == TYPE_DICTIONARY:
		current_profile = MetaProfile.from_dict(parsed, defaults)
	else:
		current_profile = MetaProfile.create_default(defaults)
	_sync_sound_pref()
	return current_profile

func _sync_sound_pref() -> void:
	if current_profile != null and SoundManager != null:
		SoundManager.set_muted(current_profile.sfx_muted)
		SoundManager.set_bgm_muted(current_profile.bgm_muted)

func save_profile(profile: MetaProfile = null) -> bool:
	if profile != null:
		current_profile = profile
	if current_profile == null:
		return false
	var f := FileAccess.open(profile_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(current_profile.to_dict(), "\t"))
	f.close()
	return true

func has_run_snapshot() -> bool:
	return FileAccess.file_exists(snapshot_path)

func get_snapshot_summary() -> Dictionary:
	var snap := load_run_snapshot()
	if snap.is_empty():
		return {"exists": false}
	var map_id := str(snap.get("map_id", "shrine_courtyard"))
	var map_name := str(snap.get("map_name", ""))
	if map_name.is_empty():
		var m := GameDatabase.get_map(map_id)
		map_name = m.display_name if m != null else map_id
	return {
		"exists": true,
		"map_id": map_id,
		"map_name": map_name,
		"run_mode": int(snap.get("run_mode", Enums.RunMode.STANDARD)),
		"wave_number": int(snap.get("wave_number", 1)),
		"endless_mode": bool(snap.get("endless_mode", false)),
		"shrine_hp": int(snap.get("shrine_hp", 20)),
		"max_shrine_hp": int(snap.get("max_shrine_hp", 20)),
	}

func save_run_snapshot(snapshot: Dictionary) -> bool:
	var f := FileAccess.open(snapshot_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(snapshot, "\t"))
	f.close()
	return true

func load_run_snapshot() -> Dictionary:
	if not FileAccess.file_exists(snapshot_path):
		return {}
	var f := FileAccess.open(snapshot_path, FileAccess.READ)
	if f == null:
		return {}
	var text := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	return {}

func clear_run_snapshot() -> void:
	if FileAccess.file_exists(snapshot_path):
		DirAccess.remove_absolute(snapshot_path)

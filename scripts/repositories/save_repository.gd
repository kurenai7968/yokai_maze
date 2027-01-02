class_name SaveRepository
extends RefCounted

# Pure JSON persistence repository for MetaProfile and mid-run snapshots.
# Paths are injectable so unit tests can run in complete isolation.

var profile_path: String
var snapshot_path: String
var data_repo: GameDataRepository
var current_profile: MetaProfile

func _init(
	p_data_repo: GameDataRepository = null,
	p_profile_path: String = AppConfig.PROFILE_SAVE_PATH,
	p_snapshot_path: String = AppConfig.RUN_SNAPSHOT_PATH
) -> void:
	data_repo = p_data_repo
	profile_path = p_profile_path
	snapshot_path = p_snapshot_path

func load_profile() -> MetaProfile:
	var defaults: Array[String] = data_repo.get_default_unlocked_recipe_ids() if data_repo != null else []
	if not FileAccess.file_exists(profile_path):
		current_profile = MetaProfile.create_default(defaults)
		return current_profile

	var f := FileAccess.open(profile_path, FileAccess.READ)
	if f == null:
		current_profile = MetaProfile.create_default(defaults)
		return current_profile

	var text := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) == TYPE_DICTIONARY:
		current_profile = MetaProfile.from_dict(parsed, defaults)
	else:
		current_profile = MetaProfile.create_default(defaults)
	return current_profile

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
	if snap.has("map_data") and typeof(snap["map_data"]) == TYPE_DICTIONARY:
		var random_map := MapData.from_dict(snap["map_data"])
		map_name = random_map.get_localized_name()
	elif data_repo != null:
		var m := data_repo.get_map(map_id)
		if m != null:
			map_name = m.get_localized_name()
	if map_name.is_empty():
		map_name = map_id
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

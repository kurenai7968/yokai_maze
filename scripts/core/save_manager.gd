extends Node

# Autoload: SaveManager
# Cross-platform JSON persistence (Mobile sandbox + Web IndexedDB via user://)

var profile_path: String = "user://save_profile.json"
var snapshot_path: String = "user://run_snapshot.json"

var current_profile: MetaProfile

func _ready() -> void:
	load_profile()

func load_profile() -> MetaProfile:
	var defaults: Array[String] = GameDatabase.get_default_unlocked_recipe_ids()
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

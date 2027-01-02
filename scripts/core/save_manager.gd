extends Node

# Transitional proxy delegating persistence to App.save_repo / App.meta_service
# and navigation params to App.router.

var profile_path: String:
	get:
		App.initialize_if_needed()
		return App.save_repo.profile_path
	set(value):
		App.initialize_if_needed()
		App.save_repo.profile_path = value

var snapshot_path: String:
	get:
		App.initialize_if_needed()
		return App.save_repo.snapshot_path
	set(value):
		App.initialize_if_needed()
		App.save_repo.snapshot_path = value

var current_profile: MetaProfile:
	get:
		App.initialize_if_needed()
		return App.save_repo.current_profile
	set(value):
		App.initialize_if_needed()
		App.save_repo.current_profile = value

var pending_map_id: String:
	get:
		App.initialize_if_needed()
		return App.router.pending_map_id
	set(value):
		App.initialize_if_needed()
		App.router.pending_map_id = value

var pending_run_mode: int:
	get:
		App.initialize_if_needed()
		return App.router.pending_run_mode
	set(value):
		App.initialize_if_needed()
		App.router.pending_run_mode = value

var pending_random_seed: int:
	get:
		App.initialize_if_needed()
		return App.router.pending_random_seed
	set(value):
		App.initialize_if_needed()
		App.router.pending_random_seed = value

var resume_snapshot_requested: bool:
	get:
		App.initialize_if_needed()
		return App.router.resume_snapshot_requested
	set(value):
		App.initialize_if_needed()
		App.router.resume_snapshot_requested = value

func load_profile() -> MetaProfile:
	App.initialize_if_needed()
	return App.meta_service.load_or_create_profile()

func save_profile(profile: MetaProfile = null) -> bool:
	App.initialize_if_needed()
	return App.save_repo.save_profile(profile)

func has_run_snapshot() -> bool:
	App.initialize_if_needed()
	return App.save_repo.has_run_snapshot()

func get_snapshot_summary() -> Dictionary:
	App.initialize_if_needed()
	return App.save_repo.get_snapshot_summary()

func save_run_snapshot(snapshot: Dictionary) -> bool:
	App.initialize_if_needed()
	return App.save_repo.save_run_snapshot(snapshot)

func load_run_snapshot() -> Dictionary:
	App.initialize_if_needed()
	return App.save_repo.load_run_snapshot()

func clear_run_snapshot() -> void:
	App.initialize_if_needed()
	App.save_repo.clear_run_snapshot()

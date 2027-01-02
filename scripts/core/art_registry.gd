extends Node

# Transitional proxy delegating asset lookups to App.asset_repo (AssetRepository).

func initialize_if_needed() -> void:
	App.initialize_if_needed()
	App.asset_repo.initialize_if_needed()

func get_shikigami_sprite_path(shikigami_id: String) -> String:
	App.initialize_if_needed()
	return App.asset_repo.get_shikigami_sprite_path(shikigami_id)

func get_shikigami_portrait_path(shikigami_id: String) -> String:
	App.initialize_if_needed()
	return App.asset_repo.get_shikigami_portrait_path(shikigami_id)

func get_enemy_sprite_path(enemy_id: String) -> String:
	App.initialize_if_needed()
	return App.asset_repo.get_enemy_sprite_path(enemy_id)

func get_tile_sprite_path(tile_id: String) -> String:
	App.initialize_if_needed()
	return App.asset_repo.get_tile_sprite_path(tile_id)

func get_tile_sprite(tile_id: String) -> Texture2D:
	App.initialize_if_needed()
	return App.asset_repo.get_tile_sprite(tile_id)

func get_shikigami_sprite(shikigami_id: String) -> Texture2D:
	App.initialize_if_needed()
	return App.asset_repo.get_shikigami_sprite(shikigami_id)

func get_shikigami_portrait(shikigami_id: String) -> Texture2D:
	App.initialize_if_needed()
	return App.asset_repo.get_shikigami_portrait(shikigami_id)

func get_enemy_sprite(enemy_id: String) -> Texture2D:
	App.initialize_if_needed()
	return App.asset_repo.get_enemy_sprite(enemy_id)

func get_enemy_sprite_for(enemy_type_id: String, is_boss: bool, is_flying: bool) -> Texture2D:
	App.initialize_if_needed()
	return App.asset_repo.get_enemy_sprite_for(enemy_type_id, is_boss, is_flying)

func get_ui_texture(asset_name: String) -> Texture2D:
	App.initialize_if_needed()
	return App.asset_repo.get_ui_texture(asset_name)

func get_menu_bg() -> Texture2D:
	App.initialize_if_needed()
	return App.asset_repo.get_menu_bg()

func get_panel_frame() -> Texture2D:
	App.initialize_if_needed()
	return App.asset_repo.get_panel_frame()

func get_title_crest() -> Texture2D:
	App.initialize_if_needed()
	return App.asset_repo.get_title_crest()

func has_custom_shikigami_sprite(shikigami_id: String) -> bool:
	App.initialize_if_needed()
	return App.asset_repo.has_custom_shikigami_sprite(shikigami_id)

func get_washi_texture() -> Texture2D:
	App.initialize_if_needed()
	return App.asset_repo.get_washi_texture()

func get_custom_font() -> Font:
	App.initialize_if_needed()
	return App.asset_repo.get_custom_font()

func get_pipeline_spec() -> Dictionary:
	App.initialize_if_needed()
	return App.asset_repo.get_pipeline_spec()

func clear_cache() -> void:
	App.initialize_if_needed()
	App.asset_repo.clear_cache()

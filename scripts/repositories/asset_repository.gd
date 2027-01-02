class_name AssetRepository
extends RefCounted

# Texture & font loading cache backed by AppConfig paths.

var _texture_cache: Dictionary = {}  # path -> Texture2D or null
var _washi_texture: Texture2D
var _body_font: Font
var _display_font: Font

func initialize_if_needed() -> void:
	if _washi_texture == null:
		_washi_texture = _load_or_generate_washi_texture()
	if _body_font == null:
		_body_font = _build_body_font()
	if _display_font == null:
		_display_font = _build_display_font()

func get_shikigami_sprite_path(shikigami_id: String) -> String:
	return "%s%s.png" % [AppConfig.SHIKIGAMI_SPRITE_DIR, shikigami_id]

func get_shikigami_portrait_path(shikigami_id: String) -> String:
	return "%s%s.png" % [AppConfig.PORTRAIT_DIR, shikigami_id]

func get_enemy_sprite_path(enemy_id: String) -> String:
	return "%s%s.png" % [AppConfig.ENEMY_SPRITE_DIR, enemy_id]

func get_tile_sprite_path(tile_id: String) -> String:
	return "%s%s.png" % [AppConfig.TILE_SPRITE_DIR, tile_id]

func get_tile_sprite(tile_id: String) -> Texture2D:
	return _load_optional_texture(get_tile_sprite_path(tile_id))

func get_shikigami_sprite(shikigami_id: String) -> Texture2D:
	return _load_optional_texture(get_shikigami_sprite_path(shikigami_id))

func get_shikigami_portrait(shikigami_id: String) -> Texture2D:
	var portrait := _load_optional_texture(get_shikigami_portrait_path(shikigami_id))
	if portrait != null:
		return portrait
	return get_shikigami_sprite(shikigami_id)

func get_enemy_sprite(enemy_id: String) -> Texture2D:
	var exact := _load_optional_texture(get_enemy_sprite_path(enemy_id))
	if exact != null:
		return exact
	if enemy_id.begins_with("ink_boss"):
		return _load_optional_texture(get_enemy_sprite_path("ink_boss"))
	return null

func get_enemy_sprite_for(enemy_type_id: String, is_boss: bool, is_flying: bool) -> Texture2D:
	var direct := get_enemy_sprite(enemy_type_id)
	if direct != null:
		return direct
	if is_boss:
		return _load_optional_texture(get_enemy_sprite_path("ink_boss"))
	if is_flying:
		return _load_optional_texture(get_enemy_sprite_path("paper_crane_spirit"))
	return _load_optional_texture(get_enemy_sprite_path("ink_wisp"))

func get_ui_texture(asset_name: String) -> Texture2D:
	return _load_optional_texture("%s%s.png" % [AppConfig.UI_ASSET_DIR, asset_name])

func get_menu_bg() -> Texture2D:
	return get_ui_texture("menu_bg")

func get_panel_frame() -> Texture2D:
	return get_ui_texture("panel_frame")

func get_title_crest() -> Texture2D:
	return get_ui_texture("title_crest")

func has_custom_shikigami_sprite(shikigami_id: String) -> bool:
	return get_shikigami_sprite(shikigami_id) != null

func get_washi_texture() -> Texture2D:
	initialize_if_needed()
	return _washi_texture

func get_body_font() -> Font:
	initialize_if_needed()
	return _body_font

func get_display_font() -> Font:
	initialize_if_needed()
	return _display_font if _display_font != null else _body_font

func get_custom_font() -> Font:
	return get_body_font()

func get_pipeline_spec() -> Dictionary:
	return {
		"shikigami_sprite_dir": AppConfig.SHIKIGAMI_SPRITE_DIR,
		"shikigami_sprite_size": Vector2i(128, 128),
		"portrait_dir": AppConfig.PORTRAIT_DIR,
		"portrait_size": Vector2i(256, 256),
		"enemy_sprite_dir": AppConfig.ENEMY_SPRITE_DIR,
		"enemy_sprite_size": Vector2i(96, 96),
		"washi_bg_path": AppConfig.UI_ASSET_DIR + "washi_bg.png",
		"washi_bg_size": Vector2i(512, 512),
		"menu_bg_path": AppConfig.UI_ASSET_DIR + "menu_bg.png",
		"panel_frame_path": AppConfig.UI_ASSET_DIR + "panel_frame.png",
		"title_crest_path": AppConfig.UI_ASSET_DIR + "title_crest.png",
		"palette": {
			"washi_paper": "#F6F0E4",
			"washi_edge": "#E8DEC8",
			"sumi_ink": "#2B2621",
			"vermilion_seal": "#C43B2B",
			"gold_leaf": "#C6932B",
			"indigo_mist": "#2A547D",
			"divine_violet": "#5B3A8C",
		},
	}

func clear_cache() -> void:
	_texture_cache.clear()

func _load_optional_texture(path: String) -> Texture2D:
	if _texture_cache.has(path):
		return _texture_cache[path]
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is Texture2D:
			_texture_cache[path] = res
			return res
	_texture_cache[path] = null
	return null

func _load_font_file(path: String) -> FontFile:
	if ResourceLoader.exists(path):
		var f := load(path)
		if f is FontFile:
			return f
	return null

func _build_body_font() -> Font:
	var primary := _load_font_file(AppConfig.BODY_FONT_PATH)
	if primary == null:
		for p in AppConfig.FONT_CANDIDATES:
			primary = _load_font_file(p)
			if primary != null:
				break
	if primary == null:
		return null
	var dup := primary.duplicate() as FontFile
	var fallbacks: Array[Font] = []
	var kr := _load_font_file(AppConfig.KOREAN_FALLBACK_FONT_PATH)
	if kr != null:
		fallbacks.append(kr)
	dup.fallbacks = fallbacks
	return dup

func _build_display_font() -> Font:
	var brush := _load_font_file(AppConfig.DISPLAY_FONT_PATH)
	if brush == null:
		return _body_font
	var dup := brush.duplicate() as FontFile
	var fallbacks: Array[Font] = []
	if _body_font != null:
		fallbacks.append(_body_font)
	dup.fallbacks = fallbacks
	return dup

func _load_or_generate_washi_texture() -> Texture2D:
	var custom := _load_optional_texture(AppConfig.UI_ASSET_DIR + "washi_bg.png")
	if custom != null:
		return custom

	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var base := Color("#F6F0E4")
	for y in range(sz):
		for x in range(sz):
			var n: float = rng.randf_range(-0.018, 0.016)
			var wave: float = sin(float(x) * 0.14 + float(y) * 0.07) * 0.008
			var c := Color(
				clampf(base.r + n + wave, 0.0, 1.0),
				clampf(base.g + n + wave * 0.8, 0.0, 1.0),
				clampf(base.b + n * 1.1, 0.0, 1.0),
				1.0
			)
			img.set_pixel(x, y, c)
	for _f in range(28):
		var fx := rng.randi_range(0, sz - 1)
		var fy := rng.randi_range(0, sz - 1)
		var flen := rng.randi_range(4, 14)
		var horiz := rng.randf() < 0.65
		var fiber_col := Color(0.84, 0.79, 0.70, 0.55)
		for step in range(flen):
			var px := (fx + (step if horiz else 0)) % sz
			var py := (fy + (0 if horiz else step)) % sz
			var orig := img.get_pixel(px, py)
			img.set_pixel(px, py, orig.lerp(fiber_col, 0.25))

	return ImageTexture.create_from_image(img)

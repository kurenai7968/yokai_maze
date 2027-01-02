class_name TestL10nAndFontsSuite
extends TestSuiteBase

func run() -> void:
	_test_locale_normalization_and_interpolation()
	_test_all_five_locale_json_key_parity()
	_test_five_language_dual_font_glyph_coverage()
	_test_live_hot_switch_and_persistence()

func _test_locale_normalization_and_interpolation() -> void:
	print("[Test] L10nService Locale Normalization & Parameter Interpolation")
	assert_eq(L10nService.normalize_locale("zh_TW"), "zh_TW", "zh_TW maps to zh_TW")
	assert_eq(L10nService.normalize_locale("zh_HK"), "zh_TW", "zh_HK maps to zh_TW")
	assert_eq(L10nService.normalize_locale("zh-Hant-TW"), "zh_TW", "zh-Hant-TW maps to zh_TW")
	assert_eq(L10nService.normalize_locale("zh_CN"), "zh_CN", "zh_CN maps to zh_CN")
	assert_eq(L10nService.normalize_locale("zh_SG"), "zh_CN", "zh_SG maps to zh_CN")
	assert_eq(L10nService.normalize_locale("zh-Hans"), "zh_CN", "zh-Hans maps to zh_CN")
	assert_eq(L10nService.normalize_locale("ja_JP"), "ja", "ja_JP maps to ja")
	assert_eq(L10nService.normalize_locale("ko_KR"), "ko", "ko_KR maps to ko")
	assert_eq(L10nService.normalize_locale("en_US"), "en", "en_US maps to en")
	assert_eq(L10nService.normalize_locale("fr_FR"), "en", "Unsupported locale falls back to en")

	var orig_loc := App.l10n.current_locale
	App.l10n.set_locale("en", false)
	assert_eq(App.l10n.t("hud.wave_standard", {"wave": 3, "max": 20}), "W3/20", "Parameter interpolation works in EN")
	assert_eq(App.l10n.t("shikigami.kitsune.name"), "Kitsune", "EN uses Romanized Yokai name Kitsune")
	assert_eq(App.l10n.t("shikigami.daitengu.name"), "Daitengu", "EN uses Romanized Yokai name Daitengu")
	App.l10n.set_locale("ja", false)
	assert_eq(App.l10n.t("menu.start_game"), "ゲーム開始", "JA returns Japanese menu string")
	App.l10n.set_locale("ko", false)
	assert_eq(App.l10n.t("menu.start_game"), "게임 시작", "KO returns Korean menu string")
	App.l10n.set_locale("zh_CN", false)
	assert_eq(App.l10n.t("menu.start_game"), "开始游戏", "zh_CN returns Simplified Chinese menu string")
	App.l10n.set_locale(orig_loc, false)

func _test_all_five_locale_json_key_parity() -> void:
	print("[Test] 5-Locale JSON Catalog Key Parity (zh_TW / zh_CN / ja / ko / en)")
	var base_cat: Dictionary = App.l10n.get_catalog("zh_TW")
	assert_true(base_cat.size() >= 150, "zh_TW catalog contains full game strings (%d keys)" % base_cat.size())

	for code in L10nService.SUPPORTED_LOCALES:
		var cat: Dictionary = App.l10n.get_catalog(code)
		assert_eq(cat.size(), base_cat.size(), "%s catalog key count matches zh_TW" % code)
		var missing_keys: Array[String] = []
		for k in base_cat.keys():
			if not cat.has(k) or str(cat[k]).is_empty():
				missing_keys.append(str(k))
		assert_eq(missing_keys.size(), 0, "%s has zero missing or empty keys (%s)" % [code, str(missing_keys)])

func _test_five_language_dual_font_glyph_coverage() -> void:
	print("[Test] Wafū Dual-Font Stack 5-Language Glyph Coverage")
	var body_font := App.asset_repo.get_body_font()
	var disp_font := App.asset_repo.get_display_font()
	assert_true(body_font != null, "Body Wafū font (LXGW WenKai TC + Gowun Batang fallback) loaded")
	assert_true(disp_font != null, "Display Wafū brush font (Yuji Syuku + body fallback) loaded")

	var missing_body: Array[String] = []
	var missing_disp: Array[String] = []
	for code in L10nService.SUPPORTED_LOCALES:
		var cat: Dictionary = App.l10n.get_catalog(code)
		for v in cat.values():
			var s := str(v)
			for i in range(s.length()):
				var ch := s[i]
				var cp := ch.unicode_at(0)
				if cp < 0x20:
					continue
				if not body_font.has_char(cp) and not missing_body.has(ch):
					missing_body.append(ch)
				if not disp_font.has_char(cp) and not missing_disp.has(ch):
					missing_disp.append(ch)

	assert_eq(missing_body.size(), 0, "Body font + Korean fallback covers 100%% of 5-locale glyphs (missing=%s)" % str(missing_body))
	assert_eq(missing_disp.size(), 0, "Display brush font + fallback covers 100%% of 5-locale glyphs (missing=%s)" % str(missing_disp))

func _test_live_hot_switch_and_persistence() -> void:
	print("[Test] Live Locale Hot-Switch & MetaProfile.locale Persistence")
	var orig_prof_path := App.save_repo.profile_path
	var orig_snap_path := App.save_repo.snapshot_path
	var orig_loc := App.l10n.current_locale
	App.save_repo.profile_path = "user://unit_test_l10n_profile.json"
	App.save_repo.snapshot_path = "user://unit_test_l10n_snapshot.json"
	App.meta_service.load_or_create_profile()

	var menu_packed := load(AppConfig.MAIN_MENU_SCENE_PATH) as PackedScene
	var menu_inst: Node = menu_packed.instantiate()
	host_node.add_child(menu_inst)

	App.l10n.set_locale("zh_TW", false)
	var signal_received: Array[String] = []
	var cb := func(code: String): signal_received.append(code)
	App.l10n.locale_changed.connect(cb)

	App.meta_service.set_locale("en")
	assert_eq(App.l10n.current_locale, "en", "MetaProgressionService switches active locale to en")
	assert_true(signal_received.has("en"), "locale_changed signal emitted for en")
	assert_eq(App.save_repo.current_profile.locale, "en", "MetaProfile stores selected locale en")

	var reloaded := App.save_repo.load_profile()
	assert_eq(reloaded.locale, "en", "Saved MetaProfile persists locale across reloads")

	App.meta_service.set_locale("ja")
	assert_eq(Enums.tier_name(Enums.Tier.VERMILION), "朱印", "Enums.tier_name updates dynamically for ja")
	App.meta_service.set_locale("en")
	assert_eq(Enums.tier_name(Enums.Tier.VERMILION), "Vermilion", "Enums.tier_name updates dynamically for en")

	App.l10n.locale_changed.disconnect(cb)
	menu_inst.queue_free()
	App.l10n.set_locale(orig_loc, false)
	App.save_repo.clear_run_snapshot()
	if FileAccess.file_exists(App.save_repo.profile_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(App.save_repo.profile_path))
	App.save_repo.profile_path = orig_prof_path
	App.save_repo.snapshot_path = orig_snap_path

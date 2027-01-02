class_name TestUiAndModalsSuite
extends TestSuiteBase

func run() -> void:
	_test_audio_art_and_ui_scenes()
	_test_mobile_ui_ux_and_modals()

func _test_audio_art_and_ui_scenes() -> void:
	print("[Test] AudioService, AssetRepository, SumiTheme & Scenes")
	for sfx_id in ["tap", "place", "keep", "merge", "synthesize", "reroll", "wave_start", "boss_incoming", "victory", "defeat"]:
		assert_true(App.audio.is_sound_loaded(sfx_id), "SFX clip '%s' synthesized" % sfx_id)
	assert_true(App.audio.is_bgm_loaded(), "Pentatonic Koto BGM loop synthesized")

	assert_true(App.asset_repo.get_washi_texture() != null, "Washi paper texture loaded")
	assert_true(App.asset_repo.get_menu_bg() != null, "Main menu Sumi-e backdrop loaded")
	assert_true(App.asset_repo.get_panel_frame() != null, "9-slice Sumi-e panel frame loaded")
	assert_true(App.asset_repo.get_title_crest() != null, "Title Torii crest emblem loaded")
	var cjk_font := App.asset_repo.get_custom_font()
	assert_true(cjk_font != null, "Embedded Traditional Chinese NotoSerifTC font loaded")
	if cjk_font != null:
		assert_true(cjk_font.has_char("百".unicode_at(0)), "Font contains Traditional Chinese glyph '百'")
		assert_true(cjk_font.has_char("狐".unicode_at(0)), "Font contains Traditional Chinese glyph '狐'")
		assert_true(cjk_font.has_char("結".unicode_at(0)), "Font contains Traditional Chinese glyph '結'")
	for sid in App.data_repo.shikigami_by_id.keys():
		assert_true(App.asset_repo.has_custom_shikigami_sprite(sid), "Shikigami/Great Yokai sprite loaded: %s" % sid)
		assert_true(App.asset_repo.get_shikigami_portrait(sid) != null, "Shikigami/Great Yokai portrait loaded: %s" % sid)
	assert_true(App.asset_repo.get_enemy_sprite_for("ink_wisp", false, false) != null, "Ground enemy sprite ink_wisp loaded")
	assert_true(App.asset_repo.get_enemy_sprite_for("paper_crane_spirit", false, true) != null, "Flying enemy sprite paper_crane_spirit loaded")
	assert_true(App.asset_repo.get_enemy_sprite_for("ink_boss_20", true, false) != null, "Boss enemy sprite resolves to ink_boss")
	assert_true(App.asset_repo.get_enemy_sprite_for("endless_25", true, false) != null, "Endless boss resolves to ink_boss")
	for tid in ["torii", "shrine", "stone_lantern", "boulder"]:
		assert_true(App.asset_repo.get_tile_sprite(tid) != null, "Sumi-e tile sprite loaded: %s" % tid)
	for icon_name in ["app_icon.png", "android_adaptive_fg.png", "android_adaptive_bg.png", "boot_splash.png"]:
		assert_true(ResourceLoader.exists("res://assets/icons/" + icon_name), "Mobile icon/splash exists: %s" % icon_name)

	var insets := SafeAreaHelper.compute_insets(Rect2i(118, 0, 2296, 1110), Vector2i(2532, 1170), Vector2(1280, 720))
	assert_true(float(insets["left"]) > 50.0 and float(insets["right"]) > 50.0, "SafeAreaHelper computes horizontal notch insets")
	assert_true(float(insets["bottom"]) > 30.0, "SafeAreaHelper computes bottom home-bar inset")
	var zero_insets := SafeAreaHelper.compute_insets(Rect2i(0, 0, 1280, 720), Vector2i(1280, 720), Vector2(1280, 720))
	assert_eq(float(zero_insets["left"]), 0.0, "SafeAreaHelper returns 0 inset when full screen is safe")
	assert_eq(App.asset_repo.get_shikigami_sprite_path("kitsune"), "res://assets/sprites/shikigami/kitsune.png", "Art pipeline path convention matches")
	var spec := App.asset_repo.get_pipeline_spec()
	assert_true(spec.has("palette"), "Art pipeline spec exposes palette")

	var t := SumiTheme.create_theme()
	assert_true(t != null and t is Theme, "SumiTheme creates valid Theme")

	var battle_packed := load(AppConfig.BATTLE_SCENE_PATH) as PackedScene
	assert_true(battle_packed != null, "battle_scene.tscn loads cleanly")

	var menu_packed := load(AppConfig.MAIN_MENU_SCENE_PATH) as PackedScene
	assert_true(menu_packed != null, "main_menu.tscn loads cleanly")

	var orig_prof_path := App.save_repo.profile_path
	var orig_snap_path := App.save_repo.snapshot_path
	App.save_repo.profile_path = "user://unit_test_scene_profile.json"
	App.save_repo.snapshot_path = "user://unit_test_scene_snapshot.json"

	var menu_inst: Node = menu_packed.instantiate()
	host_node.add_child(menu_inst)
	assert_true(menu_inst != null, "MainMenu instantiates cleanly")
	menu_inst.queue_free()

	var battle_inst: Node = battle_packed.instantiate()
	host_node.add_child(battle_inst)
	assert_true(battle_inst != null, "BattleScene instantiates cleanly")
	var bv := battle_inst.get_node("BoardView") as BoardView
	bv.zoom_in()
	assert_true(bv.zoom_level > 1.0, "BoardView zoom_in increases zoom_level")
	bv.reset_view()
	assert_eq(bv.zoom_level, 1.0, "BoardView reset_view restores 1.0x zoom")
	battle_inst.queue_free()

	var mvp_rc := new_scope()
	mvp_rc.build_pick.start_new_run(App.data_repo.get_map("shrine_courtyard"), MetaProfile.create_default(App.data_repo.get_default_unlocked_recipe_ids()), 12)
	var mt1 := TowerInstance.create(1, "kitsune", Enums.Tier.PAPER, Vector2i(2, 2), false)
	mt1.total_damage_dealt = 120.0
	var mt2 := TowerInstance.create(2, "kyubi", Enums.Tier.DIVINE, Vector2i(3, 2), false)
	mt2.total_damage_dealt = 980.0
	mvp_rc.state.towers = [mt1, mt2]
	var mvps := mvp_rc.state.get_mvp_towers(4)
	assert_eq(mvps[0].instance_id, 2, "get_mvp_towers ranks highest damage tower first")

	App.save_repo.clear_run_snapshot()
	if FileAccess.file_exists(App.save_repo.profile_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(App.save_repo.profile_path))
	App.save_repo.profile_path = orig_prof_path
	App.save_repo.snapshot_path = orig_snap_path

func _test_mobile_ui_ux_and_modals() -> void:
	print("[Test] ModalBase, Lobby Pages, Overlay Cards, Recipe Panel & Modal Pause")
	var orig_prof_path := App.save_repo.profile_path
	var orig_snap_path := App.save_repo.snapshot_path
	App.save_repo.profile_path = "user://unit_test_uiux_profile.json"
	App.save_repo.snapshot_path = "user://unit_test_uiux_snapshot.json"
	App.meta_service.load_or_create_profile()

	var menu_packed := load(AppConfig.MAIN_MENU_SCENE_PATH) as PackedScene
	var menu_inst: Node = menu_packed.instantiate()
	host_node.add_child(menu_inst)
	assert_true(menu_inst.get("_lobby_page") != null, "MainMenu builds lobby page")
	assert_true(bool(menu_inst.get("_lobby_page").visible), "MainMenu starts on lobby page")
	assert_true(menu_inst.get("_mode_page") != null, "MainMenu builds mode-select page")
	assert_true(not bool(menu_inst.get("_mode_page").visible), "Mode-select page starts hidden")
	menu_inst.call("_on_start_pressed")
	assert_true(bool(menu_inst.get("_on_mode_page")), "開始遊戲 switches to mode-select page")
	assert_true(bool(menu_inst.get("_mode_page").visible), "Mode-select page becomes visible")
	assert_true(not bool(menu_inst.get("_lobby_page").visible), "Lobby page hides on mode select")
	menu_inst.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_true(not bool(menu_inst.get("_on_mode_page")), "Back request returns from mode-select to lobby")
	assert_true(bool(menu_inst.get("_lobby_page").visible), "Lobby page restores after back")
	var menu_settings: ModalBase = menu_inst.get("_settings_modal")
	assert_true(menu_settings != null and menu_settings is SettingsModal, "MainMenu builds SettingsModal")
	menu_inst.call("_open_settings_modal")
	assert_true(menu_settings.visible, "MainMenu Settings button opens SettingsModal")
	menu_inst.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_true(not menu_settings.visible, "Back request closes MainMenu SettingsModal")

	# Main Menu progression red-dot badges
	var shrine_dot: PanelContainer = menu_inst.get("_shrine_dot")
	var codex_dot: PanelContainer = menu_inst.get("_codex_dot")
	assert_true(shrine_dot != null and codex_dot != null, "MainMenu creates Shrine & Codex red-dot badges")
	var orig_mag: int = App.save_repo.current_profile.magatama
	App.save_repo.current_profile.magatama = 200
	menu_inst.call("_refresh_ui")
	assert_true(shrine_dot.visible, "Shrine red dot shows when upgrades are affordable")
	assert_true(codex_dot.visible, "Codex red dot shows when locked recipe is affordable")
	App.save_repo.current_profile.magatama = 0
	menu_inst.call("_refresh_ui")
	assert_true(not shrine_dot.visible, "Shrine red dot hides when Magatama is 0")
	assert_true(not codex_dot.visible, "Codex red dot hides when Magatama is 0")
	App.save_repo.current_profile.magatama = orig_mag

	var shrine := MetaShrineOverlay.new()
	host_node.add_child(shrine)
	assert_true(shrine is ModalBase, "MetaShrineOverlay extends ModalBase")
	shrine.open(null)
	assert_true(shrine.visible, "MetaShrineOverlay opens with null profile fallback")
	assert_true(shrine.get("_card").custom_minimum_size.x > 200.0, "Shrine card width stays above collapse threshold")
	assert_true(shrine.get("_card").custom_minimum_size.y > 200.0, "Shrine card height stays above collapse threshold")
	assert_true(shrine.get("_content").get_child_count() > 0, "Shrine overlay rebuilds content with fallback profile")
	shrine.close_overlay()
	assert_eq(shrine.get("_card").modulate.a, 1.0, "Closing shrine overlay restores card opacity")

	var codex := CodexOverlay.new()
	host_node.add_child(codex)
	assert_true(codex is ModalBase, "CodexOverlay extends ModalBase")
	codex.open(null, null)
	assert_true(codex.visible, "CodexOverlay opens with null profile fallback")
	assert_eq(int(codex.get("_tabs").current_tab), 0, "Codex overlay starts on a valid tab")
	assert_true(codex.get("_recipe_list").get_child_count() > 0, "Codex recipe tab rebuilds rows")
	assert_true(codex.get("_card").custom_minimum_size.x > 200.0, "Codex card width stays above collapse threshold")
	codex.close_overlay()

	shrine.queue_free()
	codex.queue_free()
	menu_inst.queue_free()

	var battle_packed := load(AppConfig.BATTLE_SCENE_PATH) as PackedScene
	var battle_inst: Node = battle_packed.instantiate()
	host_node.add_child(battle_inst)
	var hud := battle_inst.get_node("MinimalHUD") as MinimalHUD
	assert_true(hud != null, "Battle HUD instantiates")
	for ov_pair in [
		["CodexOverlay", hud.codex_overlay],
		["MetaShrineOverlay", hud.meta_overlay],
		["ResultOverlay", hud.result_overlay],
		["BattleSettingsModal", hud.get("_settings_modal")],
	]:
		var ov_name: String = ov_pair[0]
		var ov_ctrl: Control = ov_pair[1]
		assert_true(ov_ctrl != null, "%s exists" % ov_name)
		assert_true(ov_ctrl is ModalBase, "%s extends ModalBase" % ov_name)
		assert_eq(ov_ctrl.anchor_right, 1.0, "%s anchor_right is 1.0" % ov_name)
		assert_eq(ov_ctrl.anchor_bottom, 1.0, "%s anchor_bottom is 1.0" % ov_name)
		assert_eq(ov_ctrl.offset_right, 0.0, "%s offset_right is 0.0 (not collapsed)" % ov_name)
		assert_eq(ov_ctrl.offset_bottom, 0.0, "%s offset_bottom is 0.0 (not collapsed)" % ov_name)
		assert_eq(ov_ctrl.mouse_filter, Control.MOUSE_FILTER_STOP, "%s blocks background clicks" % ov_name)
	assert_true(hud.get("_recipe_panel") != null, "Battle HUD builds persistent recipe panel")
	assert_true(bool(hud.get("_recipe_panel").visible), "Recipe panel stays visible in battle")
	assert_true(hud.get("btn_recipe_drawer") == null, "Collapsible recipe drawer button is removed")
	assert_true(hud.get("_box_recipes").get_child_count() > 0, "Recipe panel lists unlocked recipes")
	assert_eq(MinimalHUD.RECIPE_PANEL_WIDTH, UiConfig.RECIPE_PANEL_WIDTH, "Recipe panel width matches UiConfig")

	# Icon-based RecipePanel & collapsible toggle (without altering board camera margins)
	var rec_panel: RecipePanel = hud.get("_recipe_panel")
	var bv_ref := battle_inst.get_node("BoardView") as BoardView
	var orig_right_margin: float = bv_ref.camera._hud_margin_right
	var found_portrait_tex := false
	for card_node in rec_panel.box_recipes.get_children():
		for child in card_node.find_children("*", "TextureRect", true, false):
			if (child as TextureRect).texture != null:
				found_portrait_tex = true
				break
		if found_portrait_tex:
			break
	assert_true(found_portrait_tex, "Icon-based RecipePanel renders Shikigami/Yokai portrait textures")
	assert_true(not rec_panel.is_collapsed, "RecipePanel starts expanded by default")
	rec_panel.set_collapsed(true)
	assert_true(rec_panel.is_collapsed and rec_panel.btn_expand.visible, "RecipePanel collapses cleanly to right-edge tab")
	assert_eq(bv_ref.camera._hud_margin_right, orig_right_margin, "Collapsing RecipePanel does not jump board camera margins")
	rec_panel.set_collapsed(false)
	assert_true(not rec_panel.is_collapsed and not rec_panel.btn_expand.visible, "RecipePanel expands cleanly")

	# TopHudBar SumiIcon buttons, maze path steps & next-wave trait preview
	var top_hud: TopHudBar = hud.get("_top_hud")
	assert_true(top_hud.btn_settings.find_children("*", "SumiIcon", true, false).size() > 0, "TopHudBar menu button uses SumiIcon")
	assert_true(top_hud.btn_codex.find_children("*", "SumiIcon", true, false).size() > 0, "TopHudBar codex button uses SumiIcon")
	assert_true(bool(top_hud.get("_lbl_path_steps").visible), "TopHudBar shows maze path steps in BUILD")
	assert_true(bool(top_hud.get("_wave_trait_chip").visible), "TopHudBar shows next-wave trait chip in BUILD")

	# Floating Toast on log_message
	var rc_toast: BattleScope = battle_inst.get("scope")
	rc_toast.events.emit_signal("log_message", "Toast UX Check")
	assert_true(hud.toast_panel.visible, "Floating toast appears on log_message")
	assert_eq(hud.get("_lbl_toast").text, "Toast UX Check", "Floating toast displays emitted log message")

	# Remove-lantern mode banner & RecipePreviewModal
	assert_true(hud.lantern_banner != null and not hud.lantern_banner.visible, "Remove-lantern banner starts hidden")
	bv_ref.remove_lantern_mode = true
	hud.refresh_ui()
	assert_true(hud.lantern_banner.visible, "Remove-lantern banner appears when remove_lantern_mode is active")
	bv_ref.remove_lantern_mode = false
	hud.refresh_ui()
	assert_true(not hud.lantern_banner.visible, "Remove-lantern banner hides when remove_lantern_mode ends")

	assert_true(hud.recipe_preview_modal != null and hud.recipe_preview_modal is ModalBase, "RecipePreviewModal extends ModalBase")
	rec_panel.emit_signal("preview_requested", "recipe_kyubi")
	assert_true(hud.recipe_preview_modal.visible, "RecipePanel preview_requested opens RecipePreviewModal")
	assert_true(rc_toast.state.is_paused, "Opening RecipePreviewModal pauses battle")
	assert_true(hud.close_top_overlay_if_any(), "close_top_overlay_if_any closes RecipePreviewModal")
	assert_true(not hud.recipe_preview_modal.visible and not rc_toast.state.is_paused, "Closing RecipePreviewModal restores unpaused state")

	var rc: BattleScope = battle_inst.get("scope")
	assert_true(rc != null and not rc.state.is_paused, "Fresh battle starts unpaused")

	# Interactive Wave 1 tutorial pauses countdown and highlights a valid hint cell
	assert_true(hud.tutorial_banner.visible, "Wave 1 tutorial banner is visible for new profile")
	assert_true(rc.state.countdown_suspended, "Active Wave 1 tutorial suspends auto-countdown")
	assert_true(bv_ref.tutorial_hint_cell.x >= 0, "Tutorial highlights a recommended build cell on the board")
	hud.call("_dismiss_tutorial")
	assert_true(not hud.tutorial_banner.visible, "Dismissing tutorial hides banner")
	assert_eq(bv_ref.tutorial_hint_cell, Vector2i(-1, -1), "Dismissing tutorial clears board hint cell")
	assert_true(not rc.state.countdown_suspended, "Dismissing tutorial resumes auto-countdown")

	# Android Back key in battle opens Pause Menu instead of exiting immediately
	battle_inst.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_true(hud.get("_settings_modal").visible, "Back request in battle opens BattleSettingsModal when no modal is open")
	var sm: BattleSettingsModal = hud.get("_settings_modal")
	var btn_ret: Button = sm.get("_btn_menu")
	btn_ret.emit_signal("pressed")
	assert_true(bool(sm.get("_confirm_return_menu")), "1st tap on Return to Menu arms 2-tap confirmation")
	assert_true(sm.visible, "1st tap on Return to Menu keeps modal open")
	battle_inst.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_true(not sm.visible and not bool(sm.get("_confirm_return_menu")), "2nd Back request closes BattleSettingsModal and resets confirmation")

	hud.call("_open_settings_modal")
	assert_true(rc.state.is_paused, "Opening in-game menu pauses the run")
	assert_true(bool(hud.get("_paused_by_modal")), "Menu pause is tracked as modal-initiated")
	hud.call("_open_codex")
	hud.get("_settings_modal").visible = false
	hud.call("_sync_modal_pause")
	assert_true(rc.state.is_paused, "Switching Menu to Codex keeps the run paused")
	hud.codex_overlay.close_overlay()
	assert_true(not rc.state.is_paused, "Closing the last modal restores unpaused state")

	rc.combat.set_paused(true)
	hud.call("_open_settings_modal")
	hud.call("_close_settings_modal")
	assert_true(rc.state.is_paused, "Manual pause is preserved after closing the menu")
	rc.combat.set_paused(false)

	rc.draw.enqueue_forced_draw("kitsune", Enums.Tier.GOLD)
	var placed := rc.build_pick.place_candidate(Vector2i(1, 1))
	assert_true(placed != null, "Placed candidate for undo test")
	assert_true(hud.btn_undo_candidate.visible, "Undo button appears in BUILD after placing a candidate")
	assert_true(rc.build_pick.cancel_candidate(placed.instance_id), "Can cancel placed candidate during BUILD")
	assert_eq(rc.state.get_candidates().size(), 0, "Canceled candidate is removed from board")
	assert_true(rc.pathfinder.can_place_at(Vector2i(1, 1)), "Canceled cell becomes empty again")
	var replaced := rc.build_pick.place_candidate(Vector2i(1, 2))
	assert_true(replaced != null, "Can re-place canceled candidate at new cell")
	assert_eq(replaced.shikigami_id, "kitsune", "Re-placed candidate keeps exact shikigami_id")
	assert_eq(replaced.tier, Enums.Tier.GOLD, "Re-placed candidate keeps exact tier")

	rc.build_pick.place_candidate(Vector2i(1, 3))
	rc.build_pick.place_candidate(Vector2i(1, 4))
	var fourth := rc.build_pick.place_candidate(Vector2i(1, 5))
	assert_eq(rc.state.phase, Enums.RunPhase.PICK, "4th candidate transitions to PICK")
	var fourth_sid := fourth.shikigami_id
	var fourth_tier := fourth.tier
	assert_true(rc.build_pick.cancel_last_candidate(), "Can cancel 4th candidate in PICK")
	assert_eq(rc.state.phase, Enums.RunPhase.BUILD, "Canceling in PICK reverts to BUILD")
	assert_eq(rc.state.get_candidates().size(), 3, "3 candidates remain after canceling 4th")
	var fourth_again := rc.build_pick.place_candidate(Vector2i(2, 5))
	assert_eq(fourth_again.shikigami_id, fourth_sid, "Re-placed 4th keeps exact shikigami_id")
	assert_eq(fourth_again.tier, fourth_tier, "Re-placed 4th keeps exact tier")
	assert_eq(rc.state.phase, Enums.RunPhase.PICK, "Re-placing 4th returns to PICK")

	# PICK recipe synergy badge, merge-row separation & 2-tap board anti-misclick
	var perm_kitsune := TowerInstance.create(9001, "kitsune", Enums.Tier.VERMILION, Vector2i(3, 3), false)
	rc.state.towers.append(perm_kitsune)
	var pick_cands := rc.state.get_candidates()
	pick_cands[0].shikigami_id = "yukionna"
	pick_cands[0].tier = Enums.Tier.PAPER
	pick_cands[1].shikigami_id = "yukionna"
	pick_cands[1].tier = Enums.Tier.PAPER
	hud.refresh_ui()
	var merge_row: HBoxContainer = hud.get("_bottom_dock").get("_pick_merge_row")
	var pick_row: HBoxContainer = hud.get("_bottom_dock").get("_pick_cards_row")
	assert_true(merge_row != null and merge_row.visible and merge_row.get_child_count() >= 1, "Same-round merges render in dedicated upper row to prevent horizontal overflow")
	assert_eq(pick_row.get_child_count(), 4, "Main PICK row keeps strictly 4 candidate cards")
	var has_synergy_badge := false
	for pbtn in pick_row.get_children():
		if pbtn.has_meta("recipe_synergy"):
			has_synergy_badge = true
			break
	assert_true(has_synergy_badge, "BottomDock PICK candidate completing a recipe shows synergy badge")

	# Infuse button shows damage boost percentage on permanent tower inspector
	bv_ref.select_tower(perm_kitsune.instance_id)
	assert_true(hud.btn_insp_infuse.text.contains("+18%"), "Infuse button displays damage boost percentage")
	bv_ref.select_tower(-1)

	# Smart synthesis chooses higher path-coverage tower when no preferred primary is given
	var corner_kitsune := TowerInstance.create(9101, "kitsune", Enums.Tier.VERMILION, Vector2i(18, 10), false)
	var center_yukionna := TowerInstance.create(9102, "yukionna", Enums.Tier.PAPER, Vector2i(9, 5), false)
	var smart_scope := new_scope()
	smart_scope.build_pick.start_new_run(App.data_repo.get_map("shrine_courtyard"), MetaProfile.create_default(App.data_repo.get_default_unlocked_recipe_ids()), 55)
	smart_scope.state.towers = [corner_kitsune, center_yukionna]
	assert_true(smart_scope.economy.synthesize_recipe("recipe_kyubi"), "Smart synthesis succeeds without preferred primary")
	var crafted_kyubi: TowerInstance = smart_scope.state.get_permanent_towers()[0]
	assert_eq(crafted_kyubi.cell, Vector2i(9, 5), "Smart synthesis spawns Great Yokai at the higher path-coverage ingredient position")

	var tap_cell := pick_cands[0].cell
	bv_ref.call("_handle_cell_tap", tap_cell)
	assert_eq(rc.state.phase, Enums.RunPhase.PICK, "1st board tap on PICK candidate previews instead of immediately keeping")
	assert_eq(bv_ref.selected_tower_id, pick_cands[0].instance_id, "1st board tap selects PICK candidate")
	assert_true(hud.btn_insp_keep.visible, "TowerInspectorCard reveals Keep button for selected PICK candidate")
	bv_ref.call("_handle_cell_tap", tap_cell)
	assert_eq(rc.state.phase, Enums.RunPhase.COMBAT, "2nd board tap on same PICK candidate confirms keeping and starts COMBAT")
	assert_true(bool(top_hud.get("_lbl_enemies_left").visible), "TopHudBar shows remaining enemy counter in COMBAT")
	assert_true(not bool(top_hud.get("_wave_trait_chip").visible), "TopHudBar hides next-wave trait chip in COMBAT")

	battle_inst.queue_free()
	App.save_repo.clear_run_snapshot()
	if FileAccess.file_exists(App.save_repo.profile_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(App.save_repo.profile_path))
	App.save_repo.profile_path = orig_prof_path
	App.save_repo.snapshot_path = orig_snap_path

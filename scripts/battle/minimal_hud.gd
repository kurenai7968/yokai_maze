class_name MinimalHUD
extends Control

signal request_new_run
signal request_continue_endless
signal meta_profile_changed

var controller: RunController
var board_view: BoardView

# Top status bar
var lbl_status: Label
var btn_speed: Button
var btn_meta: Button
var btn_debug: Button
var lbl_air_warning: Label

# Right sidebar dynamic containers
var lbl_phase_hint: Label
var btn_confirm_place: Button
var btn_upgrade_summon: Button
var btn_remove_lantern: Button
var btn_reroll: Button
var box_candidates: VBoxContainer
var box_merges: VBoxContainer
var box_recipes: VBoxContainer
var lbl_log: RichTextLabel
var btn_endless: Button
var btn_restart: Button

# Debug panel & Meta Shrine dialog
var debug_panel: PanelContainer
var debug_opt_shikigami: OptionButton
var debug_opt_tier: OptionButton
var meta_dialog: Window
var meta_content: VBoxContainer

func _ready() -> void:
	_build_ui()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		if debug_panel != null:
			debug_panel.visible = not debug_panel.visible

func bind(p_controller: RunController, p_board_view: BoardView) -> void:
	controller = p_controller
	board_view = p_board_view
	controller.state_changed.connect(refresh_ui)
	controller.log_message.connect(_append_log)
	board_view.pending_cell_changed.connect(_on_pending_cell_changed)
	board_view.candidate_clicked.connect(_on_board_candidate_clicked)
	refresh_ui()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Top bar
	var top_bar := PanelContainer.new()
	top_bar.anchor_right = 1.0
	top_bar.offset_bottom = 44.0
	add_child(top_bar)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 12)
	top_bar.add_child(top_hbox)

	lbl_status = Label.new()
	lbl_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hbox.add_child(lbl_status)

	btn_speed = Button.new()
	btn_speed.text = "倍速 1x"
	btn_speed.pressed.connect(func():
		if controller != null:
			controller.cycle_battle_speed()
	)
	top_hbox.add_child(btn_speed)

	btn_meta = Button.new()
	btn_meta.text = "神龕養成"
	btn_meta.pressed.connect(_open_meta_dialog)
	top_hbox.add_child(btn_meta)

	btn_debug = Button.new()
	btn_debug.text = "Debug"
	btn_debug.pressed.connect(func():
		debug_panel.visible = not debug_panel.visible
	)
	top_hbox.add_child(btn_debug)

	# Air-wave warning banner (top-left under top bar)
	lbl_air_warning = Label.new()
	lbl_air_warning.position = Vector2(16, 48)
	lbl_air_warning.add_theme_color_override("font_color", Color("#1D4E89"))
	lbl_air_warning.visible = false
	add_child(lbl_air_warning)

	# Right sidebar (width 340px)
	var sidebar := PanelContainer.new()
	sidebar.anchor_left = 1.0
	sidebar.anchor_right = 1.0
	sidebar.anchor_bottom = 1.0
	sidebar.offset_left = -340.0
	sidebar.offset_top = 46.0
	add_child(sidebar)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sidebar.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(vbox)

	lbl_phase_hint = Label.new()
	lbl_phase_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(lbl_phase_hint)

	btn_confirm_place = Button.new()
	btn_confirm_place.text = "確認落子"
	btn_confirm_place.visible = false
	btn_confirm_place.pressed.connect(func():
		if board_view != null:
			board_view.confirm_pending_placement()
	)
	vbox.add_child(btn_confirm_place)

	var econ_row := HBoxContainer.new()
	vbox.add_child(econ_row)

	btn_upgrade_summon = Button.new()
	btn_upgrade_summon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_upgrade_summon.pressed.connect(func():
		if controller != null:
			controller.upgrade_summon_array()
	)
	econ_row.add_child(btn_upgrade_summon)

	btn_remove_lantern = Button.new()
	btn_remove_lantern.text = "拆石燈(15)"
	btn_remove_lantern.pressed.connect(func():
		if board_view != null and controller != null and controller.phase != Enums.RunPhase.COMBAT:
			board_view.remove_lantern_mode = not board_view.remove_lantern_mode
			board_view.queue_redraw()
			refresh_ui()
	)
	econ_row.add_child(btn_remove_lantern)

	btn_reroll = Button.new()
	btn_reroll.text = "改命重抽"
	btn_reroll.visible = false
	btn_reroll.pressed.connect(func():
		if controller != null:
			controller.reroll_candidates()
	)
	vbox.add_child(btn_reroll)

	box_candidates = VBoxContainer.new()
	vbox.add_child(box_candidates)

	box_merges = VBoxContainer.new()
	vbox.add_child(box_merges)

	var sep := HSeparator.new()
	vbox.add_child(sep)

	var lbl_rec_title := Label.new()
	lbl_rec_title.text = "【結印合成（戰鬥中亦可施展）】"
	vbox.add_child(lbl_rec_title)

	box_recipes = VBoxContainer.new()
	vbox.add_child(box_recipes)

	btn_endless = Button.new()
	btn_endless.text = "進入無盡模式 (Wave 21+)"
	btn_endless.visible = false
	btn_endless.pressed.connect(func(): emit_signal("request_continue_endless"))
	vbox.add_child(btn_endless)

	btn_restart = Button.new()
	btn_restart.text = "重新開局"
	btn_restart.pressed.connect(func(): emit_signal("request_new_run"))
	vbox.add_child(btn_restart)

	lbl_log = RichTextLabel.new()
	lbl_log.custom_minimum_size = Vector2(0, 140)
	lbl_log.scroll_following = true
	vbox.add_child(lbl_log)

	_build_debug_panel()
	_build_meta_dialog()

func _build_debug_panel() -> void:
	debug_panel = PanelContainer.new()
	debug_panel.position = Vector2(16, 76)
	debug_panel.custom_minimum_size = Vector2(280, 0)
	debug_panel.visible = false
	add_child(debug_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	debug_panel.add_child(v)

	var title := Label.new()
	title.text = "=== Debug 測試面板 ==="
	v.add_child(title)

	var r1 := HBoxContainer.new()
	v.add_child(r1)
	var b_sp := Button.new()
	b_sp.text = "+500 靈力"
	b_sp.pressed.connect(func():
		if controller != null:
			controller.spirit += 500
			controller.emit_signal("state_changed")
	)
	r1.add_child(b_sp)

	var b_mg := Button.new()
	b_mg.text = "+500 勾玉"
	b_mg.pressed.connect(func():
		if controller != null and controller.meta_profile != null:
			controller.meta_profile.magatama += 500
			emit_signal("meta_profile_changed")
			refresh_ui()
	)
	r1.add_child(b_mg)

	var r2 := HBoxContainer.new()
	v.add_child(r2)
	for w_jump in [7, 10, 20]:
		var bw := Button.new()
		bw.text = "跳W%d" % w_jump
		bw.pressed.connect(func():
			if controller != null:
				controller.debug_jump_to_wave(w_jump)
		)
		r2.add_child(bw)

	var r3 := HBoxContainer.new()
	v.add_child(r3)
	debug_opt_shikigami = OptionButton.new()
	for sid in GameDatabase.base_shikigami_ids:
		var sd: ShikigamiData = GameDatabase.shikigami_by_id[sid]
		debug_opt_shikigami.add_item(sd.display_name)
	r3.add_child(debug_opt_shikigami)

	debug_opt_tier = OptionButton.new()
	for t in [Enums.Tier.PAPER, Enums.Tier.VERMILION, Enums.Tier.GOLD, Enums.Tier.DIVINE]:
		debug_opt_tier.add_item(Enums.tier_name(t))
	r3.add_child(debug_opt_tier)

	var b_force := Button.new()
	b_force.text = "指定下次抽卡"
	b_force.pressed.connect(func():
		if controller != null:
			var sid := GameDatabase.base_shikigami_ids[debug_opt_shikigami.selected]
			var tier := debug_opt_tier.selected
			controller.draw_engine.enqueue_forced_draw(sid, tier)
			_append_log("[Debug] 已預約下次抽卡：%s(%s)" % [GameDatabase.shikigami_by_id[sid].display_name, Enums.tier_name(tier)])
	)
	v.add_child(b_force)

	var b_block_test := Button.new()
	b_block_test.text = "測試異常堵路兜底"
	b_block_test.pressed.connect(func():
		if controller != null:
			# Surround spawn cell to force a blocked path, then invoke fallback
			var sp := controller.map_data.spawn_cell
			for offset in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				controller.force_block_cell_for_debug(sp + offset)
			controller.ensure_path_or_break_blockers()
	)
	v.add_child(b_block_test)

func _build_meta_dialog() -> void:
	meta_dialog = Window.new()
	meta_dialog.title = "局外神龕養成（勾玉）"
	meta_dialog.size = Vector2i(620, 520)
	meta_dialog.visible = false
	meta_dialog.close_requested.connect(func(): meta_dialog.visible = false)
	add_child(meta_dialog)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	meta_dialog.add_child(scroll)

	meta_content = VBoxContainer.new()
	meta_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_content.add_theme_constant_override("separation", 6)
	scroll.add_child(meta_content)

func _open_meta_dialog() -> void:
	_rebuild_meta_dialog_content()
	meta_dialog.popup_centered()

func _rebuild_meta_dialog_content() -> void:
	refresh_ui()
	for c in meta_content.get_children():
		c.queue_free()
	if controller == null or controller.meta_profile == null:
		return
	var prof := controller.meta_profile

	var hdr := Label.new()
	hdr.text = "持有勾玉：%d ｜ 改命次數：%d ｜ 御守槽：%d（加成 +%d%%）" % [
		prof.magatama,
		prof.get_max_rerolls(),
		prof.talisman_slot_count,
		int(roundf(prof.get_talisman_bonus_multiplier() * 100.0)),
	]
	meta_content.add_child(hdr)

	# Global upgrades row
	var g_row := HBoxContainer.new()
	meta_content.add_child(g_row)

	var b_rr := Button.new()
	var rr_cost := prof.get_reroll_upgrade_cost()
	b_rr.text = "改命次數+1 (%d玉)" % rr_cost if rr_cost >= 0 else "改命已滿"
	b_rr.disabled = rr_cost < 0 or prof.magatama < rr_cost
	b_rr.pressed.connect(func():
		if prof.upgrade_reroll_count():
			emit_signal("meta_profile_changed")
			_rebuild_meta_dialog_content()
	)
	g_row.add_child(b_rr)

	var b_slot := Button.new()
	var sl_cost := prof.get_talisman_slot_upgrade_cost()
	b_slot.text = "御守槽+1 (%d玉)" % sl_cost if sl_cost >= 0 else "御守槽已滿"
	b_slot.disabled = sl_cost < 0 or prof.magatama < sl_cost
	b_slot.pressed.connect(func():
		if prof.upgrade_talisman_slots():
			emit_signal("meta_profile_changed")
			_rebuild_meta_dialog_content()
	)
	g_row.add_child(b_slot)

	var b_pow := Button.new()
	var pw_cost := prof.get_talisman_power_upgrade_cost()
	b_pow.text = "御守倍率+20%% (%d玉)" % pw_cost if pw_cost >= 0 else "倍率已滿"
	b_pow.disabled = pw_cost < 0 or prof.magatama < pw_cost
	b_pow.pressed.connect(func():
		if prof.upgrade_talisman_power():
			emit_signal("meta_profile_changed")
			_rebuild_meta_dialog_content()
	)
	g_row.add_child(b_pow)

	var b_reset := Button.new()
	b_reset.text = "免費重置權重天賦 (+%d玉)" % prof.weight_talent_spent
	b_reset.disabled = prof.weight_talent_spent <= 0
	b_reset.pressed.connect(func():
		prof.reset_weight_talents()
		emit_signal("meta_profile_changed")
		_rebuild_meta_dialog_content()
	)
	meta_content.add_child(b_reset)

	# Base shikigami: stat upgrade + weight talent + Wish Talisman toggle
	var s_hdr := Label.new()
	s_hdr.text = "--- 基礎式神（強化 / 權重天賦 / 祈願御守）---"
	meta_content.add_child(s_hdr)

	for sid in GameDatabase.base_shikigami_ids:
		var sd: ShikigamiData = GameDatabase.shikigami_by_id[sid]
		var row := HBoxContainer.new()
		meta_content.add_child(row)

		var lbl := Label.new()
		lbl.text = "%s (攻Lv.%d / 權重Lv.%d)" % [
			sd.display_name,
			prof.get_tower_upgrade_level(sid),
			prof.get_weight_talent_level(sid),
		]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)

		var b_atk := Button.new()
		var atk_cost := prof.get_tower_upgrade_cost(sid)
		b_atk.text = "強攻(%d)" % atk_cost if atk_cost >= 0 else "滿"
		b_atk.disabled = atk_cost < 0 or prof.magatama < atk_cost
		b_atk.pressed.connect(func():
			if prof.upgrade_tower(sid):
				emit_signal("meta_profile_changed")
				_rebuild_meta_dialog_content()
		)
		row.add_child(b_atk)

		var b_wt := Button.new()
		var wt_cost := prof.get_weight_talent_cost(sid)
		b_wt.text = "抽率+(%d)" % wt_cost if wt_cost >= 0 else "滿"
		b_wt.disabled = wt_cost < 0 or prof.magatama < wt_cost
		b_wt.pressed.connect(func():
			if prof.upgrade_weight_talent(sid):
				emit_signal("meta_profile_changed")
				_rebuild_meta_dialog_content()
		)
		row.add_child(b_wt)

		var b_tal := Button.new()
		var equipped := prof.equipped_talismans.has(sid)
		b_tal.text = "已戴御守" if equipped else "裝備御守"
		b_tal.pressed.connect(func():
			var next_eq := prof.equipped_talismans.duplicate()
			if equipped:
				next_eq.erase(sid)
			else:
				if next_eq.size() >= prof.talisman_slot_count:
					next_eq.pop_front()
				next_eq.append(sid)
			prof.set_equipped_talismans(next_eq)
			emit_signal("meta_profile_changed")
			_rebuild_meta_dialog_content()
		)
		row.add_child(b_tal)

	# Unlockable Recipes
	var r_hdr := Label.new()
	r_hdr.text = "--- 大妖怪／神明結印解鎖 ---"
	meta_content.add_child(r_hdr)

	for r in GameDatabase.recipes_ordered:
		if r.unlocked_by_default:
			continue
		var row := HBoxContainer.new()
		meta_content.add_child(row)
		var lbl := Label.new()
		lbl.text = "%s：%s" % [r.display_name, r.format_ingredients_text(GameDatabase.shikigami_by_id)]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)

		var b_ul := Button.new()
		if prof.is_recipe_unlocked(r.id):
			b_ul.text = "已解鎖"
			b_ul.disabled = true
		else:
			b_ul.text = "解鎖(%d玉)" % r.unlock_cost_magatama
			b_ul.disabled = prof.magatama < r.unlock_cost_magatama
			b_ul.pressed.connect(func():
				if prof.unlock_recipe(r):
					emit_signal("meta_profile_changed")
					_rebuild_meta_dialog_content()
					refresh_ui()
			)
		row.add_child(b_ul)

func _on_pending_cell_changed(cell: Vector2i, preview_info: Dictionary) -> void:
	if cell.x < 0:
		btn_confirm_place.visible = false
		return
	var valid := bool(preview_info.get("valid", false))
	btn_confirm_place.visible = true
	btn_confirm_place.disabled = not valid
	if valid:
		var d: int = int(preview_info.get("delta_steps", 0))
		var d_txt := "+%d 步" % d if d > 0 else ("%d 步" % d if d < 0 else "步數不變")
		btn_confirm_place.text = "確認落子 %s（路徑 %s）" % [str(cell), d_txt]
	else:
		btn_confirm_place.text = "不可落子：%s" % str(preview_info.get("reason", ""))

func _on_board_candidate_clicked(instance_id: int) -> void:
	if controller != null and controller.phase == Enums.RunPhase.PICK:
		controller.keep_candidate(instance_id)

func _append_log(msg: String) -> void:
	if lbl_log != null:
		lbl_log.append_text(msg + "\n")

func refresh_ui() -> void:
	if controller == null:
		return
	var mag := controller.meta_profile.magatama if controller.meta_profile != null else 0
	var wave_str := "第 %d 波（無盡）" % controller.wave_number if controller.endless_mode else "第 %d/%d 波" % [controller.wave_number, GameDatabase.STANDARD_MAX_WAVE]
	lbl_status.text = "%s ｜ %s ｜ 結界:%d/%d ｜ 靈力:%d ｜ 勾玉:%d ｜ 階段:%s" % [
		controller.map_data.display_name,
		wave_str,
		controller.shrine_hp,
		controller.max_shrine_hp,
		controller.spirit,
		mag,
		Enums.phase_name(controller.phase),
	]
	btn_speed.text = "倍速 %dx" % int(controller.battle_speed)

	# Air-wave forecast banner during BUILD / PICK
	var upcoming := controller.get_upcoming_wave()
	if upcoming != null and upcoming.is_flying and (controller.phase == Enums.RunPhase.BUILD or controller.phase == Enums.RunPhase.PICK):
		lbl_air_warning.text = "【空軍預警】第 %d 波「%s」將無視石燈直線飛越鳥居！" % [upcoming.wave_number, upcoming.enemy_name]
		lbl_air_warning.visible = true
	else:
		lbl_air_warning.visible = false

	# Summon array upgrade (enabled in BUILD, PICK, and COMBAT!)
	var up_cost := GameDatabase.get_summon_upgrade_cost(controller.summon_level)
	if up_cost < 0:
		btn_upgrade_summon.text = "召喚陣 Lv.%d (滿)" % controller.summon_level
		btn_upgrade_summon.disabled = true
	else:
		btn_upgrade_summon.text = "升召喚陣 Lv.%d→%d (%d)" % [controller.summon_level, controller.summon_level + 1, up_cost]
		btn_upgrade_summon.disabled = controller.spirit < up_cost or controller.phase == Enums.RunPhase.VICTORY or controller.phase == Enums.RunPhase.DEFEAT

	# Lantern removal (strictly locked in COMBAT)
	var is_combat := controller.phase == Enums.RunPhase.COMBAT
	btn_remove_lantern.disabled = is_combat or controller.spirit < GameDatabase.LANTERN_REMOVE_COST
	if is_combat:
		btn_remove_lantern.text = "迷宮已鎖定"
	else:
		btn_remove_lantern.text = "取消拆燈" if (board_view != null and board_view.remove_lantern_mode) else "拆石燈(15)"

	# Phase hint & candidate / merge / reroll buttons
	for c in box_candidates.get_children():
		c.queue_free()
	for c in box_merges.get_children():
		c.queue_free()

	var cands := controller.get_candidates()
	btn_reroll.visible = (controller.phase == Enums.RunPhase.PICK)
	btn_reroll.text = "改命重抽（剩餘 %d 次）" % controller.rerolls_remaining
	btn_reroll.disabled = controller.rerolls_remaining <= 0
	btn_endless.visible = (controller.phase == Enums.RunPhase.VICTORY)

	match controller.phase:
		Enums.RunPhase.BUILD:
			lbl_phase_hint.text = "佈陣中（%d/4）：點擊空格預覽迷宮步數，再點一次確認落子。" % cands.size()
		Enums.RunPhase.PICK:
			lbl_phase_hint.text = "請選擇保留 1 隻式神（其餘 3 隻化為封印石燈）："
			for cand in cands:
				var sd: ShikigamiData = GameDatabase.shikigami_by_id[cand.shikigami_id]
				var b := Button.new()
				b.text = "保留 %s（%s）@ %s" % [sd.display_name, Enums.tier_name(cand.tier), str(cand.cell)]
				b.pressed.connect(func(): controller.keep_candidate(cand.instance_id))
				box_candidates.add_child(b)

			var merges := SynthesisEngine.get_same_round_merge_options(cands)
			for m in merges:
				var sd: ShikigamiData = GameDatabase.shikigami_by_id[m["shikigami_id"]]
				var b := Button.new()
				var step_txt := "4同跳2階" if int(m["upgrade_steps"]) == 2 else "2同升1階"
				b.text = "【%s】合為 %s（%s）" % [step_txt, sd.display_name, Enums.tier_name(int(m["to_tier"]))]
				var target_id: int = int(m["matching_ids"][0])
				var steps: int = int(m["upgrade_steps"])
				b.pressed.connect(func(): controller.same_round_merge(target_id, steps))
				box_merges.add_child(b)
		Enums.RunPhase.COMBAT:
			lbl_phase_hint.text = "百鬼夜行中：迷宮已鎖定，仍可臨場結印或升級召喚陣！"
		Enums.RunPhase.VICTORY:
			lbl_phase_hint.text = "結界圓滿！已通關 20 波，可進入無盡模式或重新開局。"
		Enums.RunPhase.DEFEAT:
			lbl_phase_hint.text = "結界破碎！已獲得勾玉，可先到「神龕養成」強化後再開新局。"

	# Recipe highlights (craftable + missing_one)
	for c in box_recipes.get_children():
		c.queue_free()
	var eval := controller.evaluate_current_recipes()
	for entry in eval["craftable"]:
		var r: RecipeData = entry["recipe"]
		var b := Button.new()
		b.text = "★ 立即結印：%s" % r.display_name
		b.add_theme_color_override("font_color", Color("#C43B2B"))
		b.pressed.connect(func(): controller.synthesize_recipe(r.id))
		box_recipes.add_child(b)

	for entry in eval["missing_one"]:
		var r: RecipeData = entry["recipe"]
		var miss: Dictionary = entry["missing_ingredient"]
		var m_sd: ShikigamiData = GameDatabase.shikigami_by_id[miss["shikigami_id"]]
		var lbl := Label.new()
		lbl.text = "○ %s（差：%s・%s）" % [r.display_name, m_sd.display_name, Enums.tier_name(int(miss["tier"]))]
		lbl.add_theme_color_override("font_color", Color("#6B6257"))
		box_recipes.add_child(lbl)

	if eval["craftable"].is_empty() and eval["missing_one"].is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "（尚無可結印或差一隻的配方）"
		empty_lbl.add_theme_color_override("font_color", Color("#8A8176"))
		box_recipes.add_child(empty_lbl)

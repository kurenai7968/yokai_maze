class_name RunSnapshotService
extends RefCounted

var data_repo: GameDataRepository
var build_pick: BuildPickService

func _init(p_data_repo: GameDataRepository, p_build_pick: BuildPickService) -> void:
	data_repo = p_data_repo
	build_pick = p_build_pick

func to_snapshot(state: RunState) -> Dictionary:
	var lantern_arr: Array[Dictionary] = []
	for c in state.stone_lanterns:
		lantern_arr.append({"x": c.x, "y": c.y})
	var tower_arr: Array[Dictionary] = []
	for t in state.towers:
		if not t.is_candidate:
			tower_arr.append(t.to_dict())
	var snap: Dictionary = {
		"version": 3,
		"map_id": state.map_data.id,
		"map_name": state.map_data.display_name,
		"run_mode": state.run_mode,
		"wave_number": state.wave_number,
		"endless_mode": state.endless_mode,
		"victory_reward_claimed": state.victory_reward_claimed,
		"spirit": state.spirit,
		"shrine_hp": state.shrine_hp,
		"max_shrine_hp": state.max_shrine_hp,
		"summon_level": state.summon_level,
		"rerolls_remaining": state.rerolls_remaining,
		"battle_speed": state.battle_speed,
		"auto_countdown_enabled": state.auto_countdown_enabled,
		"next_instance_id": state.next_instance_id,
		"rng_state": str(build_pick.draw.rng.state),
		"stone_lanterns": lantern_arr,
		"towers": tower_arr,
	}
	if state.map_data.is_random:
		snap["map_data"] = state.map_data.to_dict()
	return snap

func load_from_snapshot(
	data: Dictionary,
	state: RunState,
	pathfinder: GridPathfinder,
	events: BattleEvents,
	profile: MetaProfile
) -> bool:
	if data.is_empty() or not data.has("map_id"):
		return false
	var m: MapData
	if data.has("map_data") and typeof(data["map_data"]) == TYPE_DICTIONARY:
		m = MapData.from_dict(data["map_data"])
	else:
		m = data_repo.get_map(str(data["map_id"]))
	var restored_mode: int = int(data.get("run_mode", Enums.RunMode.STANDARD))
	build_pick.start_new_run(m, profile, 0, restored_mode)

	state.wave_number = maxi(1, int(data.get("wave_number", 1)))
	state.endless_mode = bool(data.get("endless_mode", false))
	state.victory_reward_claimed = bool(data.get("victory_reward_claimed", false))
	state.spirit = int(data.get("spirit", 60))
	state.shrine_hp = int(data.get("shrine_hp", 20))
	state.max_shrine_hp = int(data.get("max_shrine_hp", 20))
	state.summon_level = maxi(1, int(data.get("summon_level", 1)))
	state.rerolls_remaining = maxi(0, int(data.get("rerolls_remaining", 1)))
	state.round_spirit_rerolls_used = 0
	state.battle_speed = float(data.get("battle_speed", 1.0))
	state.auto_countdown_enabled = bool(data.get("auto_countdown_enabled", true))
	state.build_countdown = build_pick.balance.build_countdown_seconds
	state.next_instance_id = maxi(1, int(data.get("next_instance_id", 1)))
	if data.has("rng_state"):
		build_pick.draw.rng.state = int(str(data["rng_state"]))

	state.stone_lanterns.clear()
	for ld in data.get("stone_lanterns", []):
		var c := Vector2i(int(ld["x"]), int(ld["y"]))
		if state.map_data.is_in_bounds(c):
			_add_stone_lantern(state, pathfinder, c)

	state.towers.clear()
	for td in data.get("towers", []):
		var t := TowerInstance.from_dict(td)
		t.is_candidate = false
		state.towers.append(t)
		pathfinder.set_cell_type(t.cell, Enums.CellType.TOWER)
		state.next_instance_id = maxi(state.next_instance_id, t.instance_id + 1)

	state.phase = Enums.RunPhase.BUILD
	build_pick.ensure_path_or_break_blockers()
	var resume_msg := App.l10n.t("log.snapshot_loaded", {"wave": state.wave_number}) if (App != null and App.l10n != null) else "已讀取續玩存檔：第 %d 波" % state.wave_number
	events.emit_signal("log_message", resume_msg)
	events.emit_signal("state_changed")
	return true

func _add_stone_lantern(state: RunState, pathfinder: GridPathfinder, cell: Vector2i) -> void:
	if not state.stone_lanterns.has(cell):
		state.stone_lanterns.append(cell)
	pathfinder.set_cell_type(cell, Enums.CellType.STONE_LANTERN)

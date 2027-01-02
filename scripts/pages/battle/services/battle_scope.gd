class_name BattleScope
extends RefCounted

var state: RunState
var events: BattleEvents
var pathfinder: GridPathfinder
var draw: DrawService
var synthesis: SynthesisService
var combat: CombatService
var build_pick: BuildPickService
var economy: EconomyService
var snapshot: RunSnapshotService
var data_repo: GameDataRepository
var balance: BalanceConfig

func _init(p_data_repo: GameDataRepository = null, p_balance: BalanceConfig = null) -> void:
	if App != null:
		App.initialize_if_needed()
	data_repo = p_data_repo if p_data_repo != null else (App.data_repo if App != null else null)
	balance = p_balance if p_balance != null else (App.balance if App != null else null)

	state = RunState.new()
	events = BattleEvents.new()
	pathfinder = GridPathfinder.new()
	draw = DrawService.new(0, data_repo, balance)
	synthesis = SynthesisService.new()
	combat = CombatService.new(state, events, pathfinder, data_repo, balance)
	build_pick = BuildPickService.new(state, events, pathfinder, draw, combat, data_repo, balance)
	economy = EconomyService.new(state, events, pathfinder, synthesis, data_repo, balance)
	snapshot = RunSnapshotService.new(data_repo, build_pick)

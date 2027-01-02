extends Node

# Autoload: App (Single Composition Root / AppProviders)
# Wires Config, Repositories, App-wide Services, and AppRouter in deterministic order.

var balance: BalanceConfig
var data_repo: GameDataRepository
var save_repo: SaveRepository
var asset_repo: AssetRepository

var audio: AudioService
var l10n: L10nService
var router: AppRouter
var meta_service: MetaProgressionService
var map_generator: MapGeneratorService

var _initialized: bool = false

func _ready() -> void:
	initialize_if_needed()

func initialize_if_needed() -> void:
	if _initialized:
		return
	_initialized = true

	balance = BalanceConfig.load_from_json(AppConfig.BALANCE_CONFIG_JSON_PATH)
	data_repo = GameDataRepository.new(balance)
	data_repo.load_all()
	save_repo = SaveRepository.new(data_repo)
	asset_repo = AssetRepository.new()
	asset_repo.initialize_if_needed()

	audio = AudioService.new()
	audio.name = "AudioService"
	add_child(audio)

	l10n = L10nService.new()
	router = AppRouter.new(get_tree())
	meta_service = MetaProgressionService.new(data_repo, save_repo, balance, audio, l10n)
	map_generator = MapGeneratorService.new(balance)
	meta_service.load_or_create_profile()

func create_battle_scope() -> BattleScope:
	initialize_if_needed()
	return BattleScope.new(data_repo, balance)

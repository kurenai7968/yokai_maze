class_name AppConfig
extends RefCounted

# Application-wide static paths & runtime engine parameters.

# Scene routes
const MAIN_MENU_SCENE_PATH: String = "res://scenes/menu/main_menu.tscn"
const BATTLE_SCENE_PATH: String = "res://scenes/battle/battle_scene.tscn"

# Persistent save files (user:// sandbox + Web IndexedDB)
const PROFILE_SAVE_PATH: String = "user://save_profile.json"
const RUN_SNAPSHOT_PATH: String = "user://run_snapshot.json"

# Externalized static data & balance JSON paths
const BALANCE_CONFIG_JSON_PATH: String = "res://data/balance_config.json"
const MAPS_JSON_PATH: String = "res://data/maps.json"
const SHIKIGAMI_JSON_PATH: String = "res://data/shikigami.json"
const RECIPES_JSON_PATH: String = "res://data/recipes.json"
const WAVES_JSON_PATH: String = "res://data/waves.json"
const L10N_DIR: String = "res://data/l10n/"

# Art & font asset directories
const SHIKIGAMI_SPRITE_DIR: String = "res://assets/sprites/shikigami/"
const ENEMY_SPRITE_DIR: String = "res://assets/sprites/enemies/"
const TILE_SPRITE_DIR: String = "res://assets/sprites/tiles/"
const PORTRAIT_DIR: String = "res://assets/portraits/"
const UI_ASSET_DIR: String = "res://assets/ui/"
const BODY_FONT_PATH: String = "res://assets/fonts/LXGWWenKaiTC-Subset.ttf"
const KOREAN_FALLBACK_FONT_PATH: String = "res://assets/fonts/GowunBatang-Subset.ttf"
const DISPLAY_FONT_PATH: String = "res://assets/fonts/YujiSyuku-Subset.ttf"
const FONT_CANDIDATES: Array[String] = [
	"res://assets/fonts/LXGWWenKaiTC-Subset.ttf",
	"res://assets/fonts/NotoSerifTC-Regular.ttf",
	"res://assets/fonts/NotoSansTC-Regular.ttf",
]

# Audio synthesis & playback pool parameters
const AUDIO_SAMPLE_RATE: int = 22050
const AUDIO_POOL_SIZE: int = 6

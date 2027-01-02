class_name MapGenerator
extends RefCounted

# Static convenience facade delegating to MapGeneratorService (backed by BalanceConfig).

const GRID_SIZE: Vector2i = Vector2i(19, 11)
const MIN_WAYPOINT_MANHATTAN: int = 5
const MIN_OBSTACLE_WAYPOINT_DIST: int = 2
const MIN_BASELINE_PATH_LEN: int = 26
const RANDOM_MAGATAMA_MULTIPLIER: float = 1.25
const MAX_GENERATION_ATTEMPTS: int = 40

static func generate_random_seed() -> int:
	return MapGeneratorService.new().generate_random_seed()

static func generate(p_seed: int = 0) -> MapData:
	return MapGeneratorService.new().generate(p_seed)

static func validate_map(m: MapData) -> bool:
	return MapGeneratorService.new().validate_map(m)

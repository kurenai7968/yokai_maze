class_name Enums
extends RefCounted

enum Tier {
	PAPER = 0,      # 紙符
	VERMILION = 1,  # 朱印
	GOLD = 2,       # 金印
	DIVINE = 3,     # 神格
}

enum CellType {
	EMPTY = 0,
	BLOCKED_FIXED = 1,    # 天然障礙（巨岩／池水，不可建造、不可拆除）
	CHECKPOINT = 2,       # 起點 / 鳥居檢查點 / 神社終點
	STONE_LANTERN = 3,    # 封印石燈（未保留的式神轉化，可花靈力拆除）
	TOWER = 4,            # 已保留或已結印的式神塔
	DRAFT_CANDIDATE = 5,  # 本回合剛放下的 4 隻候選式神
}

enum RunMode {
	STANDARD = 0,  # 一般結界
	RANDOM = 1,    # 隨機結界
	ENDLESS = 2,   # 無盡模式
}

enum RunPhase {
	BUILD = 0,    # 放 4 隻候選式神
	PICK = 1,     # 選留 1 隻 / 同回合直合 / 改命重抽
	COMBAT = 2,   # 戰鬥中（鎖定迷宮，允許臨場結印與升級召喚陣）
	VICTORY = 3,  # 20 波通關（可選擇領獎或進無盡）
	DEFEAT = 4,   # 神社結界破碎
}

enum TargetMode {
	GROUND_ONLY = 0,
	AIR_AND_GROUND = 1,
	AIR_PRIORITY = 2,
}

enum TargetPriority {
	FIRST = 0,       # 最接近終點
	HIGHEST_HP = 1,  # 血量最高
	LOWEST_HP = 2,   # 血量最低
	AIR_FIRST = 3,   # 優先對空
}

static func _t(key: String, fallback: String) -> String:
	if App != null and App.l10n != null:
		return App.l10n.t(key)
	return fallback

static func target_mode_name(mode: int) -> String:
	match mode:
		TargetMode.GROUND_ONLY:
			return _t("enum.target_mode.ground_only", "僅對地")
		TargetMode.AIR_AND_GROUND:
			return _t("enum.target_mode.air_and_ground", "對空對地")
		TargetMode.AIR_PRIORITY:
			return _t("enum.target_mode.air_priority", "對空特化")
		_:
			return _t("common.unknown", "未知")

static func target_priority_name(priority: int) -> String:
	match priority:
		TargetPriority.FIRST:
			return _t("enum.priority.first", "最接近終點")
		TargetPriority.HIGHEST_HP:
			return _t("enum.priority.highest_hp", "血量最高")
		TargetPriority.LOWEST_HP:
			return _t("enum.priority.lowest_hp", "血量最低")
		TargetPriority.AIR_FIRST:
			return _t("enum.priority.air_first", "優先對空")
		_:
			return _t("enum.priority.first", "最接近終點")

static func tier_name(tier: int) -> String:
	match tier:
		Tier.PAPER:
			return _t("enum.tier.paper", "紙符")
		Tier.VERMILION:
			return _t("enum.tier.vermilion", "朱印")
		Tier.GOLD:
			return _t("enum.tier.gold", "金印")
		Tier.DIVINE:
			return _t("enum.tier.divine", "神格")
		_:
			return _t("common.unknown", "未知")

static func tier_color(tier: int) -> Color:
	match tier:
		Tier.PAPER:
			return Color("#6E655A")  # 淡墨灰
		Tier.VERMILION:
			return Color("#C43B2B")  # 朱砂紅
		Tier.GOLD:
			return Color("#C6932B")  # 泥金
		Tier.DIVINE:
			return Color("#5B3A8C")  # 紫墨神格
		_:
			return Color("#3A3A3A")

static func run_mode_name(mode: int) -> String:
	match mode:
		RunMode.STANDARD:
			return _t("enum.mode.standard", "一般結界")
		RunMode.RANDOM:
			return _t("enum.mode.random", "隨機結界")
		RunMode.ENDLESS:
			return _t("enum.mode.endless", "無盡模式")
		_:
			return _t("enum.mode.standard", "一般結界")

static func phase_name(phase: int) -> String:
	match phase:
		RunPhase.BUILD:
			return _t("enum.phase.build", "佈陣召喚")
		RunPhase.PICK:
			return _t("enum.phase.pick", "擇留結印")
		RunPhase.COMBAT:
			return _t("enum.phase.combat", "百鬼夜行")
		RunPhase.VICTORY:
			return _t("enum.phase.victory", "結界圓滿")
		RunPhase.DEFEAT:
			return _t("enum.phase.defeat", "結界破碎")
		_:
			return _t("common.unknown", "未知")

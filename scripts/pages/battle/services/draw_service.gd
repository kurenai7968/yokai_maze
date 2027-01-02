class_name DrawService
extends RefCounted

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
# Optional queue for Debug / deterministic testing: [{"shikigami_id": String, "tier": int}]
var forced_queue: Array[Dictionary] = []
var data_repo: GameDataRepository
var balance: BalanceConfig

func _init(seed_val: int = 0, p_data_repo: GameDataRepository = null, p_balance: BalanceConfig = null) -> void:
	if App != null:
		App.initialize_if_needed()
	data_repo = p_data_repo if p_data_repo != null else (App.data_repo if App != null else null)
	balance = p_balance if p_balance != null else (App.balance if App != null else null)
	if seed_val != 0:
		rng.seed = seed_val
	else:
		rng.randomize()

func reset(seed_val: int = 0) -> void:
	forced_queue.clear()
	if seed_val != 0:
		rng.seed = seed_val
	else:
		rng.randomize()

func set_seed(p_seed: int) -> void:
	rng.seed = p_seed

func enqueue_forced_draw(shikigami_id: String, tier: int) -> void:
	forced_queue.append({
		"shikigami_id": shikigami_id,
		"tier": clampi(tier, Enums.Tier.PAPER, Enums.Tier.DIVINE),
	})

func clear_forced_queue() -> void:
	forced_queue.clear()

func get_effective_weights(base_ids: Array[String], profile: MetaProfile) -> Dictionary:
	var weights: Dictionary = {}
	var talisman_bonus: float = profile.get_talisman_bonus_multiplier() if profile != null else 0.0
	for sid in base_ids:
		var w: float = 100.0
		if profile != null:
			var talent_lv: int = profile.get_weight_talent_level(sid)
			w *= (1.0 + float(talent_lv) * MetaProfile.WEIGHT_TALENT_BONUS_PER_LEVEL)
			if profile.equipped_talismans.has(sid):
				w *= (1.0 + talisman_bonus)
		weights[sid] = w
	return weights

func roll_one(wave_number: int, base_ids: Array[String], profile: MetaProfile) -> Dictionary:
	if not forced_queue.is_empty():
		return forced_queue.pop_front()

	var tier: int = _roll_tier(wave_number)
	var sid: String = _roll_shikigami_id(base_ids, profile)
	return {
		"shikigami_id": sid,
		"tier": tier,
	}

func _roll_tier(wave_number: int) -> int:
	var odds: Array = balance.get_wave_tier_odds(wave_number) if balance != null else [0.85, 0.15, 0.0, 0.0]
	var roll: float = rng.randf()
	var acc: float = 0.0
	for i in range(odds.size()):
		acc += float(odds[i])
		if roll <= acc:
			return i
	return Enums.Tier.PAPER

func _roll_shikigami_id(base_ids: Array[String], profile: MetaProfile) -> String:
	var weights := get_effective_weights(base_ids, profile)
	var total: float = 0.0
	for sid in base_ids:
		total += float(weights[sid])

	var roll: float = rng.randf() * total
	var acc: float = 0.0
	for sid in base_ids:
		acc += float(weights[sid])
		if roll <= acc:
			return sid
	return base_ids[base_ids.size() - 1]

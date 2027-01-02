class_name BattleEvents
extends RefCounted

signal state_changed
signal log_message(msg: String)
signal attack_vfx(from_cell: Vector2, to_pos: Vector2, color: Color)
signal combat_vfx(effect_kind: String, from_pos: Vector2, to_pos: Vector2, color: Color, damage: float)
signal cell_vfx(effect_kind: String, cell: Vector2i, color: Color, label: String)
signal tower_attacked(tower_id: int)
signal boss_incoming(wave_number: int, boss_name: String)
signal emergency_blocks_broken(cells: Array[Vector2i])
signal wave_cleared(wave_number: int)
signal run_finished(victory: bool, magatama_earned: int)
signal sfx_requested(sound_id: String, jitter: float)
signal combat_intensity_changed(in_combat: bool)

func emit_sfx(sound_id: String, jitter: float = 0.0) -> void:
	emit_signal("sfx_requested", sound_id, jitter)

extends Node

# Autoload: SoundManager
# Procedural Japanese pentatonic & traditional-inspired SFX synthesizer.
# Zero external binary audio dependencies; works seamlessly on Mobile & WebGL2.

const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 6

var muted: bool = false
var master_volume_db: float = -6.0

var _streams: Dictionary = {}  # String -> AudioStreamWAV
var _players: Array[AudioStreamPlayer] = []
var _next_player_idx: int = 0
var _initialized: bool = false

func _ready() -> void:
	initialize_if_needed()

func initialize_if_needed() -> void:
	if _initialized:
		return
	_initialized = true

	for _i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.volume_db = master_volume_db
		add_child(p)
		_players.append(p)

	_generate_all_sfx()

func set_muted(value: bool) -> void:
	muted = value

func toggle_mute() -> bool:
	muted = not muted
	return muted

func is_sound_loaded(sound_id: String) -> bool:
	return _streams.has(sound_id)

func play(sound_id: String, pitch_jitter: float = 0.0) -> void:
	if muted:
		return
	if DisplayServer.get_name() == "headless":
		return
	initialize_if_needed()
	if not _streams.has(sound_id) or _players.is_empty():
		return

	var player: AudioStreamPlayer = _players[_next_player_idx]
	_next_player_idx = (_next_player_idx + 1) % _players.size()
	player.stream = _streams[sound_id]
	player.volume_db = master_volume_db
	player.pitch_scale = 1.0 + (randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else 0.0)
	player.play()

func _generate_all_sfx() -> void:
	# Bamboo woodblock preview tick
	_streams["tap"] = _synth_sweep(0.055, 680.0, 440.0, 0.35, 38.0, false)
	# Go-stone / clapper placement snap
	_streams["place"] = _synth_woodblock(0.095, 390.0, 210.0, 0.55)
	# Blocked / invalid low thud
	_streams["invalid"] = _synth_sweep(0.11, 175.0, 105.0, 0.48, 22.0, false)
	# Keep candidate: bright koto pluck pair (D5, A5)
	_streams["keep"] = _synth_notes([587.33, 880.0], 0.055, 0.24, 0.42, true)
	# Same-round merge: ascending Yo-scale arpeggio (D5, E5, A5, D6)
	_streams["merge"] = _synth_notes([587.33, 659.25, 880.0, 1174.66], 0.055, 0.30, 0.46, true)
	# Great Yokai synthesis: temple bell + pentatonic chord
	_streams["synthesize"] = _synth_temple_bell(0.68, 293.66, [587.33, 880.0, 1174.66])
	# Reroll: wind-chime shimmer
	_streams["reroll"] = _synth_notes([783.99, 987.77, 1174.66, 1318.51], 0.04, 0.20, 0.34, true)
	# Wave start: resonant taiko drum
	_streams["wave_start"] = _synth_taiko(0.28, 128.0, 56.0, 0.65)
	# Air wave warning: twin high chime
	_streams["air_warning"] = _synth_notes([659.25, 987.77], 0.11, 0.26, 0.38, false)
	# Upgrade / unlock: ascending chime
	_streams["upgrade"] = _synth_notes([440.0, 587.33, 659.25], 0.06, 0.24, 0.40, true)
	# Remove stone lantern: crumble snap
	_streams["remove"] = _synth_sweep(0.13, 280.0, 120.0, 0.45, 20.0, true)
	# Victory fanfare (Yo pentatonic)
	_streams["victory"] = _synth_notes([587.33, 659.25, 783.99, 880.0, 1174.66], 0.085, 0.42, 0.45, true)
	# Defeat gentle descending cadence
	_streams["defeat"] = _synth_notes([440.0, 392.0, 329.63, 293.66], 0.13, 0.40, 0.42, false)

func _build_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v: int = clampi(int(roundf(samples[i] * 32767.0)), -32768, 32767)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav

func _synth_sweep(duration: float, f0: float, f1: float, amp: float, decay: float, add_noise: bool) -> AudioStreamWAV:
	var count := int(duration * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase: float = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var progress: float = t / maxf(0.001, duration)
		var freq: float = lerpf(f0, f1, progress)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = exp(-decay * t) * minf(1.0, t / 0.004)
		var sig: float = sin(phase) * 0.8 + sin(phase * 2.0) * 0.2
		if add_noise:
			sig = sig * 0.72 + rng.randf_range(-1.0, 1.0) * 0.28
		buf[i] = clampf(sig * env * amp, -1.0, 1.0)
	return _build_wav(buf)

func _synth_woodblock(duration: float, f0: float, f1: float, amp: float) -> AudioStreamWAV:
	var count := int(duration * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var p1: float = 0.0
	var p2: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var freq: float = lerpf(f0, f1, minf(1.0, t / 0.035))
		p1 += TAU * freq / float(SAMPLE_RATE)
		p2 += TAU * (freq * 2.75) / float(SAMPLE_RATE)
		var env: float = exp(-42.0 * t) * minf(1.0, t / 0.002)
		var sig: float = sin(p1) * 0.72 + sin(p2) * 0.28
		buf[i] = clampf(sig * env * amp, -1.0, 1.0)
	return _build_wav(buf)

func _synth_taiko(duration: float, f0: float, f1: float, amp: float) -> AudioStreamWAV:
	var count := int(duration * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase: float = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 108
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var freq: float = f1 + (f0 - f1) * exp(-18.0 * t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = exp(-9.5 * t) * minf(1.0, t / 0.003)
		var slap: float = rng.randf_range(-1.0, 1.0) * exp(-85.0 * t) * 0.35
		var sig: float = sin(phase) * 0.85 + sin(phase * 1.5) * 0.15 + slap
		buf[i] = clampf(sig * env * amp, -1.0, 1.0)
	return _build_wav(buf)

func _synth_notes(freqs: Array, step_sec: float, tail_sec: float, amp: float, plucked: bool) -> AudioStreamWAV:
	var total_sec: float = float(maxi(0, freqs.size() - 1)) * step_sec + tail_sec
	var count := int(total_sec * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for idx in range(freqs.size()):
		var freq: float = float(freqs[idx])
		var start_sample: int = int(float(idx) * step_sec * SAMPLE_RATE)
		var note_len: int = int(tail_sec * SAMPLE_RATE)
		for j in range(note_len):
			var pos: int = start_sample + j
			if pos >= count:
				break
			var t: float = float(j) / float(SAMPLE_RATE)
			var env: float = exp((-10.5 if plucked else -6.5) * t) * minf(1.0, t / 0.005)
			var sig: float = sin(TAU * freq * t) * 0.72
			if plucked:
				sig += sin(TAU * freq * 2.0 * t) * 0.20 * exp(-14.0 * t)
				sig += sin(TAU * freq * 3.0 * t) * 0.08 * exp(-22.0 * t)
			buf[pos] = clampf(buf[pos] + sig * env * amp, -1.0, 1.0)
	return _build_wav(buf)

func _synth_temple_bell(duration: float, base_freq: float, shimmer_freqs: Array) -> AudioStreamWAV:
	var count := int(duration * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var bell_env: float = exp(-4.2 * t) * minf(1.0, t / 0.006)
		var sig: float = (
			sin(TAU * base_freq * t) * 0.50
			+ sin(TAU * base_freq * 2.01 * t) * 0.26 * exp(-5.5 * t)
			+ sin(TAU * base_freq * 2.98 * t) * 0.14 * exp(-8.0 * t)
		) * bell_env
		for k in range(shimmer_freqs.size()):
			var delay: float = 0.04 + float(k) * 0.06
			if t >= delay:
				var st: float = t - delay
				var s_env: float = exp(-7.0 * st) * minf(1.0, st / 0.005)
				sig += sin(TAU * float(shimmer_freqs[k]) * st) * 0.16 * s_env
		buf[i] = clampf(sig * 0.62, -1.0, 1.0)
	return _build_wav(buf)

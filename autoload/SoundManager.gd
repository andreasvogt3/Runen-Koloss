extends Node

## Prozedurales Audio- & SFX-System (AudioStreamWAV-Synthese zur Laufzeit).

const SAMPLE_RATE: int = 22050
const PLAYER_POOL_SIZE: int = 12
const PITCH_MIN: float = 0.90
const PITCH_MAX: float = 1.15

var master_volume: float = 0.85

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player_idx: int = 0
var _magnet_player: AudioStreamPlayer = null
var _magnet_active: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_generate_all_streams()
	_build_player_pool()
	set_master_volume(master_volume)
	_connect_event_bus()


func _build_player_pool() -> void:
	for i: int in range(PLAYER_POOL_SIZE):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)

	_magnet_player = AudioStreamPlayer.new()
	_magnet_player.bus = "Master"
	_magnet_player.volume_db = -9.0
	if _streams.has("magnet_hum"):
		_magnet_player.stream = _streams["magnet_hum"] as AudioStreamWAV
	add_child(_magnet_player)


func _connect_event_bus() -> void:
	EventBus.part_attached.connect(_on_part_attached)
	EventBus.shrapnel_fired.connect(_on_shrapnel_fired)
	EventBus.core_damaged.connect(_on_core_damaged)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.camp_destroyed.connect(_on_camp_destroyed)
	EventBus.earthquake_triggered.connect(_on_earthquake_triggered)
	EventBus.synergy_activated.connect(_on_synergy_activated)
	EventBus.part_burn_state_changed.connect(_on_part_burn_state_changed)
	EventBus.boss_spawned.connect(_on_boss_spawned)
	EventBus.mission_completed.connect(_on_mission_completed)


func set_master_volume(linear: float) -> void:
	master_volume = clampf(linear, 0.0, 1.0)
	var db: float = -80.0 if master_volume <= 0.005 else linear_to_db(master_volume)
	AudioServer.set_bus_volume_db(0, db)


func play_sfx(sfx_name: String, volume_db: float = -3.0, randomize_pitch: bool = true) -> void:
	if not _streams.has(sfx_name) or _players.is_empty():
		return
	var stream: AudioStreamWAV = _streams[sfx_name] as AudioStreamWAV
	if stream == null:
		return
	var p: AudioStreamPlayer = _players[_next_player_idx]
	_next_player_idx = (_next_player_idx + 1) % _players.size()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = randf_range(PITCH_MIN, PITCH_MAX) if randomize_pitch else 1.0
	p.play()


func set_magnet_hum_active(active: bool) -> void:
	if _magnet_player == null:
		return
	if active and not _magnet_active:
		_magnet_active = true
		if not _magnet_player.playing:
			_magnet_player.play()
	elif not active and _magnet_active:
		_magnet_active = false
		if _magnet_player.playing:
			_magnet_player.stop()


func _on_part_attached(_part: Node3D, data: Resource, _sock_idx: int) -> void:
	var pdata: PartData = data as PartData
	if pdata != null and pdata.category == PartData.PartCategory.STONE:
		play_sfx("stone_crash", -5.0)
	elif pdata != null and pdata.category == PartData.PartCategory.WOOD:
		play_sfx("wood_splinter", -6.0)
	else:
		play_sfx("iron_clank", -4.5)


func _on_shrapnel_fired(_origin: Vector3, _part_count: int) -> void:
	play_sfx("shrapnel_blast", -1.5)


func _on_core_damaged(_cur: float, _max: float, _amt: float) -> void:
	play_sfx("hit_impact", -2.5)


func _on_enemy_killed(_enemy: Node3D, _data: Resource, _pos: Vector3) -> void:
	play_sfx("hit_impact", -7.5)


func _on_camp_destroyed(_pos: Vector3) -> void:
	play_sfx("wood_splinter", -2.5)
	play_sfx("stone_crash", -4.0)


func _on_earthquake_triggered(_origin: Vector3, _radius: float, _dmg: float) -> void:
	play_sfx("powder_boom", -1.5)


func _on_synergy_activated(_id: String, _name: String, _desc: String) -> void:
	play_sfx("synergy_fanfare", -2.0, false)


func _on_part_burn_state_changed(_part: Node3D, is_burning: bool) -> void:
	if is_burning:
		play_sfx("fire_crackle", -5.0)


func _on_boss_spawned(_name: String, _title: String, _max_hp: float, _phases: int) -> void:
	play_sfx("boss_horn", -1.0, false)


func _on_mission_completed(_id: int, _title: String, _reward: String) -> void:
	play_sfx("mission_victory", -1.5, false)


func _generate_all_streams() -> void:
	_streams["stone_crash"] = _synth_noise_thump(0.32, 115.0, 42.0, 0.72)
	_streams["wood_splinter"] = _synth_crackle_snap(0.24, 340.0, 0.65)
	_streams["iron_clank"] = _synth_metallic_clank(0.28, 520.0, 810.0)
	_streams["magnet_hum"] = _synth_magnet_loop(0.60, 110.0, 165.0)
	_streams["shrapnel_blast"] = _synth_shrapnel_boom(0.45)
	_streams["hit_impact"] = _synth_noise_thump(0.14, 180.0, 58.0, 0.45)
	_streams["fire_crackle"] = _synth_crackle_snap(0.35, 920.0, 0.85)
	_streams["powder_boom"] = _synth_shrapnel_boom(0.58)
	_streams["boss_horn"] = _synth_war_horn(0.95, 98.0)
	_streams["synergy_fanfare"] = _synth_fanfare([330.0, 440.0, 554.37, 659.25], 0.55)
	_streams["mission_victory"] = _synth_fanfare([293.66, 369.99, 440.0, 587.33], 0.78)
	_streams["ui_click"] = _synth_metallic_clank(0.07, 680.0, 1020.0)


func _make_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED
	if loop:
		wav.loop_begin = 0
		wav.loop_end = samples.size()

	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i: int in range(samples.size()):
		var v: int = clampi(int(round(samples[i] * 32767.0)), -32768, 32767)
		bytes.encode_s16(i * 2, v)
	wav.data = bytes
	return wav


func _synth_noise_thump(duration: float, start_freq: float, end_freq: float, noise_mix: float) -> AudioStreamWAV:
	var n: int = int(duration * float(SAMPLE_RATE))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	var phase: float = 0.0
	var prev_noise: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(n)
		var env: float = pow(1.0 - t, 1.9)
		var freq: float = lerpf(start_freq, end_freq, t)
		phase += (TAU * freq) / float(SAMPLE_RATE)
		var raw_noise: float = randf_range(-1.0, 1.0)
		prev_noise = lerpf(prev_noise, raw_noise, 0.25)
		samples[i] = clampf((sin(phase) * (1.0 - noise_mix) + prev_noise * noise_mix) * env * 0.9, -1.0, 1.0)
	return _make_wav(samples)


func _synth_crackle_snap(duration: float, center_freq: float, noise_mix: float) -> AudioStreamWAV:
	var n: int = int(duration * float(SAMPLE_RATE))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	var phase: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(n)
		var burst: float = 1.0 if ((i % 900) < 220) else 0.35
		var env: float = pow(1.0 - t, 1.6) * burst
		phase += (TAU * center_freq) / float(SAMPLE_RATE)
		var snap: float = sin(phase) * (1.0 - noise_mix) + randf_range(-1.0, 1.0) * noise_mix
		samples[i] = clampf(snap * env * 0.8, -1.0, 1.0)
	return _make_wav(samples)


func _synth_metallic_clank(duration: float, f1: float, f2: float) -> AudioStreamWAV:
	var n: int = int(duration * float(SAMPLE_RATE))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 18.0)
		var s: float = sin(TAU * f1 * t + sin(TAU * f2 * t) * 1.4) * 0.65 + sin(TAU * (f2 * 1.5) * t) * 0.35
		samples[i] = clampf(s * env * 0.85, -1.0, 1.0)
	return _make_wav(samples)


func _synth_magnet_loop(duration: float, f1: float, f2: float) -> AudioStreamWAV:
	var n: int = int(duration * float(SAMPLE_RATE))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var pulse: float = 0.72 + 0.28 * sin(TAU * (t / duration) * 2.0)
		var s: float = (sin(TAU * f1 * t) * 0.6 + sin(TAU * f2 * t) * 0.4) * pulse
		samples[i] = clampf(s * 0.48, -1.0, 1.0)
	return _make_wav(samples, true)


func _synth_shrapnel_boom(duration: float) -> AudioStreamWAV:
	var n: int = int(duration * float(SAMPLE_RATE))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	var phase: float = 0.0
	var lp: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(n)
		var env: float = pow(1.0 - t, 1.5)
		var freq: float = lerpf(155.0, 34.0, pow(t, 0.6))
		phase += (TAU * freq) / float(SAMPLE_RATE)
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.2)
		var s: float = tanh(sin(phase) * 1.8 + lp * 1.1)
		samples[i] = clampf(s * env * 0.92, -1.0, 1.0)
	return _make_wav(samples)


func _synth_war_horn(duration: float, base_freq: float) -> AudioStreamWAV:
	var n: int = int(duration * float(SAMPLE_RATE))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var norm: float = t / duration
		var env: float = minf(norm * 6.0, 1.0) * pow(1.0 - norm, 0.85)
		var pitch_bend: float = base_freq * (0.94 + 0.06 * minf(norm * 4.0, 1.0))
		var s: float = sin(TAU * pitch_bend * t) * 0.5 + sin(TAU * pitch_bend * 2.0 * t) * 0.32 + sin(TAU * pitch_bend * 3.0 * t) * 0.18
		samples[i] = clampf(tanh(s * 1.5) * env * 0.85, -1.0, 1.0)
	return _make_wav(samples)


func _synth_fanfare(notes: Array[float], duration: float) -> AudioStreamWAV:
	var n: int = int(duration * float(SAMPLE_RATE))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	var note_count: int = maxi(notes.size(), 1)
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var norm: float = t / duration
		var idx: int = mini(int(norm * float(note_count)), note_count - 1)
		var local_t: float = (norm * float(note_count)) - float(idx)
		var env: float = exp(-local_t * 3.2) * (1.0 - norm * 0.25)
		var f: float = notes[idx]
		var s: float = sin(TAU * f * t) * 0.6 + sin(TAU * f * 2.0 * t) * 0.25
		samples[i] = clampf(s * env * 0.72, -1.0, 1.0)
	return _make_wav(samples)

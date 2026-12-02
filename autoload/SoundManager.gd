extends Node

## Prozedurales Audio- & SFX-System (AudioStreamWAV-Synthese zur Laufzeit).
## Iteration 39-40: Warme mittelalterliche PCM-Huellkurven, Polyphonie-Limiter,
## Cooldown-Steuerung, Voice-Ducking sowie neue Kampf- & Belagerungs-Cues.

const SAMPLE_RATE: int = 22050
const PLAYER_POOL_SIZE: int = 12
const MAX_CONCURRENT_VOICES: int = 8
const PITCH_MIN: float = 0.90
const PITCH_MAX: float = 1.15
const DEFAULT_SFX_COOLDOWN_MS: int = 45
const DUCK_VOICE_THRESHOLD: int = 3
const DUCK_STEP_DB: float = 1.35
const DUCK_MAX_REDUCTION_DB: float = 9.0
const LOW_HP_RATIO_THRESHOLD: float = 0.30

const _SFX_COOLDOWNS_MS: Dictionary = {
	"hit_impact": 45,
	"stone_crash": 55,
	"wood_splinter": 50,
	"iron_clank": 45,
	"fire_crackle": 95,
	"shrapnel_blast": 80,
	"powder_boom": 85,
	"salvo_fire": 70,
	"nova_blast": 120,
	"low_hp_pulse": 900,
	"trebuchet_merge": 150,
	"boss_horn": 350,
	"synergy_fanfare": 250,
	"mission_victory": 500,
	"ui_click": 35,
	"shrine_chime": 180,
	"forge_anvil": 180,
	"domino_rumble": 120,
	"combo_tick": 90,
	"stronghold_horn": 350,
	"speed_boost_start": 160,
	"overload_groan": 1400,
	"ability_unlock": 250,
	"ability_q_fire": 150,
	"ability_e_quake": 180,
	"ability_r_ult": 220
}

const _SFX_PRIORITY: Dictionary = {
	"mission_victory": 3,
	"synergy_fanfare": 3,
	"boss_horn": 3,
	"stronghold_horn": 3,
	"ability_r_ult": 3,
	"ability_e_quake": 3,
	"ability_q_fire": 3,
	"ability_unlock": 3,
	"shrine_chime": 3,
	"forge_anvil": 3,
	"trebuchet_merge": 3,
	"ui_click": 3,
	"shrapnel_blast": 2,
	"powder_boom": 2,
	"domino_rumble": 2,
	"nova_blast": 2,
	"salvo_fire": 2,
	"speed_boost_start": 2,
	"overload_groan": 2,
	"low_hp_pulse": 2,
	"combo_tick": 2,
	"stone_crash": 1,
	"wood_splinter": 1,
	"iron_clank": 1,
	"fire_crackle": 1,
	"hit_impact": 1
}

const _SFX_FALLBACKS: Dictionary = {
	"salvo_fire": "shrapnel_blast",
	"nova_blast": "powder_boom",
	"low_hp_pulse": "hit_impact",
	"trebuchet_merge": "synergy_fanfare",
	"shrine_chime": "synergy_fanfare",
	"forge_anvil": "iron_clank",
	"domino_rumble": "stone_crash",
	"combo_tick": "ui_click",
	"stronghold_horn": "boss_horn",
	"speed_boost_start": "salvo_fire",
	"overload_groan": "stone_crash",
	"ability_unlock": "synergy_fanfare",
	"ability_q_fire": "powder_boom",
	"ability_e_quake": "domino_rumble",
	"ability_r_ult": "nova_blast"
}

var master_volume: float = 0.85

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _player_base_db: Array[float] = []
var _player_start_msec: Array[int] = []
var _player_priorities: Array[int] = []
var _last_played_msec: Dictionary = {}
var _next_player_idx: int = 0
var _magnet_player: AudioStreamPlayer = null
var _magnet_active: bool = false
var _ambience_player: AudioStreamPlayer = null
var _boss_drum_player: AudioStreamPlayer = null
var _roll_player: AudioStreamPlayer = null
var _last_combo_played: int = 0
var _last_overload_level: int = 0
var _was_boosting_audio: bool = false
var _current_core_mass: float = 10.0
var _shutting_down: bool = false


func _ready() -> void:
	_shutting_down = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_sounds()
	_build_player_pool()
	set_master_volume(master_volume)
	_connect_event_bus()


func _exit_tree() -> void:
	stop_all_for_shutdown()
	_disconnect_event_bus()


func stop_all_for_shutdown() -> void:
	_shutting_down = true
	_magnet_active = false
	for loop_p: AudioStreamPlayer in [_magnet_player, _ambience_player, _boss_drum_player, _roll_player]:
		if loop_p != null and is_instance_valid(loop_p):
			if loop_p.playing:
				loop_p.stop()
			loop_p.stream = null
			if loop_p.get_parent() == self:
				remove_child(loop_p)
			loop_p.free()
	_magnet_player = null
	_ambience_player = null
	_boss_drum_player = null
	_roll_player = null
	for p: AudioStreamPlayer in _players:
		if is_instance_valid(p):
			if p.playing:
				p.stop()
			p.stream = null
			if p.get_parent() == self:
				remove_child(p)
			p.free()
	_players.clear()
	_player_base_db.clear()
	_player_start_msec.clear()
	_player_priorities.clear()
	_last_played_msec.clear()
	_streams.clear()
	MedievalMaterials.clear_cache()
	VisualBuilder.clear_cache()
	WorldFoliageBuilder.clear_cache()


func _build_player_pool() -> void:
	_players.clear()
	_player_base_db.clear()
	_player_start_msec.clear()
	_player_priorities.clear()

	for i: int in range(PLAYER_POOL_SIZE):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)
		_player_base_db.append(-3.0)
		_player_start_msec.append(0)
		_player_priorities.append(1)

	_magnet_player = AudioStreamPlayer.new()
	_magnet_player.bus = "Master"
	_magnet_player.volume_db = -9.5
	var raw_magnet: Variant = _streams.get("magnet_hum", null)
	if typeof(raw_magnet) == TYPE_OBJECT and is_instance_valid(raw_magnet):
		_magnet_player.stream = raw_magnet as AudioStreamWAV
	add_child(_magnet_player)

	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.bus = "Master"
	_ambience_player.volume_db = -21.0
	var raw_amb: Variant = _streams.get("world_ambience", null)
	if typeof(raw_amb) == TYPE_OBJECT and is_instance_valid(raw_amb):
		_ambience_player.stream = raw_amb as AudioStreamWAV
	add_child(_ambience_player)
	if _ambience_player.stream != null and DisplayServer.get_name() != "headless":
		_ambience_player.play()

	_boss_drum_player = AudioStreamPlayer.new()
	_boss_drum_player.bus = "Master"
	_boss_drum_player.volume_db = -11.5
	var raw_drum: Variant = _streams.get("boss_drums", null)
	if typeof(raw_drum) == TYPE_OBJECT and is_instance_valid(raw_drum):
		_boss_drum_player.stream = raw_drum as AudioStreamWAV
	add_child(_boss_drum_player)

	_roll_player = AudioStreamPlayer.new()
	_roll_player.bus = "Master"
	_roll_player.volume_db = -36.0
	var raw_roll: Variant = _streams.get("stone_roll", null)
	if typeof(raw_roll) == TYPE_OBJECT and is_instance_valid(raw_roll):
		_roll_player.stream = raw_roll as AudioStreamWAV
	add_child(_roll_player)


func _connect_event_bus() -> void:
	if not is_instance_valid(EventBus):
		return
	if not EventBus.part_attached.is_connected(_on_part_attached):
		EventBus.part_attached.connect(_on_part_attached)
	if not EventBus.shrapnel_fired.is_connected(_on_shrapnel_fired):
		EventBus.shrapnel_fired.connect(_on_shrapnel_fired)
	if not EventBus.core_damaged.is_connected(_on_core_damaged):
		EventBus.core_damaged.connect(_on_core_damaged)
	if not EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.connect(_on_enemy_killed)
	if not EventBus.camp_destroyed.is_connected(_on_camp_destroyed):
		EventBus.camp_destroyed.connect(_on_camp_destroyed)
	if not EventBus.earthquake_triggered.is_connected(_on_earthquake_triggered):
		EventBus.earthquake_triggered.connect(_on_earthquake_triggered)
	if not EventBus.synergy_activated.is_connected(_on_synergy_activated):
		EventBus.synergy_activated.connect(_on_synergy_activated)
	if not EventBus.part_burn_state_changed.is_connected(_on_part_burn_state_changed):
		EventBus.part_burn_state_changed.connect(_on_part_burn_state_changed)
	if not EventBus.boss_spawned.is_connected(_on_boss_spawned):
		EventBus.boss_spawned.connect(_on_boss_spawned)
	if not EventBus.boss_defeated.is_connected(_on_boss_defeated_audio):
		EventBus.boss_defeated.connect(_on_boss_defeated_audio)
	if not EventBus.game_over.is_connected(_on_game_over_audio):
		EventBus.game_over.connect(_on_game_over_audio)
	if not EventBus.mission_completed.is_connected(_on_mission_completed):
		EventBus.mission_completed.connect(_on_mission_completed)
	if not EventBus.poi_completed.is_connected(_on_poi_completed_audio):
		EventBus.poi_completed.connect(_on_poi_completed_audio)
	if not EventBus.combo_updated.is_connected(_on_combo_updated_audio):
		EventBus.combo_updated.connect(_on_combo_updated_audio)
	if not EventBus.core_stats_changed.is_connected(_on_core_stats_changed_audio):
		EventBus.core_stats_changed.connect(_on_core_stats_changed_audio)
	if not EventBus.speed_boost_changed.is_connected(_on_speed_boost_audio):
		EventBus.speed_boost_changed.connect(_on_speed_boost_audio)
	if not EventBus.overload_changed.is_connected(_on_overload_audio):
		EventBus.overload_changed.connect(_on_overload_audio)
	if not EventBus.ability_triggered.is_connected(_on_ability_triggered_audio):
		EventBus.ability_triggered.connect(_on_ability_triggered_audio)
	if not EventBus.core_motion_audio.is_connected(_on_core_motion_audio):
		EventBus.core_motion_audio.connect(_on_core_motion_audio)
	if not EventBus.heavy_impact_audio.is_connected(_on_heavy_impact_audio):
		EventBus.heavy_impact_audio.connect(_on_heavy_impact_audio)
	if not EventBus.wave_started.is_connected(_on_wave_started_audio):
		EventBus.wave_started.connect(_on_wave_started_audio)


func _disconnect_event_bus() -> void:
	if not is_instance_valid(EventBus):
		return
	if EventBus.part_attached.is_connected(_on_part_attached):
		EventBus.part_attached.disconnect(_on_part_attached)
	if EventBus.shrapnel_fired.is_connected(_on_shrapnel_fired):
		EventBus.shrapnel_fired.disconnect(_on_shrapnel_fired)
	if EventBus.core_damaged.is_connected(_on_core_damaged):
		EventBus.core_damaged.disconnect(_on_core_damaged)
	if EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.disconnect(_on_enemy_killed)
	if EventBus.camp_destroyed.is_connected(_on_camp_destroyed):
		EventBus.camp_destroyed.disconnect(_on_camp_destroyed)
	if EventBus.earthquake_triggered.is_connected(_on_earthquake_triggered):
		EventBus.earthquake_triggered.disconnect(_on_earthquake_triggered)
	if EventBus.synergy_activated.is_connected(_on_synergy_activated):
		EventBus.synergy_activated.disconnect(_on_synergy_activated)
	if EventBus.part_burn_state_changed.is_connected(_on_part_burn_state_changed):
		EventBus.part_burn_state_changed.disconnect(_on_part_burn_state_changed)
	if EventBus.boss_spawned.is_connected(_on_boss_spawned):
		EventBus.boss_spawned.disconnect(_on_boss_spawned)
	if EventBus.boss_defeated.is_connected(_on_boss_defeated_audio):
		EventBus.boss_defeated.disconnect(_on_boss_defeated_audio)
	if EventBus.game_over.is_connected(_on_game_over_audio):
		EventBus.game_over.disconnect(_on_game_over_audio)
	if EventBus.mission_completed.is_connected(_on_mission_completed):
		EventBus.mission_completed.disconnect(_on_mission_completed)
	if EventBus.poi_completed.is_connected(_on_poi_completed_audio):
		EventBus.poi_completed.disconnect(_on_poi_completed_audio)
	if EventBus.combo_updated.is_connected(_on_combo_updated_audio):
		EventBus.combo_updated.disconnect(_on_combo_updated_audio)
	if EventBus.core_stats_changed.is_connected(_on_core_stats_changed_audio):
		EventBus.core_stats_changed.disconnect(_on_core_stats_changed_audio)
	if EventBus.speed_boost_changed.is_connected(_on_speed_boost_audio):
		EventBus.speed_boost_changed.disconnect(_on_speed_boost_audio)
	if EventBus.overload_changed.is_connected(_on_overload_audio):
		EventBus.overload_changed.disconnect(_on_overload_audio)
	if EventBus.ability_triggered.is_connected(_on_ability_triggered_audio):
		EventBus.ability_triggered.disconnect(_on_ability_triggered_audio)
	if EventBus.core_motion_audio.is_connected(_on_core_motion_audio):
		EventBus.core_motion_audio.disconnect(_on_core_motion_audio)
	if EventBus.heavy_impact_audio.is_connected(_on_heavy_impact_audio):
		EventBus.heavy_impact_audio.disconnect(_on_heavy_impact_audio)
	if EventBus.wave_started.is_connected(_on_wave_started_audio):
		EventBus.wave_started.disconnect(_on_wave_started_audio)


func set_master_volume(linear: float) -> void:
	master_volume = clampf(linear, 0.0, 1.0)
	var db: float = -80.0 if master_volume <= 0.005 else linear_to_db(master_volume)
	AudioServer.set_bus_volume_db(0, db)


func play_sfx(sfx_name: String, volume_db: float = -3.0, randomize_pitch: bool = true) -> void:
	var pitch: float = randf_range(PITCH_MIN, PITCH_MAX) if randomize_pitch else 1.0
	play_sfx_pitched(sfx_name, volume_db, pitch)


func play_sfx_pitched(sfx_name: String, volume_db: float = -3.0, custom_pitch: float = 1.0) -> void:
	if _shutting_down or _players.is_empty():
		return
	var stream: AudioStreamWAV = _resolve_stream(sfx_name)
	if stream == null:
		return

	var now_msec: int = Time.get_ticks_msec()
	var cooldown_ms: int = _get_sfx_cooldown_ms(sfx_name)
	var last_msec: int = int(_last_played_msec.get(sfx_name, -999999))
	if now_msec - last_msec < cooldown_ms:
		return

	var priority: int = _get_sfx_priority(sfx_name)
	var active_count: int = 0
	var idle_idx: int = -1
	var steal_idx: int = -1
	var steal_prio: int = 999
	var steal_start_msec: int = 2147483647

	for offset: int in range(_players.size()):
		var idx: int = (_next_player_idx + offset) % _players.size()
		var p: AudioStreamPlayer = _players[idx]
		if not is_instance_valid(p):
			continue
		if p.playing:
			active_count += 1
			var p_prio: int = _player_priorities[idx]
			var p_start: int = _player_start_msec[idx]
			if p_prio < steal_prio or (p_prio == steal_prio and p_start < steal_start_msec):
				steal_prio = p_prio
				steal_start_msec = p_start
				steal_idx = idx
		elif idle_idx < 0:
			idle_idx = idx

	var chosen_idx: int = -1
	var projected_active: int = active_count + 1
	if active_count >= MAX_CONCURRENT_VOICES:
		if steal_idx >= 0 and steal_prio <= priority:
			var stolen_player: AudioStreamPlayer = _players[steal_idx]
			if is_instance_valid(stolen_player):
				stolen_player.stop()
			chosen_idx = steal_idx
			projected_active = active_count
		else:
			return
	elif idle_idx >= 0:
		chosen_idx = idle_idx
	elif steal_idx >= 0:
		var fallback_player: AudioStreamPlayer = _players[steal_idx]
		if is_instance_valid(fallback_player):
			fallback_player.stop()
		chosen_idx = steal_idx
		projected_active = active_count
	else:
		return

	_last_played_msec[sfx_name] = now_msec
	_next_player_idx = (chosen_idx + 1) % _players.size()

	_player_base_db[chosen_idx] = volume_db
	_player_start_msec[chosen_idx] = now_msec
	_player_priorities[chosen_idx] = priority

	var chosen_player: AudioStreamPlayer = _players[chosen_idx]
	if not is_instance_valid(chosen_player):
		return
	chosen_player.stream = stream
	chosen_player.pitch_scale = clampf(custom_pitch, 0.55, 1.55)
	chosen_player.volume_db = _compute_ducked_db(volume_db, priority, projected_active)
	_apply_active_voice_ducking(projected_active, chosen_idx)
	chosen_player.play()


func set_biome_ambience(biome_id: int) -> void:
	if _shutting_down or _ambience_player == null or not is_instance_valid(_ambience_player):
		return
	var pitch_map: float = 0.88 if (biome_id == 4 or biome_id == 8 or biome_id == 9) else (1.08 if biome_id == 7 else 0.98)
	_ambience_player.pitch_scale = pitch_map
	_ambience_player.volume_db = -19.5 if (biome_id == 7 or biome_id == 3) else -21.5


func set_magnet_hum_active(active: bool) -> void:
	if _shutting_down or _magnet_player == null or not is_instance_valid(_magnet_player):
		return
	if active and not _magnet_active:
		_magnet_active = true
		if not _magnet_player.playing:
			_magnet_player.play()
	elif not active and _magnet_active:
		_magnet_active = false
		if _magnet_player.playing:
			_magnet_player.stop()


func _resolve_stream(sfx_name: String) -> AudioStreamWAV:
	var key: String = sfx_name
	if not _streams.has(key):
		key = str(_SFX_FALLBACKS.get(sfx_name, ""))
	if key.is_empty() or not _streams.has(key):
		return null
	var raw_stream: Variant = _streams[key]
	if typeof(raw_stream) != TYPE_OBJECT or not is_instance_valid(raw_stream):
		return null
	return raw_stream as AudioStreamWAV


func _get_sfx_cooldown_ms(sfx_name: String) -> int:
	if _SFX_COOLDOWNS_MS.has(sfx_name):
		return int(_SFX_COOLDOWNS_MS[sfx_name])
	return DEFAULT_SFX_COOLDOWN_MS


func _get_sfx_priority(sfx_name: String) -> int:
	if _SFX_PRIORITY.has(sfx_name):
		return int(_SFX_PRIORITY[sfx_name])
	return 1


func _compute_ducked_db(base_db: float, priority: int, active_voices: int) -> float:
	if active_voices < DUCK_VOICE_THRESHOLD:
		return base_db
	var excess: int = active_voices - DUCK_VOICE_THRESHOLD + 1
	var reduction: float = minf(float(excess) * DUCK_STEP_DB, DUCK_MAX_REDUCTION_DB)
	var priority_scale: float = 1.0
	if priority >= 3:
		priority_scale = 0.30
	elif priority == 2:
		priority_scale = 0.65
	return base_db - (reduction * priority_scale)


func _apply_active_voice_ducking(active_voices: int, skip_idx: int) -> void:
	for i: int in range(_players.size()):
		if i == skip_idx:
			continue
		var p: AudioStreamPlayer = _players[i]
		if not is_instance_valid(p) or not p.playing:
			continue
		p.volume_db = _compute_ducked_db(_player_base_db[i], _player_priorities[i], active_voices)


func _on_part_attached(_part: Node3D, data: Resource, _sock_idx: int) -> void:
	var pdata: PartData = null
	if is_instance_valid(data):
		pdata = data as PartData
	if pdata != null and pdata.category == PartData.PartCategory.STONE:
		play_sfx("stone_crash", -5.0)
	elif pdata != null and pdata.category == PartData.PartCategory.WOOD:
		play_sfx("wood_splinter", -6.0)
	else:
		play_sfx("iron_clank", -4.5)


func _on_shrapnel_fired(_origin: Vector3, _part_count: int) -> void:
	var now_msec: int = Time.get_ticks_msec()
	var salvo_recent: bool = now_msec - int(_last_played_msec.get("salvo_fire", -10000)) <= 60
	var nova_recent: bool = now_msec - int(_last_played_msec.get("nova_blast", -10000)) <= 60
	if not salvo_recent and not nova_recent:
		play_sfx("shrapnel_blast", -1.5)


func _on_core_damaged(current_hp: float, max_hp: float, _amt: float) -> void:
	play_sfx("hit_impact", -2.5)
	if max_hp > 0.0 and current_hp > 0.0 and (current_hp / max_hp) <= LOW_HP_RATIO_THRESHOLD:
		play_sfx("low_hp_pulse", -3.5, false)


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
	if not _shutting_down and DisplayServer.get_name() != "headless" and _boss_drum_player != null and is_instance_valid(_boss_drum_player) and _boss_drum_player.stream != null:
		if not _boss_drum_player.playing:
			_boss_drum_player.play()


func _stop_boss_drums() -> void:
	if _boss_drum_player != null and is_instance_valid(_boss_drum_player) and _boss_drum_player.playing:
		_boss_drum_player.stop()


func _on_boss_defeated_audio(_boss_name: String) -> void:
	_stop_boss_drums()


func _on_game_over_audio(_wave: int, _kills: int, _shards: int) -> void:
	_stop_boss_drums()


func _on_mission_completed(_id: int, _title: String, _reward: String) -> void:
	_stop_boss_drums()
	play_sfx("mission_victory", -1.5, false)


func _on_poi_completed_audio(_poi_id: int, poi_type: int, _title: String, _reward_text: String) -> void:
	if poi_type == 1:
		play_sfx("shrine_chime", -1.5, false)
	elif poi_type == 2:
		play_sfx("forge_anvil", -1.5, false)
	elif poi_type == 4:
		play_sfx("stronghold_horn", -1.0, false)
	else:
		play_sfx("domino_rumble", -2.5)


func _on_combo_updated_audio(combo_count: int, _multiplier: float, _timer_ratio: float) -> void:
	if combo_count <= 0:
		_last_combo_played = 0
		return
	if combo_count >= 2 and combo_count > _last_combo_played and (combo_count % 2 == 0 or combo_count == 3):
		_last_combo_played = combo_count
		var combo_pitch: float = clampf(0.95 + float(combo_count) * 0.035, 0.95, 1.48)
		play_sfx_pitched("combo_tick", -5.5, combo_pitch)


func _on_core_stats_changed_audio(_hp: float, _max_hp: float, total_mass: float, _sr: float, _att: int, _max_s: int, _cd: float) -> void:
	_current_core_mass = maxf(total_mass, 10.0)


func _on_speed_boost_audio(_stamina_ratio: float, is_boosting: bool, _is_exhausted: bool) -> void:
	if is_boosting and not _was_boosting_audio:
		play_sfx("speed_boost_start", -1.5, true)
	_was_boosting_audio = is_boosting


func _on_overload_audio(overload_level: int, _overload_ratio: float, _attached_count: int) -> void:
	if overload_level >= 2 and _last_overload_level < 2:
		play_sfx("overload_groan", -2.0, false)
	_last_overload_level = overload_level


func _on_ability_triggered_audio(slot_key: String, _ability_id: String, _display_name: String) -> void:
	if slot_key == "Q":
		play_sfx("ability_q_fire", -1.0, true)
	elif slot_key == "E":
		play_sfx("ability_e_quake", -0.5, false)
	elif slot_key == "R":
		play_sfx("ability_r_ult", -0.5, false)


func _on_wave_started_audio(wave_number: int, _title: String, _total_enemies: int) -> void:
	if wave_number >= 3:
		play_sfx("boss_horn", -4.5, true)


func _on_core_motion_audio(speed_ratio: float, total_mass: float, is_boosting: bool) -> void:
	_current_core_mass = maxf(total_mass, 10.0)
	if _shutting_down or DisplayServer.get_name() == "headless" or _roll_player == null or not is_instance_valid(_roll_player):
		return
	var active_roll: bool = speed_ratio > 0.14
	if active_roll and not _roll_player.playing and _roll_player.stream != null:
		_roll_player.play()
	elif not active_roll and _roll_player.playing:
		_roll_player.stop()
	if _roll_player.playing:
		var mass_weight: float = clampf((total_mass - 10.0) / 36.0, 0.0, 1.0)
		var boost_db: float = 4.0 if is_boosting else 0.0
		_roll_player.volume_db = lerpf(-28.0, -14.0, clampf(speed_ratio * 0.7 + mass_weight * 0.3, 0.0, 1.0)) + boost_db
		_roll_player.pitch_scale = clampf(lerpf(1.06, 0.68, mass_weight) * lerpf(0.85, 1.24, speed_ratio), 0.58, 1.35)


func _on_heavy_impact_audio(impact_strength: float, total_mass: float, surface_type: String) -> void:
	var mass_t: float = clampf((total_mass - 10.0) / 38.0, 0.0, 1.0)
	var pitch: float = clampf(lerpf(1.08, 0.68, mass_t), 0.65, 1.2)
	var db: float = clampf(lerpf(-5.5, 0.5, clampf(impact_strength * 0.6 + mass_t * 0.4, 0.0, 1.0)), -6.0, 1.0)
	if surface_type == "stone":
		play_sfx_pitched("stone_crash", db, pitch)
	elif surface_type == "metal":
		play_sfx_pitched("iron_clank", db, pitch)
	else:
		play_sfx_pitched("hit_impact", db, pitch)


func _generate_all_streams() -> void:
	_build_sounds()


func _build_sounds() -> void:
	_streams.clear()
	_streams["stone_crash"] = _synth_noise_thump(0.36, 112.0, 38.0, 0.68, 101)
	_streams["wood_splinter"] = _synth_crackle_snap(0.27, 290.0, 0.62, 202)
	_streams["iron_clank"] = _synth_metallic_clank(0.32, 480.0, 745.0)
	_streams["magnet_hum"] = _synth_magnet_loop(0.60, 110.0, 165.0)
	_streams["shrapnel_blast"] = _synth_shrapnel_boom(0.48, 303)
	_streams["hit_impact"] = _synth_noise_thump(0.16, 175.0, 52.0, 0.42, 404)
	_streams["fire_crackle"] = _synth_crackle_snap(0.38, 760.0, 0.80, 505)
	_streams["powder_boom"] = _synth_shrapnel_boom(0.64, 606)
	_streams["boss_horn"] = _synth_war_horn(1.05, 98.0)
	_streams["synergy_fanfare"] = _synth_fanfare([330.0, 440.0, 554.37, 659.25], 0.62)
	_streams["mission_victory"] = _synth_fanfare([293.66, 369.99, 440.0, 587.33], 0.86)
	_streams["ui_click"] = _synth_ui_latch(0.085, 560.0, 840.0)
	_streams["salvo_fire"] = _synth_salvo_fire(0.34)
	_streams["nova_blast"] = _synth_nova_blast(0.56)
	_streams["low_hp_pulse"] = _synth_low_hp_pulse(0.46)
	_streams["trebuchet_merge"] = _synth_trebuchet_merge(0.72)
	_streams["shrine_chime"] = _synth_fanfare([523.25, 659.25, 783.99, 1046.5], 0.65)
	_streams["forge_anvil"] = _synth_metallic_clank(0.42, 620.0, 960.0)
	_streams["domino_rumble"] = _synth_noise_thump(0.55, 86.0, 32.0, 0.78, 707)
	_streams["combo_tick"] = _synth_ui_latch(0.095, 640.0, 960.0)
	_streams["stronghold_horn"] = _synth_war_horn(0.95, 110.0)
	_streams["speed_boost_start"] = _synth_speed_boost(0.38)
	_streams["overload_groan"] = _synth_overload_groan(0.58)
	_streams["ability_unlock"] = _synth_fanfare([392.0, 523.25, 659.25, 783.99], 0.54)
	_streams["ability_q_fire"] = _synth_ability_fire(0.55)
	_streams["ability_e_quake"] = _synth_shrapnel_boom(0.76, 1212)
	_streams["ability_r_ult"] = _synth_nova_blast(0.72)
	_streams["stone_roll"] = _synth_stone_roll_loop(1.4)
	_streams["world_ambience"] = _synth_world_ambience(2.4)
	_streams["boss_drums"] = _synth_boss_drums(1.2)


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


func _soft_saturate(sample: float, drive: float = 1.25) -> float:
	return clampf(tanh(sample * drive) * 0.96, -1.0, 1.0)


func _envelope_attack_release(sample_idx: int, total_samples: int, attack_sec: float, release_sec: float) -> float:
	if total_samples <= 1:
		return 0.0
	var atk_samples: int = maxi(1, int(attack_sec * float(SAMPLE_RATE)))
	var rel_samples: int = maxi(1, int(release_sec * float(SAMPLE_RATE)))
	var atk: float = 1.0
	if sample_idx < atk_samples:
		var u: float = clampf(float(sample_idx) / float(atk_samples), 0.0, 1.0)
		atk = 0.5 - 0.5 * cos(PI * u)
	var rel: float = 1.0
	var rem: int = total_samples - 1 - sample_idx
	if rem < rel_samples:
		var v: float = clampf(float(rem) / float(rel_samples), 0.0, 1.0)
		rel = 0.5 - 0.5 * cos(PI * v)
	return atk * rel


func _apply_warm_hall(samples: PackedFloat32Array, wet: float = 0.17, delay_sec: float = 0.022, lp_alpha: float = 0.40, sat_drive: float = 1.15) -> PackedFloat32Array:
	var n: int = samples.size()
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	if n <= 1:
		return out

	var d1: int = clampi(int(delay_sec * float(SAMPLE_RATE)), 1, maxi(1, n - 1))
	var d2: int = clampi(int(delay_sec * 1.63 * float(SAMPLE_RATE)), 1, maxi(1, n - 1))
	var lp_wet: float = 0.0
	var dc_x: float = 0.0
	var dc_y: float = 0.0

	for i: int in range(n):
		var dry: float = samples[i]
		var tap1: float = out[i - d1] if i >= d1 else 0.0
		var tap2: float = samples[i - d2] if i >= d2 else 0.0
		var raw_wet: float = tap1 * 0.46 + tap2 * 0.30
		lp_wet = lerpf(lp_wet, raw_wet, lp_alpha)
		var mixed: float = dry * (1.0 - wet * 0.22) + lp_wet * wet
		var dc_filtered: float = mixed - dc_x + 0.994 * dc_y
		dc_x = mixed
		dc_y = dc_filtered
		var edge_env: float = _envelope_attack_release(i, n, 0.0025, 0.016)
		out[i] = _soft_saturate(dc_filtered * edge_env, sat_drive)
	return out


func _apply_one_pole_lowpass(samples: PackedFloat32Array, cutoff_alpha: float = 0.42) -> PackedFloat32Array:
	var n: int = samples.size()
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var lp: float = 0.0
	for i: int in range(n):
		lp = lerpf(lp, samples[i], cutoff_alpha)
		out[i] = lp
	return out


func _synth_noise_thump(duration: float, start_freq: float, end_freq: float, noise_mix: float, seed_val: int) -> AudioStreamWAV:
	var n: int = maxi(2, int(duration * float(SAMPLE_RATE)))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	var phase_sub: float = 0.0
	var phase_low: float = 0.0
	var phase_mid: float = 0.0
	var prev_noise: float = 0.0
	var lp_noise: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(n)
		var sec: float = float(i) / float(SAMPLE_RATE)
		var env: float = pow(1.0 - t, 1.75) * _envelope_attack_release(i, n, 0.004, 0.025)
		var freq: float = lerpf(start_freq, end_freq, pow(t, 0.62))
		phase_sub += (TAU * maxf(freq * 0.55, 34.0)) / float(SAMPLE_RATE)
		phase_low += (TAU * freq) / float(SAMPLE_RATE)
		phase_mid += (TAU * freq * 2.15) / float(SAMPLE_RATE)
		var raw_noise: float = rng.randf_range(-1.0, 1.0)
		prev_noise = lerpf(prev_noise, raw_noise, 0.28)
		lp_noise = lerpf(lp_noise, prev_noise, 0.34)
		var transient: float = raw_noise * exp(-sec * 52.0) * 0.45
		var sub_punch: float = sin(phase_sub) * exp(-sec * 12.0) * 0.65
		var mid_body: float = sin(phase_low) * 0.52 + sin(phase_mid) * 0.25
		samples[i] = (sub_punch + mid_body * (1.0 - noise_mix * 0.65) + lp_noise * noise_mix + transient) * env * 0.85
	var smoothed: PackedFloat32Array = _apply_one_pole_lowpass(samples, 0.48)
	return _make_wav(_apply_warm_hall(smoothed, 0.18, 0.022, 0.36, 1.28))


func _synth_crackle_snap(duration: float, center_freq: float, noise_mix: float, seed_val: int) -> AudioStreamWAV:
	var n: int = maxi(2, int(duration * float(SAMPLE_RATE)))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	var phase_body: float = 0.0
	var phase_over: float = 0.0
	var lp_noise: float = 0.0
	var crack_env: float = 1.0
	for i: int in range(n):
		var t: float = float(i) / float(n)
		if (i % 680) == 0:
			crack_env = rng.randf_range(0.65, 1.0)
		else:
			crack_env = maxf(0.28, crack_env * 0.992)
		var env: float = pow(1.0 - t, 1.55) * crack_env * _envelope_attack_release(i, n, 0.004, 0.024)
		var sweep_freq: float = lerpf(center_freq * 1.15, center_freq * 0.55, t)
		phase_body += (TAU * sweep_freq) / float(SAMPLE_RATE)
		phase_over += (TAU * sweep_freq * 1.52) / float(SAMPLE_RATE)
		lp_noise = lerpf(lp_noise, rng.randf_range(-1.0, 1.0), 0.36)
		var tone: float = sin(phase_body) * 0.66 + sin(phase_over) * 0.34
		var snap: float = tone * (1.0 - noise_mix) + lp_noise * noise_mix
		samples[i] = snap * env * 0.90
	return _make_wav(_apply_warm_hall(samples, 0.15, 0.018, 0.42, 1.15))


func _synth_metallic_clank(duration: float, f1: float, f2: float) -> AudioStreamWAV:
	var n: int = maxi(2, int(duration * float(SAMPLE_RATE)))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	for i: int in range(n):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-sec * 14.0) * _envelope_attack_release(i, n, 0.0035, 0.030)
		var low_body: float = sin(TAU * (f1 * 0.5) * sec) * 0.32 * exp(-sec * 9.0)
		var mod: float = sin(TAU * f2 * sec) * (1.15 * exp(-sec * 18.0))
		var ring_a: float = sin(TAU * f1 * sec + mod) * 0.52
		var ring_b: float = sin(TAU * (f2 * 1.47) * sec) * 0.24 * exp(-sec * 20.0)
		samples[i] = (low_body + ring_a + ring_b) * env * 0.92
	return _make_wav(_apply_warm_hall(samples, 0.18, 0.021, 0.36, 1.15))


func _synth_ui_latch(duration: float, f1: float, f2: float) -> AudioStreamWAV:
	var n: int = maxi(2, int(duration * float(SAMPLE_RATE)))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	for i: int in range(n):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-sec * 34.0) * _envelope_attack_release(i, n, 0.0025, 0.014)
		var wood_knock: float = sin(TAU * (f1 * 0.5) * sec) * 0.45
		var brass_tick: float = sin(TAU * f1 * sec) * 0.35 + sin(TAU * f2 * sec) * 0.20
		samples[i] = (wood_knock + brass_tick) * env * 0.85
	return _make_wav(_apply_warm_hall(samples, 0.10, 0.012, 0.45, 1.05))


func _synth_magnet_loop(duration: float, f1: float, f2: float) -> AudioStreamWAV:
	var n: int = maxi(2, int(duration * float(SAMPLE_RATE)))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	var f_sub: float = f1 * 0.5
	for i: int in range(n):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var pulse: float = 0.74 + 0.26 * sin(TAU * (sec / duration) * 2.0)
		var warm_body: float = sin(TAU * f_sub * sec) * 0.32 + sin(TAU * f1 * sec) * 0.46 + sin(TAU * f2 * sec) * 0.22
		samples[i] = _soft_saturate(warm_body * pulse * 0.52, 1.10)
	return _make_wav(samples, true)


func _synth_shrapnel_boom(duration: float, seed_val: int) -> AudioStreamWAV:
	var n: int = maxi(2, int(duration * float(SAMPLE_RATE)))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	var phase_sub: float = 0.0
	var phase_mid: float = 0.0
	var lp: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(n)
		var env: float = pow(1.0 - t, 1.45) * _envelope_attack_release(i, n, 0.005, 0.040)
		var freq: float = lerpf(148.0, 31.0, pow(t, 0.55))
		phase_sub += (TAU * freq) / float(SAMPLE_RATE)
		phase_mid += (TAU * freq * 1.85) / float(SAMPLE_RATE)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.19)
		var boom: float = sin(phase_sub) * 0.85 + sin(phase_mid) * 0.30 + lp * 0.72
		samples[i] = boom * env * 0.95
	return _make_wav(_apply_warm_hall(samples, 0.22, 0.026, 0.34, 1.55))


func _synth_war_horn(duration: float, base_freq: float) -> AudioStreamWAV:
	var n: int = maxi(2, int(duration * float(SAMPLE_RATE)))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 707
	var phase: float = 0.0
	var lp_breath: float = 0.0
	for i: int in range(n):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var norm: float = clampf(sec / duration, 0.0, 1.0)
		var env: float = _envelope_attack_release(i, n, 0.055, 0.14) * pow(1.0 - norm * 0.72, 0.75)
		var vibrato: float = 1.0 + 0.008 * sin(TAU * 5.2 * sec) * smoothstep(0.15, 0.55, norm)
		var scoop: float = 0.92 + 0.08 * minf(norm * 5.0, 1.0)
		var inst_freq: float = base_freq * scoop * vibrato
		phase += (TAU * inst_freq) / float(SAMPLE_RATE)
		lp_breath = lerpf(lp_breath, rng.randf_range(-1.0, 1.0), 0.14)
		var breath_env: float = exp(-sec * 8.0) * 0.18
		var brass: float = sin(phase * 0.5) * 0.20 + sin(phase) * 0.48 + sin(phase * 2.0) * 0.32 + sin(phase * 3.0) * 0.18 + sin(phase * 4.0) * 0.08
		samples[i] = (brass + lp_breath * breath_env) * env * 0.88
	return _make_wav(_apply_warm_hall(samples, 0.25, 0.029, 0.36, 1.40))


func _synth_fanfare(notes: Array[float], duration: float) -> AudioStreamWAV:
	var n: int = maxi(2, int(duration * float(SAMPLE_RATE)))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	var note_count: int = maxi(notes.size(), 1)
	var step_sec: float = duration / float(note_count) * 0.78

	for i: int in range(n):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var norm: float = clampf(sec / duration, 0.0, 1.0)
		var mix_val: float = 0.0
		for idx: int in range(note_count):
			var start_sec: float = float(idx) * step_sec
			if sec < start_sec:
				continue
			var local_sec: float = sec - start_sec
			var atk: float = minf(local_sec / 0.016, 1.0)
			var note_env: float = (0.5 - 0.5 * cos(PI * atk)) * exp(-local_sec * 4.4)
			var f: float = notes[idx]
			var tone: float = sin(TAU * f * local_sec) * 0.56 + sin(TAU * f * 2.0 * local_sec) * 0.26 + sin(TAU * f * 1.5 * local_sec) * 0.10
			mix_val += tone * note_env * 0.55
		var master_env: float = _envelope_attack_release(i, n, 0.008, 0.09) * (1.0 - norm * 0.15)
		samples[i] = mix_val * master_env
	return _make_wav(_apply_warm_hall(samples, 0.24, 0.025, 0.42, 1.18))


func _synth_salvo_fire(duration: float) -> AudioStreamWAV:
	var n: int = maxi(2, int(duration * float(SAMPLE_RATE)))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 808
	var lp_air: float = 0.0
	var burst_offsets: Array[float] = [0.0, 0.042, 0.088]
	var burst_freqs: Array[float] = [310.0, 355.0, 280.0]

	for i: int in range(n):
		var sec: float = float(i) / float(SAMPLE_RATE)
		lp_air = lerpf(lp_air, rng.randf_range(-1.0, 1.0), 0.34)
		var mix_val: float = 0.0
		for b_idx: int in range(burst_offsets.size()):
			var dt: float = sec - burst_offsets[b_idx]
			if dt < 0.0:
				continue
			var twang_env: float = minf(dt / 0.003, 1.0) * exp(-dt * 26.0)
			var f_now: float = lerpf(burst_freqs[b_idx], burst_freqs[b_idx] * 0.48, minf(dt * 8.0, 1.0))
			var twang: float = sin(TAU * f_now * dt) * 0.55 + sin(TAU * f_now * 2.15 * dt) * 0.25 + lp_air * 0.45
			mix_val += twang * twang_env * 0.52
		var tail_whoosh: float = lp_air * exp(-sec * 10.0) * 0.26
		samples[i] = (mix_val + tail_whoosh) * _envelope_attack_release(i, n, 0.003, 0.035)
	return _make_wav(_apply_warm_hall(samples, 0.16, 0.019, 0.44, 1.25))


func _synth_nova_blast(duration: float) -> AudioStreamWAV:
	var n: int = maxi(2, int(duration * float(SAMPLE_RATE)))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 909
	var phase_bass: float = 0.0
	var lp_spark: float = 0.0

	for i: int in range(n):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var t: float = float(i) / float(n)
		var bass_freq: float = lerpf(210.0, 42.0, pow(t, 0.48))
		phase_bass += (TAU * bass_freq) / float(SAMPLE_RATE)
		var bass_env: float = pow(1.0 - t, 1.35)
		var bass: float = (sin(phase_bass) * 0.72 + sin(phase_bass * 0.5) * 0.35) * bass_env

		var chime_env: float = exp(-sec * 9.5)
		var chime: float = (sin(TAU * 587.33 * sec) * 0.40 + sin(TAU * 880.0 * sec) * 0.32 + sin(TAU * 1174.66 * sec) * 0.22) * chime_env

		lp_spark = lerpf(lp_spark, rng.randf_range(-1.0, 1.0), 0.26)
		var spark: float = lp_spark * exp(-sec * 7.5) * 0.45
		samples[i] = (bass * 0.75 + chime * 0.55 + spark) * _envelope_attack_release(i, n, 0.005, 0.055)
	return _make_wav(_apply_warm_hall(samples, 0.26, 0.027, 0.40, 1.38))


func _synth_low_hp_pulse(duration: float) -> AudioStreamWAV:
	var n: int = maxi(2, int(duration * float(SAMPLE_RATE)))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	var pulse_starts: Array[float] = [0.0, 0.165]
	var pulse_gains: Array[float] = [0.95, 0.68]

	for i: int in range(n):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var mix_val: float = 0.0
		for p_idx: int in range(pulse_starts.size()):
			var dt: float = sec - pulse_starts[p_idx]
			if dt < 0.0:
				continue
			var atk: float = minf(dt / 0.014, 1.0)
			var p_env: float = (0.5 - 0.5 * cos(PI * atk)) * exp(-dt * 15.0)
			var f_throb: float = lerpf(64.0, 38.0, minf(dt * 7.0, 1.0))
			var throb: float = sin(TAU * f_throb * dt) * 0.78 + sin(TAU * 220.0 * dt) * 0.16 * exp(-dt * 22.0)
			mix_val += throb * p_env * pulse_gains[p_idx]
		samples[i] = mix_val * _envelope_attack_release(i, n, 0.010, 0.045)
	return _make_wav(_apply_warm_hall(samples, 0.14, 0.020, 0.30, 1.15))


func _synth_trebuchet_merge(duration: float) -> AudioStreamWAV:
	var n: int = maxi(2, int(duration * float(SAMPLE_RATE)))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	var clank_times: Array[float] = [0.0, 0.095, 0.195]
	var clank_freqs: Array[float] = [320.0, 410.0, 520.0]

	for i: int in range(n):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var mix_val: float = 0.0
		for c_idx: int in range(clank_times.size()):
			var dt: float = sec - clank_times[c_idx]
			if dt < 0.0:
				continue
			var c_env: float = minf(dt / 0.004, 1.0) * exp(-dt * 18.0)
			var fc: float = clank_freqs[c_idx]
			var lock_hit: float = sin(TAU * (fc * 0.5) * dt) * 0.45 + sin(TAU * fc * dt + sin(TAU * fc * 1.48 * dt) * 0.9) * 0.55
			mix_val += lock_hit * c_env * 0.48

		var swell_dt: float = sec - 0.21
		if swell_dt >= 0.0:
			var s_atk: float = minf(swell_dt / 0.040, 1.0)
			var s_env: float = (0.5 - 0.5 * cos(PI * s_atk)) * exp(-swell_dt * 4.2)
			var chord: float = sin(TAU * 220.0 * swell_dt) * 0.45 + sin(TAU * 330.0 * swell_dt) * 0.32 + sin(TAU * 440.0 * swell_dt) * 0.25
			mix_val += chord * s_env * 0.68

		samples[i] = mix_val * _envelope_attack_release(i, n, 0.004, 0.075)
	return _make_wav(_apply_warm_hall(samples, 0.24, 0.025, 0.40, 1.25))


func _synth_world_ambience(duration: float) -> AudioStreamWAV:
	var n: int = maxi(2, int(duration * float(SAMPLE_RATE)))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1101
	var lp: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(n)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.04)
		var gust: float = 0.55 + 0.45 * sin(TAU * 1.0 * t)
		var warm_drone: float = sin(TAU * 65.0 * (float(i) / float(SAMPLE_RATE))) * 0.08
		samples[i] = (lp * 0.36 * gust + warm_drone)
	return _make_wav(samples, true)


func _synth_boss_drums(duration: float) -> AudioStreamWAV:
	var n: int = maxi(2, int(duration * float(SAMPLE_RATE)))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	var hits: Array[float] = [0.0, 0.30, 0.60, 0.85]
	var gains: Array[float] = [0.95, 0.52, 0.85, 0.48]
	for i: int in range(n):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var mix_val: float = 0.0
		for h_idx: int in range(hits.size()):
			var dt: float = sec - hits[h_idx]
			if dt < 0.0:
				continue
			var env: float = minf(dt / 0.006, 1.0) * exp(-dt * 10.5)
			var f: float = lerpf(88.0, 42.0, minf(dt * 8.0, 1.0))
			mix_val += sin(TAU * f * dt) * env * gains[h_idx]
		samples[i] = clampf(mix_val * 0.52, -1.0, 1.0)
	return _make_wav(samples, true)


func _synth_stone_roll_loop(duration: float) -> AudioStreamWAV:
	var n: int = maxi(2, int(duration * float(SAMPLE_RATE)))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1303
	var lp_grit: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(n)
		var sec: float = float(i) / float(SAMPLE_RATE)
		lp_grit = lerpf(lp_grit, rng.randf_range(-1.0, 1.0), 0.14)
		var rumble: float = sin(TAU * 46.0 * sec) * 0.42 + sin(TAU * 72.0 * sec) * 0.26
		var cadence: float = 0.72 + 0.28 * sin(TAU * 4.0 * t)
		samples[i] = _soft_saturate((rumble + lp_grit * 0.58) * cadence * 0.62, 1.18)
	return _make_wav(_apply_one_pole_lowpass(samples, 0.35), true)


func _synth_speed_boost(duration: float) -> AudioStreamWAV:
	var n: int = maxi(2, int(duration * float(SAMPLE_RATE)))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1404
	var phase: float = 0.0
	var lp_whoosh: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(n)
		var sec: float = float(i) / float(SAMPLE_RATE)
		var f: float = lerpf(160.0, 620.0, pow(t, 0.55))
		phase += (TAU * f) / float(SAMPLE_RATE)
		lp_whoosh = lerpf(lp_whoosh, rng.randf_range(-1.0, 1.0), 0.30)
		var sub_kick: float = sin(TAU * lerpf(110.0, 48.0, minf(sec * 8.0, 1.0)) * sec) * exp(-sec * 14.0) * 0.65
		var rune_sweep: float = (sin(phase) * 0.55 + sin(phase * 1.5) * 0.25 + lp_whoosh * 0.45) * pow(1.0 - t, 1.1)
		samples[i] = (sub_kick + rune_sweep * 0.72) * _envelope_attack_release(i, n, 0.004, 0.04)
	return _make_wav(_apply_warm_hall(samples, 0.20, 0.020, 0.44, 1.32))


func _synth_overload_groan(duration: float) -> AudioStreamWAV:
	var n: int = maxi(2, int(duration * float(SAMPLE_RATE)))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1505
	var phase: float = 0.0
	var lp_creak: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(n)
		var f: float = lerpf(78.0, 44.0, t) + sin(t * 28.0) * 7.0
		phase += (TAU * f) / float(SAMPLE_RATE)
		lp_creak = lerpf(lp_creak, rng.randf_range(-1.0, 1.0), 0.18)
		var groan: float = sin(phase) * 0.62 + sin(phase * 2.08) * 0.34 + lp_creak * 0.44
		samples[i] = groan * _envelope_attack_release(i, n, 0.025, 0.09) * 0.88
	return _make_wav(_apply_warm_hall(samples, 0.22, 0.025, 0.32, 1.35))


func _synth_ability_fire(duration: float) -> AudioStreamWAV:
	var n: int = maxi(2, int(duration * float(SAMPLE_RATE)))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1606
	var lp_roar: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(n)
		var sec: float = float(i) / float(SAMPLE_RATE)
		lp_roar = lerpf(lp_roar, rng.randf_range(-1.0, 1.0), 0.28)
		var bass: float = sin(TAU * lerpf(150.0, 46.0, pow(t, 0.5)) * sec) * exp(-sec * 7.5) * 0.72
		var crackle: float = (lp_roar * 0.75 + sin(TAU * 420.0 * sec) * 0.22) * pow(1.0 - t, 1.2)
		samples[i] = (bass + crackle * 0.72) * _envelope_attack_release(i, n, 0.005, 0.05)
	return _make_wav(_apply_warm_hall(samples, 0.24, 0.022, 0.40, 1.38))

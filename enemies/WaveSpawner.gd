class_name WaveSpawner
extends Node

## Datengetriebener Wellen-Spawner fuer Kampagnen-Missionen und Boss-Ausloesung.

const WAVE_PATHS: Array[String] = [
	"res://enemies/waves/wave_01.tres",
	"res://enemies/waves/wave_02.tres",
	"res://enemies/waves/wave_03.tres",
	"res://enemies/waves/wave_04.tres",
	"res://enemies/waves/wave_05.tres"
]

const ENEMY_SCENE_PATH: String = "res://enemies/BaseEnemy.tscn"
const FOOTMAN_DATA_PATH: String = "res://enemies/data/footman.tres"
const ARCHER_DATA_PATH: String = "res://enemies/data/archer.tres"
const LANCER_DATA_PATH: String = "res://enemies/data/lancer.tres"
const CATAPULT_DATA_PATH: String = "res://enemies/data/siege_catapult.tres"

var current_wave_number: int = 0
var total_kills: int = 0
var total_mission_waves: int = 5

var _mission: MissionData = null
var _enemy_scene: PackedScene = null
var _waves: Array[WaveData] = []
var _footman_data: EnemyData = null
var _archer_data: EnemyData = null
var _lancer_data: EnemyData = null
var _catapult_data: EnemyData = null

var _enemies_container: Node3D = null
var _spawn_points: Array[Node3D] = []
var _spawn_queue: Array[EnemyData] = []
var _active_wave: WaveData = null
var _spawn_timer: float = 0.0
var _alive_count: int = 0
var _wave_running: bool = false
var _boss_triggered: bool = false


func _ready() -> void:
	add_to_group("wave_spawner")
	_enemy_scene = load(ENEMY_SCENE_PATH) as PackedScene
	_footman_data = load(FOOTMAN_DATA_PATH) as EnemyData
	_archer_data = load(ARCHER_DATA_PATH) as EnemyData
	_lancer_data = load(LANCER_DATA_PATH) as EnemyData
	_catapult_data = load(CATAPULT_DATA_PATH) as EnemyData

	for path: String in WAVE_PATHS:
		var wd: WaveData = load(path) as WaveData
		if wd != null:
			_waves.append(wd)

	EventBus.enemy_killed.connect(_on_enemy_killed)


func _exit_tree() -> void:
	_wave_running = false
	if EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.disconnect(_on_enemy_killed)


func setup_references(enemies_container: Node3D, spawn_points_parent: Node3D) -> void:
	_enemies_container = enemies_container
	_spawn_points.clear()
	if spawn_points_parent != null:
		for child: Node in spawn_points_parent.get_children():
			var marker: Node3D = child as Node3D
			if marker != null:
				_spawn_points.append(marker)


func configure_for_mission(mission: MissionData) -> void:
	_mission = mission
	current_wave_number = 0
	_boss_triggered = false
	if _mission != null:
		total_mission_waves = maxi(_mission.wave_count, 1)


func start_next_wave() -> void:
	if _boss_triggered:
		return
	current_wave_number += 1
	_active_wave = _get_wave_config(current_wave_number)
	_spawn_queue.clear()

	for i: int in range(_active_wave.footman_count):
		_spawn_queue.append(_footman_data)
	for i: int in range(_active_wave.archer_count):
		_spawn_queue.append(_archer_data)
	for i: int in range(_active_wave.lancer_count):
		_spawn_queue.append(_lancer_data)
	for i: int in range(_active_wave.catapult_count):
		_spawn_queue.append(_catapult_data)

	_spawn_queue.shuffle()
	_alive_count = _spawn_queue.size()
	_spawn_timer = 0.5
	_wave_running = true

	EventBus.wave_started.emit(current_wave_number, _active_wave.wave_title, _alive_count)
	EventBus.enemy_count_changed.emit(_alive_count)


func get_camp_count_for_wave() -> int:
	if _active_wave != null:
		return _active_wave.camp_count
	return 3


func _get_wave_config(wave_num: int) -> WaveData:
	if _mission != null:
		var total: int = _mission.base_enemy_count + (wave_num - 1) * 3
		var cat_cnt: int = int(round(float(total) * _mission.catapult_weight)) if wave_num >= 2 else 0
		var lan_cnt: int = int(round(float(total) * _mission.lancer_weight))
		var arc_cnt: int = int(round(float(total) * _mission.archer_weight))
		var foot_cnt: int = maxi(total - cat_cnt - lan_cnt - arc_cnt, 3)

		var wd: WaveData = WaveData.new()
		wd.wave_number = wave_num
		wd.wave_title = "%s (%d/%d)" % [_mission.title, wave_num, total_mission_waves]
		wd.footman_count = foot_cnt
		wd.archer_count = arc_cnt
		wd.lancer_count = lan_cnt
		wd.catapult_count = cat_cnt
		wd.spawn_interval = clampf(0.85 - float(wave_num - 1) * 0.08 - float(_mission.mission_id - 1) * 0.03, 0.30, 0.90)
		wd.hp_multiplier = _mission.hp_multiplier * (1.0 + float(wave_num - 1) * 0.12)
		wd.damage_multiplier = _mission.damage_multiplier * (1.0 + float(wave_num - 1) * 0.08)
		wd.camp_count = 3
		return wd

	if wave_num <= _waves.size() and wave_num >= 1:
		return _waves[wave_num - 1]
	var base: WaveData = _waves[_waves.size() - 1] if not _waves.is_empty() else WaveData.new()
	var extra_waves: int = wave_num - _waves.size()
	var scaled: WaveData = WaveData.new()
	scaled.wave_number = wave_num
	scaled.wave_title = "Endloser Ansturm %d" % wave_num
	scaled.footman_count = base.footman_count + extra_waves * 3
	scaled.archer_count = base.archer_count + extra_waves * 2
	scaled.lancer_count = base.lancer_count + extra_waves
	scaled.catapult_count = base.catapult_count + int(extra_waves / 2.0)
	scaled.spawn_interval = maxf(base.spawn_interval - extra_waves * 0.04, 0.32)
	scaled.hp_multiplier = base.hp_multiplier + float(extra_waves) * 0.25
	scaled.damage_multiplier = base.damage_multiplier + float(extra_waves) * 0.14
	scaled.camp_count = mini(base.camp_count + 1, 7)
	return scaled


func _process(delta: float) -> void:
	if not _wave_running:
		return
	if _spawn_queue.is_empty():
		return

	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = _active_wave.spawn_interval if _active_wave != null else 0.75
		_spawn_next_enemy()


func _spawn_next_enemy() -> void:
	if _spawn_queue.is_empty() or _enemy_scene == null or _enemies_container == null:
		return
	var data: EnemyData = _spawn_queue.pop_back() as EnemyData
	if data == null:
		return

	var enemy: BaseEnemy = _enemy_scene.instantiate() as BaseEnemy
	if enemy == null:
		return

	var hp_mult: float = _active_wave.hp_multiplier if _active_wave != null else 1.0
	var dmg_mult: float = _active_wave.damage_multiplier if _active_wave != null else 1.0
	enemy.configure(data, hp_mult, dmg_mult)

	var spawn_pos: Vector3 = Vector3(24.0, 0.0, 0.0)
	if not _spawn_points.is_empty():
		var marker: Node3D = _spawn_points[randi() % _spawn_points.size()]
		spawn_pos = marker.global_position + Vector3(randf_range(-1.5, 1.5), 0.0, randf_range(-1.5, 1.5))

	_enemies_container.add_child(enemy)
	var gy: float = MedievalLevelBuilder.get_ground_y(get_tree(), spawn_pos.x, spawn_pos.z)
	enemy.global_position = Vector3(spawn_pos.x, gy, spawn_pos.z)


func _on_enemy_killed(_enemy: Node3D, _data: Resource, _pos: Vector3) -> void:
	total_kills += 1
	if not _wave_running:
		return
	_alive_count = maxi(_alive_count - 1, 0)
	EventBus.enemy_count_changed.emit(_alive_count)

	if _alive_count <= 0 and _spawn_queue.is_empty():
		_wave_running = false
		if _mission != null and current_wave_number >= _mission.wave_count and not _boss_triggered:
			_boss_triggered = true
			EventBus.boss_wave_triggered.emit(_mission.boss_data_path)
		else:
			EventBus.wave_completed.emit(current_wave_number)

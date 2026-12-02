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
const MAX_ACTIVE_ENEMIES: int = 72

enum FormationType {
	MILITIA_MOB = 0,
	SHIELDWALL_PHALANX = 1,
	ARCHER_VOLLEY_LINE = 2,
	LANCER_WEDGE = 3,
	SIEGE_COLUMN = 4
}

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
var _spawn_queue: Array[Dictionary] = []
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

	var foot_rem: int = _active_wave.footman_count
	var arc_rem: int = _active_wave.archer_count
	var lan_rem: int = _active_wave.lancer_count
	var cat_rem: int = _active_wave.catapult_count

	_build_tactical_formations(foot_rem, arc_rem, lan_rem, cat_rem)

	_alive_count = 0
	for group_spec: Dictionary in _spawn_queue:
		var units: Array = group_spec.get("units", []) as Array
		_alive_count += units.size()

	_spawn_timer = 0.25
	_wave_running = true

	EventBus.wave_started.emit(current_wave_number, _active_wave.wave_title, _alive_count)
	EventBus.enemy_count_changed.emit(_alive_count)


func _build_tactical_formations(foot_rem: int, arc_rem: int, lan_rem: int, cat_rem: int) -> void:
	var f_left: int = foot_rem
	var a_left: int = arc_rem
	var l_left: int = lan_rem
	var c_left: int = cat_rem
	var wave_banner_budget: int = maxi(1, int(floor(float(f_left + a_left + l_left) / 14.0)))

	while f_left + a_left + l_left + c_left > 0:
		if c_left > 0 and _catapult_data != null:
			var escort_n: int = mini(f_left, 2)
			var units: Array[Dictionary] = [{"data": _catapult_data, "role": BaseEnemy.EnemyRole.STANDARD, "offset": Vector2(0.0, 0.0)}]
			for e: int in range(escort_n):
				var side: float = -2.0 if e == 0 else 2.0
				units.append({"data": _footman_data, "role": BaseEnemy.EnemyRole.SHIELDWALL, "offset": Vector2(side, 2.2)})
			c_left -= 1
			f_left -= escort_n
			_spawn_queue.append({"type": FormationType.SIEGE_COLUMN, "units": units})
			continue

		if f_left >= 4 and (a_left >= 2 or wave_banner_budget > 0) and (randf() < 0.42 or l_left == 0):
			var shield_n: int = mini(f_left, 4)
			var phalanx: Array[Dictionary] = []
			for s: int in range(shield_n):
				var sx: float = (float(s) - float(shield_n - 1) * 0.5) * 1.55
				phalanx.append({"data": _footman_data, "role": BaseEnemy.EnemyRole.SHIELDWALL, "offset": Vector2(sx, 1.3)})
			f_left -= shield_n
			if wave_banner_budget > 0 and f_left >= 1:
				phalanx.append({"data": _footman_data, "role": BaseEnemy.EnemyRole.BANNER_BEARER, "offset": Vector2(0.0, -0.8)})
				f_left -= 1
				wave_banner_budget -= 1
			_spawn_queue.append({"type": FormationType.SHIELDWALL_PHALANX, "units": phalanx})
			continue

		if l_left >= 2 and _lancer_data != null:
			var wedge_n: int = mini(l_left, 3)
			var wedge: Array[Dictionary] = []
			for w: int in range(wedge_n):
				var side_idx: int = w - 1
				wedge.append({"data": _lancer_data, "role": BaseEnemy.EnemyRole.STANDARD, "offset": Vector2(float(side_idx) * 1.8, absf(float(side_idx)) * -1.4)})
			l_left -= wedge_n
			var flank_n: int = mini(f_left, 2)
			for fl: int in range(flank_n):
				var fx: float = -3.0 if fl == 0 else 3.0
				wedge.append({"data": _footman_data, "role": BaseEnemy.EnemyRole.MILITIA, "offset": Vector2(fx, -1.6)})
			f_left -= flank_n
			_spawn_queue.append({"type": FormationType.LANCER_WEDGE, "units": wedge})
			continue

		if a_left >= 2 and _archer_data != null:
			var line_n: int = mini(a_left, 4)
			var line: Array[Dictionary] = []
			for a: int in range(line_n):
				var ax: float = (float(a) - float(line_n - 1) * 0.5) * 1.7
				line.append({"data": _archer_data, "role": BaseEnemy.EnemyRole.STANDARD, "offset": Vector2(ax, -1.2)})
			a_left -= line_n
			var guard_n: int = mini(f_left, 2)
			for g: int in range(guard_n):
				var gx: float = -1.3 if g == 0 else 1.3
				line.append({"data": _footman_data, "role": BaseEnemy.EnemyRole.SHIELDWALL, "offset": Vector2(gx, 1.5)})
			f_left -= guard_n
			_spawn_queue.append({"type": FormationType.ARCHER_VOLLEY_LINE, "units": line})
			continue

		var mob_units: Array[Dictionary] = []
		var mob_f: int = mini(f_left, 5)
		for m: int in range(mob_f):
			var role_pick: int = BaseEnemy.EnemyRole.MILITIA
			if wave_banner_budget > 0 and m == 0 and current_wave_number >= 2:
				role_pick = BaseEnemy.EnemyRole.BANNER_BEARER
				wave_banner_budget -= 1
			mob_units.append({"data": _footman_data, "role": role_pick, "offset": Vector2(randf_range(-2.6, 2.6), randf_range(-2.2, 2.2))})
		f_left -= mob_f
		if a_left > 0 and _archer_data != null:
			mob_units.append({"data": _archer_data, "role": BaseEnemy.EnemyRole.STANDARD, "offset": Vector2(0.0, -2.0)})
			a_left -= 1
		if l_left > 0 and _lancer_data != null:
			mob_units.append({"data": _lancer_data, "role": BaseEnemy.EnemyRole.STANDARD, "offset": Vector2(1.8, 0.4)})
			l_left -= 1
		if not mob_units.is_empty():
			_spawn_queue.append({"type": FormationType.MILITIA_MOB, "units": mob_units})

	_spawn_queue.shuffle()


func get_camp_count_for_wave() -> int:
	if _active_wave != null:
		return _active_wave.camp_count
	return 3


func _get_wave_config(wave_num: int) -> WaveData:
	if _mission != null:
		var scale_mult: float = 2.9 + float(wave_num - 1) * 0.40
		var total: int = int(round(float(_mission.base_enemy_count + (wave_num - 1) * 4) * scale_mult))
		var cat_cnt: int = int(round(float(total) * _mission.catapult_weight)) if wave_num >= 2 else 0
		var lan_cnt: int = int(round(float(total) * _mission.lancer_weight))
		var arc_cnt: int = int(round(float(total) * _mission.archer_weight))
		var foot_cnt: int = maxi(total - cat_cnt - lan_cnt - arc_cnt, 10)

		var wd: WaveData = WaveData.new()
		wd.wave_number = wave_num
		wd.wave_title = "%s (%d/%d)" % [_mission.title, wave_num, total_mission_waves]
		wd.footman_count = foot_cnt
		wd.archer_count = arc_cnt
		wd.lancer_count = lan_cnt
		wd.catapult_count = cat_cnt
		wd.spawn_interval = clampf(1.25 - float(wave_num - 1) * 0.08 - float(_mission.mission_id - 1) * 0.03, 0.65, 1.35)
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
	scaled.footman_count = (base.footman_count + extra_waves * 4) * 3
	scaled.archer_count = (base.archer_count + extra_waves * 2) * 3
	scaled.lancer_count = (base.lancer_count + extra_waves) * 3
	scaled.catapult_count = base.catapult_count + int(extra_waves / 2.0)
	scaled.spawn_interval = maxf(base.spawn_interval - extra_waves * 0.04, 0.55)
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
		if _enemies_container != null and _enemies_container.get_child_count() >= MAX_ACTIVE_ENEMIES:
			_spawn_timer = 0.25
			return
		_spawn_timer = _active_wave.spawn_interval if _active_wave != null else 1.0
		_spawn_next_enemy()


func _spawn_next_enemy() -> void:
	if _spawn_queue.is_empty() or _enemy_scene == null or _enemies_container == null:
		return
	var group_spec: Dictionary = _spawn_queue.pop_back()
	var units: Array = group_spec.get("units", []) as Array
	if units.is_empty():
		return

	var hp_mult: float = _active_wave.hp_multiplier if _active_wave != null else 1.0
	var dmg_mult: float = _active_wave.damage_multiplier if _active_wave != null else 1.0
	var anchor_pos: Vector3 = _pick_sector_spawn_pos()

	var core_pos: Vector3 = Vector3.ZERO
	var cores: Array[Node] = get_tree().get_nodes_in_group("player_core")
	if not cores.is_empty() and is_instance_valid(cores[0]):
		var core_node: Node3D = cores[0] as Node3D
		if core_node != null:
			core_pos = core_node.global_position
	var fwd: Vector3 = Vector3(core_pos.x - anchor_pos.x, 0.0, core_pos.z - anchor_pos.z)
	if fwd.length_squared() > 0.01:
		fwd = fwd.normalized()
	else:
		fwd = Vector3.FORWARD
	var right: Vector3 = Vector3(-fwd.z, 0.0, fwd.x)
	var world_bound: float = maxf(MedievalLevelBuilder.get_world_bound(get_tree()) - 4.0, 26.0)

	for u_raw: Variant in units:
		var unit_dict: Dictionary = u_raw as Dictionary
		var data: EnemyData = unit_dict.get("data", null) as EnemyData
		if data == null:
			continue
		var role: int = int(unit_dict.get("role", BaseEnemy.EnemyRole.STANDARD))
		var offset: Vector2 = unit_dict.get("offset", Vector2.ZERO) as Vector2
		var enemy: BaseEnemy = _enemy_scene.instantiate() as BaseEnemy
		if enemy == null:
			continue
		enemy.configure(data, hp_mult, dmg_mult)
		enemy.configure_role(role)
		enemy.set_meta("wave_enemy", true)

		var sx: float = clampf(anchor_pos.x + right.x * offset.x + fwd.x * offset.y, -world_bound, world_bound)
		var sz: float = clampf(anchor_pos.z + right.z * offset.x + fwd.z * offset.y, -world_bound, world_bound)
		var gy: float = MedievalLevelBuilder.get_ground_y(get_tree(), sx, sz)
		_enemies_container.add_child(enemy)
		enemy.global_position = Vector3(sx, gy, sz)


func _pick_sector_spawn_pos() -> Vector3:
	var core_pos: Vector3 = Vector3.ZERO
	var cores: Array[Node] = get_tree().get_nodes_in_group("player_core")
	if not cores.is_empty() and is_instance_valid(cores[0]):
		var core_node: Node3D = cores[0] as Node3D
		if core_node != null:
			core_pos = core_node.global_position
	var world_bound: float = maxf(MedievalLevelBuilder.get_world_bound(get_tree()) - 5.0, 26.0)
	for _attempt: int in range(8):
		var ang: float = randf() * TAU
		var dist: float = randf_range(26.0, 44.0)
		var sx: float = clampf(core_pos.x + cos(ang) * dist, -world_bound, world_bound)
		var sz: float = clampf(core_pos.z + sin(ang) * dist, -world_bound, world_bound)
		var gy: float = MedievalLevelBuilder.get_ground_y(get_tree(), sx, sz)
		if gy > -0.30:
			return Vector3(sx, gy, sz)
	if not _spawn_points.is_empty():
		var marker: Node3D = _spawn_points[randi() % _spawn_points.size()]
		return marker.global_position + Vector3(randf_range(-2.0, 2.0), 0.0, randf_range(-2.0, 2.0))
	return Vector3(clampf(core_pos.x + 28.0, -world_bound, world_bound), 0.0, core_pos.z)


func spawn_district_garrisons(anchors: Array[Vector3]) -> void:
	if _enemy_scene == null or _enemies_container == null or anchors.is_empty():
		return
	var hp_mult: float = _mission.hp_multiplier if _mission != null else 1.0
	var dmg_mult: float = _mission.damage_multiplier if _mission != null else 1.0
	var world_bound: float = maxf(MedievalLevelBuilder.get_world_bound(get_tree()) - 6.0, 30.0)
	for anchor: Vector3 in anchors:
		var guard_count: int = 3
		for i: int in range(guard_count):
			var edata: EnemyData = _footman_data
			if i == 1 and _archer_data != null and (_mission == null or _mission.archer_weight > 0.1):
				edata = _archer_data
			elif i == 2 and _lancer_data != null and _mission != null and _mission.lancer_weight > 0.05:
				edata = _lancer_data
			if edata == null:
				continue
			var guard: BaseEnemy = _enemy_scene.instantiate() as BaseEnemy
			if guard == null:
				continue
			var is_elite: bool = (i == 0)
			guard.configure(edata, hp_mult, dmg_mult)
			guard.configure_garrison(anchor, 12.0, is_elite)
			guard.set_meta("wave_enemy", false)
			var ang: float = (float(i) / float(guard_count)) * TAU + randf_range(-0.3, 0.3)
			var gx: float = clampf(anchor.x + cos(ang) * randf_range(3.5, 8.5), -world_bound, world_bound)
			var gz: float = clampf(anchor.z + sin(ang) * randf_range(3.5, 8.5), -world_bound, world_bound)
			_enemies_container.add_child(guard)
			guard.global_position = Vector3(gx, MedievalLevelBuilder.get_ground_y(get_tree(), gx, gz), gz)


func notify_all_strongholds_destroyed() -> void:
	if _boss_triggered or _mission == null:
		return
	_boss_triggered = true
	_wave_running = false
	_spawn_queue.clear()
	EventBus.world_event_toast.emit("ALLE FESTUNGEN GEFALLEN", "Der Boss erwacht zur letzten Schlacht!", Color(1.0, 0.38, 0.24, 1.0))
	EventBus.boss_wave_triggered.emit(_mission.boss_data_path)


func _on_enemy_killed(enemy: Node3D, _data: Resource, _pos: Vector3) -> void:
	total_kills += 1
	if not _wave_running:
		return
	if is_instance_valid(enemy) and not bool(enemy.get_meta("wave_enemy", true)):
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

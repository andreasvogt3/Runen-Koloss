class_name MainArena
extends Node3D

## Hauptszene des Runen-Kolosses: Arena, Kamera-Follow, Spawner-Verknuepfungen und Feldobjekte.

const BASE_PART_SCENE_PATH: String = "res://parts/BasePart.tscn"
const CAMP_SCENE_PATH: String = "res://world/DestructibleCamp.tscn"
const BOSS_SCENE_PATH: String = "res://enemies/Boss.tscn"

const STARTER_PART_PATHS: Array[String] = [
	"res://parts/resources/wood_palisade.tres",
	"res://parts/resources/wood_shield.tres",
	"res://parts/resources/ballista.tres",
	"res://parts/resources/spear_barricade.tres",
	"res://parts/resources/castle_merlon.tres",
	"res://parts/resources/windmill_blade.tres",
	"res://parts/resources/iron_ram.tres",
	"res://parts/resources/rune_crystal.tres",
	"res://parts/resources/powder_barrel.tres",
	"res://parts/resources/catapult.tres"
]

const CAMERA_FOLLOW_SPEED: float = 6.5
const CAMERA_BASE_HEIGHT: float = 20.5
const CAMERA_BASE_Z_OFFSET: float = 15.5
const ARENA_HALF_SIZE: float = 30.5
const CAMP_MIN_DIST_FROM_CORE: float = 10.5
const CAMP_SPAWN_RADIUS: float = 22.0
const MAX_ACTIVE_CAMPS: int = 6

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $DirectionalLight3D
@onready var level_builder: MedievalLevelBuilder = $LevelBuilder
@onready var camera_rig: Node3D = $CameraRig
@onready var main_camera: Camera3D = $CameraRig/Camera3D
@onready var core: CoreController = $Core
@onready var parts_container: Node3D = $PartsContainer
@onready var enemies_container: Node3D = $EnemiesContainer
@onready var projectiles_container: Node3D = $ProjectilesContainer
@onready var effects_container: Node3D = $EffectsContainer
@onready var camps_container: Node3D = $CampsContainer
@onready var spawn_points: Node3D = $SpawnPoints
@onready var synergy_manager: SynergyManager = $SynergyManager
@onready var juice_manager: JuiceManager = $JuiceManager
@onready var wave_spawner: WaveSpawner = $WaveSpawner

var _base_part_scene: PackedScene = null
var _camp_scene: PackedScene = null
var _boss_scene: PackedScene = null
var _current_mission: MissionData = null


func _ready() -> void:
	_base_part_scene = load(BASE_PART_SCENE_PATH) as PackedScene
	_camp_scene = load(CAMP_SCENE_PATH) as PackedScene
	_boss_scene = load(BOSS_SCENE_PATH) as PackedScene
	_current_mission = MissionManager.get_current_mission()

	VisualBuilder.apply_lighting_preset(world_env, sun_light, _current_mission.lighting_preset)
	level_builder.build_level(_current_mission.biome_type as int, _current_mission.village_density, camps_container)

	core.set_world_references(parts_container, synergy_manager)
	synergy_manager.set_socket_manager(core.socket_manager)
	juice_manager.register_camera(main_camera)
	wave_spawner.setup_references(enemies_container, spawn_points)
	wave_spawner.configure_for_mission(_current_mission)

	EventBus.spawn_projectile.connect(_on_spawn_projectile)
	EventBus.spawn_fire_zone.connect(_on_spawn_fire_zone)
	EventBus.spawn_loose_part.connect(_on_spawn_loose_part)
	EventBus.spawn_rune_shard.connect(_on_spawn_rune_shard)
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.upgrade_selected.connect(_on_upgrade_selected)
	EventBus.spawn_damage_number.connect(_on_spawn_damage_number)
	EventBus.boss_wave_triggered.connect(_on_boss_wave_triggered)
	EventBus.boss_defeated.connect(_on_boss_defeated)

	_spawn_starter_debris()
	wave_spawner.start_next_wave()


func _process(delta: float) -> void:
	if core == null or not is_instance_valid(core):
		return
	var radius_bonus: float = maxf(core.socket_manager.get_outer_radius() - 1.0, 0.0) * 1.25
	var mass_bonus: float = maxf(core.get_total_mass() - 10.0, 0.0) * 0.042
	var zoom_bonus: float = clampf(radius_bonus + mass_bonus, 0.0, 11.5)
	var target_rig_pos: Vector3 = Vector3(core.global_position.x, core.global_position.y - 0.78, core.global_position.z)
	camera_rig.global_position = camera_rig.global_position.lerp(target_rig_pos, minf(delta * CAMERA_FOLLOW_SPEED, 1.0))

	var target_cam_pos: Vector3 = Vector3(0.0, CAMERA_BASE_HEIGHT + zoom_bonus, CAMERA_BASE_Z_OFFSET + zoom_bonus * 0.74)
	main_camera.position = main_camera.position.lerp(target_cam_pos, minf(delta * 4.0, 1.0))


func _spawn_starter_debris() -> void:
	var count: int = STARTER_PART_PATHS.size()
	for i: int in range(count):
		var part_res: PartData = load(STARTER_PART_PATHS[i]) as PartData
		if part_res == null:
			continue
		var angle: float = (float(i) / float(count)) * TAU
		var radius: float = 4.6 if (i % 2 == 0) else 6.2
		var pos: Vector3 = Vector3(cos(angle) * radius, 0.48, sin(angle) * radius)
		_on_spawn_loose_part(part_res, pos, Vector3.ZERO)


func _on_wave_started(wave_number: int, _title: String, _total_enemies: int) -> void:
	if wave_number >= 2:
		_spawn_wave_camps(wave_spawner.get_camp_count_for_wave())


func _spawn_wave_camps(target_count: int) -> void:
	if _camp_scene == null:
		return
	var current_camps: int = camps_container.get_child_count()
	var to_spawn: int = maxi(mini(target_count, MAX_ACTIVE_CAMPS) - current_camps, 0)
	for i: int in range(to_spawn):
		var camp: DestructibleCamp = _camp_scene.instantiate() as DestructibleCamp
		if camp == null:
			continue
		var spawn_pos: Vector3 = _pick_camp_position()
		camps_container.add_child(camp)
		camp.global_position = spawn_pos


func _pick_camp_position() -> Vector3:
	for _attempt: int in range(12):
		var angle: float = randf() * TAU
		var dist: float = randf_range(12.0, CAMP_SPAWN_RADIUS)
		var cx: float = cos(angle) * dist
		var cz: float = sin(angle) * dist
		var candidate: Vector3 = Vector3(cx, level_builder.get_terrain_height(cx, cz), cz)
		if core != null and candidate.distance_to(core.global_position) >= CAMP_MIN_DIST_FROM_CORE:
			return candidate
	return Vector3(16.0, level_builder.get_terrain_height(16.0, 16.0), 16.0)


func _on_upgrade_selected(_upgrade: Resource) -> void:
	wave_spawner.start_next_wave()


func _on_spawn_projectile(config: Dictionary) -> void:
	var proj: Projectile = Projectile.new()
	proj.configure(config)
	projectiles_container.add_child(proj)


func _on_spawn_fire_zone(world_pos: Vector3, radius: float, duration: float, dps: float) -> void:
	var zone: FireZone = FireZone.new()
	zone.configure(world_pos, radius, duration, dps)
	effects_container.add_child(zone)


func _on_spawn_loose_part(part_data: Resource, world_pos: Vector3, launch_velocity: Vector3) -> void:
	var pdata: PartData = part_data as PartData
	if pdata == null or _base_part_scene == null:
		return
	var part: BasePart = _base_part_scene.instantiate() as BasePart
	if part == null:
		return
	part.setup(pdata, BasePart.PartState.LOOSE, launch_velocity)
	parts_container.add_child(part)
	var gy: float = level_builder.get_terrain_height(world_pos.x, world_pos.z)
	part.global_position = Vector3(world_pos.x, gy + 0.48, world_pos.z)


func _on_spawn_rune_shard(world_pos: Vector3, value: int) -> void:
	var shard: RuneShard = RuneShard.new()
	var angle: float = randf() * TAU
	var launch: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * randf_range(2.2, 4.4)
	shard.configure(world_pos, value, launch)
	effects_container.add_child(shard)


func _on_spawn_damage_number(world_pos: Vector3, amount: float, color: Color, is_crit: bool) -> void:
	var dmg_num: DamageNumber3D = DamageNumber3D.new()
	dmg_num.configure(world_pos, amount, color, is_crit)
	effects_container.add_child(dmg_num)


func _on_boss_wave_triggered(boss_data_path: String) -> void:
	if _boss_scene == null:
		return
	var bdata: BossData = load(boss_data_path) as BossData
	if bdata == null:
		return

	var boss_a: BossController = _boss_scene.instantiate() as BossController
	if boss_a == null:
		return
	boss_a.configure(bdata, false)
	enemies_container.add_child(boss_a)
	var sp_a: Vector3 = Vector3(0.0, level_builder.get_terrain_height(0.0, -22.0), -22.0)
	boss_a.global_position = sp_a

	if bdata.archetype == BossData.BossArchetype.TWIN_TOWERS:
		var boss_b: BossController = _boss_scene.instantiate() as BossController
		if boss_b != null:
			boss_b.configure(bdata, true)
			enemies_container.add_child(boss_b)
			boss_b.global_position = Vector3(0.0, level_builder.get_terrain_height(0.0, 22.0), 22.0)
			boss_a.set_twin_partner(boss_b)
			boss_b.set_twin_partner(boss_a)


func _on_boss_defeated(_boss_name: String) -> void:
	var remaining_bosses: Array[Node] = get_tree().get_nodes_in_group("bosses")
	if not remaining_bosses.is_empty():
		return
	if _current_mission != null:
		MissionManager.mark_mission_completed(_current_mission.mission_id)
		EventBus.mission_completed.emit(_current_mission.mission_id, _current_mission.title, _current_mission.reward_description)
	else:
		EventBus.mission_completed.emit(1, "Schlachtfeld", "Sieg errungen!")


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	SoundManager.set_magnet_hum_active(false)
	if EventBus.spawn_projectile.is_connected(_on_spawn_projectile):
		EventBus.spawn_projectile.disconnect(_on_spawn_projectile)
	if EventBus.spawn_fire_zone.is_connected(_on_spawn_fire_zone):
		EventBus.spawn_fire_zone.disconnect(_on_spawn_fire_zone)
	if EventBus.spawn_loose_part.is_connected(_on_spawn_loose_part):
		EventBus.spawn_loose_part.disconnect(_on_spawn_loose_part)
	if EventBus.spawn_rune_shard.is_connected(_on_spawn_rune_shard):
		EventBus.spawn_rune_shard.disconnect(_on_spawn_rune_shard)
	if EventBus.wave_started.is_connected(_on_wave_started):
		EventBus.wave_started.disconnect(_on_wave_started)
	if EventBus.upgrade_selected.is_connected(_on_upgrade_selected):
		EventBus.upgrade_selected.disconnect(_on_upgrade_selected)
	if EventBus.spawn_damage_number.is_connected(_on_spawn_damage_number):
		EventBus.spawn_damage_number.disconnect(_on_spawn_damage_number)
	if EventBus.boss_wave_triggered.is_connected(_on_boss_wave_triggered):
		EventBus.boss_wave_triggered.disconnect(_on_boss_wave_triggered)
	if EventBus.boss_defeated.is_connected(_on_boss_defeated):
		EventBus.boss_defeated.disconnect(_on_boss_defeated)

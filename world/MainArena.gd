class_name MainArena
extends Node3D

## Hauptszene des Runen-Kolosses: Arena, Kamera-Follow, Spawner-Verknuepfungen und Feldobjekte.

const BASE_PART_SCENE_PATH: String = "res://parts/BasePart.tscn"
const CAMP_SCENE_PATH: String = "res://world/DestructibleCamp.tscn"

const STARTER_PART_PATHS: Array[String] = [
	"res://parts/resources/wood_palisade.tres",
	"res://parts/resources/wood_shield.tres",
	"res://parts/resources/ballista.tres",
	"res://parts/resources/spear_barricade.tres",
	"res://parts/resources/castle_merlon.tres",
	"res://parts/resources/wood_palisade.tres",
	"res://parts/resources/catapult.tres",
	"res://parts/resources/pitch_cauldron.tres"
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
@onready var ground_mesh: MeshInstance3D = $ArenaGround/GroundMesh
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


func _ready() -> void:
	_base_part_scene = load(BASE_PART_SCENE_PATH) as PackedScene
	_camp_scene = load(CAMP_SCENE_PATH) as PackedScene

	VisualBuilder.apply_lighting_preset(world_env, sun_light, VisualBuilder.LightingPreset.GOLDEN_HOUR)
	if ground_mesh != null:
		ground_mesh.material_override = MedievalMaterials.get_material(MedievalMaterials.MatType.MOSS_GROUND)
	_build_arena_decor()

	core.set_world_references(parts_container, synergy_manager)
	synergy_manager.set_socket_manager(core.socket_manager)
	juice_manager.register_camera(main_camera)
	wave_spawner.setup_references(enemies_container, spawn_points)

	EventBus.spawn_projectile.connect(_on_spawn_projectile)
	EventBus.spawn_fire_zone.connect(_on_spawn_fire_zone)
	EventBus.spawn_loose_part.connect(_on_spawn_loose_part)
	EventBus.spawn_rune_shard.connect(_on_spawn_rune_shard)
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.upgrade_selected.connect(_on_upgrade_selected)

	_spawn_starter_debris()
	wave_spawner.start_next_wave()


func _process(delta: float) -> void:
	if core == null or not is_instance_valid(core):
		return
	var radius_bonus: float = maxf(core.socket_manager.get_outer_radius() - 1.0, 0.0) * 1.15
	var target_rig_pos: Vector3 = Vector3(core.global_position.x, 0.0, core.global_position.z)
	camera_rig.global_position = camera_rig.global_position.lerp(target_rig_pos, minf(delta * CAMERA_FOLLOW_SPEED, 1.0))

	var target_cam_pos: Vector3 = Vector3(0.0, CAMERA_BASE_HEIGHT + radius_bonus, CAMERA_BASE_Z_OFFSET + radius_bonus * 0.72)
	main_camera.position = main_camera.position.lerp(target_cam_pos, minf(delta * 4.0, 1.0))


func _build_arena_decor() -> void:
	var decor_root: Node3D = Node3D.new()
	decor_root.name = "ArenaDecor"
	add_child(decor_root)

	var road_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.COBBLESTONE)
	var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)
	var rune_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.RUNE_GLOW)

	var road_x: MeshInstance3D = MeshInstance3D.new()
	var box_rx: BoxMesh = BoxMesh.new()
	box_rx.size = Vector3(60.0, 0.06, 4.4)
	road_x.mesh = box_rx
	road_x.material_override = road_mat
	road_x.position = Vector3(0.0, 0.03, 0.0)
	decor_root.add_child(road_x)

	var road_z: MeshInstance3D = MeshInstance3D.new()
	var box_rz: BoxMesh = BoxMesh.new()
	box_rz.size = Vector3(4.4, 0.06, 60.0)
	road_z.mesh = box_rz
	road_z.material_override = road_mat
	road_z.position = Vector3(0.0, 0.03, 0.0)
	decor_root.add_child(road_z)

	var wall_positions: Array[Dictionary] = [
		{"pos": Vector3(0.0, 0.65, -ARENA_HALF_SIZE), "size": Vector3(63.0, 1.3, 1.6)},
		{"pos": Vector3(0.0, 0.65, ARENA_HALF_SIZE), "size": Vector3(63.0, 1.3, 1.6)},
		{"pos": Vector3(-ARENA_HALF_SIZE, 0.65, 0.0), "size": Vector3(1.6, 1.3, 63.0)},
		{"pos": Vector3(ARENA_HALF_SIZE, 0.65, 0.0), "size": Vector3(1.6, 1.3, 63.0)}
	]
	for wp: Dictionary in wall_positions:
		var wall: MeshInstance3D = MeshInstance3D.new()
		var wb: BoxMesh = BoxMesh.new()
		wb.size = wp["size"] as Vector3
		wall.mesh = wb
		wall.material_override = stone_mat
		wall.position = wp["pos"] as Vector3
		decor_root.add_child(wall)

	for corner_x: float in [-ARENA_HALF_SIZE, ARENA_HALF_SIZE]:
		for corner_z: float in [-ARENA_HALF_SIZE, ARENA_HALF_SIZE]:
			var pillar: MeshInstance3D = MeshInstance3D.new()
			var pb: BoxMesh = BoxMesh.new()
			pb.size = Vector3(2.8, 3.4, 2.8)
			pillar.mesh = pb
			pillar.material_override = stone_mat
			pillar.position = Vector3(corner_x, 1.7, corner_z)
			decor_root.add_child(pillar)

			var gem: MeshInstance3D = MeshInstance3D.new()
			var gb: BoxMesh = BoxMesh.new()
			gb.size = Vector3(0.9, 0.9, 0.9)
			gem.mesh = gb
			gem.material_override = rune_mat
			gem.position = Vector3(corner_x, 3.85, corner_z)
			gem.rotation_degrees = Vector3(45.0, 45.0, 0.0)
			decor_root.add_child(gem)

	var torch_coords: Array[Vector3] = [
		Vector3(-9.0, 0.0, -9.0),
		Vector3(9.0, 0.0, -9.0),
		Vector3(-9.0, 0.0, 9.0),
		Vector3(9.0, 0.0, 9.0)
	]
	for tpos: Vector3 in torch_coords:
		var torch_node: Node3D = Node3D.new()
		torch_node.position = tpos
		decor_root.add_child(torch_node)
		VisualBuilder.build_torch_post(torch_node, true)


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


func _on_wave_started(_wave_number: int, _title: String, _total_enemies: int) -> void:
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
		var candidate: Vector3 = Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
		if core != null and candidate.distance_to(core.global_position) >= CAMP_MIN_DIST_FROM_CORE:
			return candidate
	return Vector3(16.0, 0.0, 16.0)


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
	part.global_position = Vector3(world_pos.x, 0.48, world_pos.z)


func _on_spawn_rune_shard(world_pos: Vector3, value: int) -> void:
	var shard: RuneShard = RuneShard.new()
	var angle: float = randf() * TAU
	var launch: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * randf_range(2.2, 4.4)
	shard.configure(world_pos, value, launch)
	effects_container.add_child(shard)

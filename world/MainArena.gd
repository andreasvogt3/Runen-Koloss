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
const CAMERA_LOOK_AHEAD_DIST: float = 3.8
const CAMERA_BASE_HEIGHT: float = 21.5
const CAMERA_BASE_Z_OFFSET: float = 16.5
const CAMERA_BASE_FOV: float = 48.0
const CAMERA_MAX_FOV: float = 53.5
const CAMERA_BOOST_FOV_BONUS: float = 5.5
const CAMP_MIN_DIST_FROM_CORE: float = 16.0
const CAMP_SPAWN_RADIUS: float = 44.0
const MAX_ACTIVE_CAMPS: int = 36
const POI_SCRIPT_PATH: String = "res://world/WorldPOI.gd"
const HAZARD_SCRIPT_PATH: String = "res://world/WorldHazard.gd"
const ABILITY_MANAGER_PATH: String = "res://systems/ActiveAbilityManager.gd"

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
var _pois_container: Node3D = null
var _hazards_container: Node3D = null
var _foliage_builder: Node = null
var _ambient_particles: CPUParticles3D = null
var _look_ahead_offset: Vector3 = Vector3.ZERO
var _strongholds_total: int = 0
var _strongholds_destroyed: int = 0
var _biome_hazard_timer: float = 7.5
var _pending_biome_strikes: Array[Dictionary] = []
var _ability_manager: Node = null


func _ready() -> void:
	_base_part_scene = load(BASE_PART_SCENE_PATH) as PackedScene
	_camp_scene = load(CAMP_SCENE_PATH) as PackedScene
	_boss_scene = load(BOSS_SCENE_PATH) as PackedScene
	_current_mission = MissionManager.get_current_mission()

	_pois_container = Node3D.new()
	_pois_container.name = "PoisContainer"
	add_child(_pois_container)

	_hazards_container = Node3D.new()
	_hazards_container.name = "HazardsContainer"
	add_child(_hazards_container)

	VisualBuilder.apply_lighting_preset(world_env, sun_light, _current_mission.lighting_preset)
	SoundManager.set_biome_ambience(_current_mission.biome_type as int)
	level_builder.build_level(_current_mission.biome_type as int, _current_mission.village_density, camps_container)
	_foliage_builder = level_builder.get_foliage_builder()

	core.set_world_references(parts_container, synergy_manager)
	synergy_manager.set_socket_manager(core.socket_manager)
	var ab_script: Script = load(ABILITY_MANAGER_PATH) as Script
	if ab_script != null:
		_ability_manager = ab_script.new() as Node
		if _ability_manager != null:
			_ability_manager.name = "ActiveAbilityManager"
			add_child(_ability_manager)
			_ability_manager.call("setup", core, core.socket_manager)
	juice_manager.register_camera(main_camera)
	wave_spawner.setup_references(enemies_container, spawn_points)
	wave_spawner.configure_for_mission(_current_mission)
	wave_spawner.spawn_district_garrisons(level_builder.get_garrison_anchors())

	_spawn_world_pois()
	_spawn_world_hazards()
	_attach_biome_ambient_particles()

	EventBus.spawn_projectile.connect(_on_spawn_projectile)
	EventBus.spawn_fire_zone.connect(_on_spawn_fire_zone)
	EventBus.spawn_loose_part.connect(_on_spawn_loose_part)
	EventBus.spawn_rune_shard.connect(_on_spawn_rune_shard)
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.upgrade_selected.connect(_on_upgrade_selected)
	EventBus.spawn_damage_number.connect(_on_spawn_damage_number)
	EventBus.boss_wave_triggered.connect(_on_boss_wave_triggered)
	EventBus.boss_defeated.connect(_on_boss_defeated)
	EventBus.poi_completed.connect(_on_poi_completed)

	_spawn_starter_debris()
	wave_spawner.start_next_wave()


func get_minimap_snapshot() -> Dictionary:
	if level_builder != null and is_instance_valid(level_builder):
		return level_builder.get_minimap_snapshot()
	return {}


func _process(delta: float) -> void:
	if core == null or not is_instance_valid(core):
		return
	if _foliage_builder != null and is_instance_valid(_foliage_builder) and _foliage_builder.has_method("update_player_pos"):
		_foliage_builder.call("update_player_pos", core.global_position)

	var vel_xz: Vector3 = Vector3(core.velocity.x, 0.0, core.velocity.z)
	var speed_len: float = vel_xz.length()
	var desired_lead: Vector3 = Vector3.ZERO
	if speed_len > 1.0:
		desired_lead = vel_xz.normalized() * clampf(speed_len / 14.0, 0.0, 1.0) * CAMERA_LOOK_AHEAD_DIST
	_look_ahead_offset = _look_ahead_offset.lerp(desired_lead, minf(delta * 4.2, 1.0))

	var radius_bonus: float = maxf(core.socket_manager.get_outer_radius() - 1.0, 0.0) * 1.25
	var mass_bonus: float = maxf(core.get_total_mass() - 10.0, 0.0) * 0.042
	var zoom_bonus: float = clampf(radius_bonus + mass_bonus, 0.0, 11.5)
	var target_rig_pos: Vector3 = Vector3(core.global_position.x + _look_ahead_offset.x, core.global_position.y - 0.78, core.global_position.z + _look_ahead_offset.z)
	camera_rig.global_position = camera_rig.global_position.lerp(target_rig_pos, minf(delta * CAMERA_FOLLOW_SPEED, 1.0))

	var target_cam_pos: Vector3 = Vector3(0.0, CAMERA_BASE_HEIGHT + zoom_bonus, CAMERA_BASE_Z_OFFSET + zoom_bonus * 0.74)
	main_camera.position = main_camera.position.lerp(target_cam_pos, minf(delta * 4.0, 1.0))

	var mom_ratio: float = core.get_momentum_ratio() if core.has_method("get_momentum_ratio") else 0.0
	var boost_bonus: float = CAMERA_BOOST_FOV_BONUS if (core.has_method("is_boosting") and bool(core.call("is_boosting"))) else 0.0
	var target_fov: float = lerpf(CAMERA_BASE_FOV, CAMERA_MAX_FOV, clampf(mom_ratio * 0.7 + clampf(speed_len / 22.0, 0.0, 0.3), 0.0, 1.0)) + boost_bonus
	main_camera.fov = lerpf(main_camera.fov, target_fov, minf(delta * 4.5, 1.0))
	_process_biome_hazards(delta)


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
	var center_pos: Vector3 = core.global_position if (core != null and is_instance_valid(core)) else Vector3.ZERO
	var world_bound: float = maxf(MedievalLevelBuilder.get_world_bound(get_tree()) - 10.0, 24.0)
	for _attempt: int in range(12):
		var angle: float = randf() * TAU
		var dist: float = randf_range(18.0, CAMP_SPAWN_RADIUS)
		var cx: float = clampf(center_pos.x + cos(angle) * dist, -world_bound, world_bound)
		var cz: float = clampf(center_pos.z + sin(angle) * dist, -world_bound, world_bound)
		var candidate: Vector3 = Vector3(cx, level_builder.get_terrain_height(cx, cz), cz)
		if candidate.distance_to(center_pos) >= CAMP_MIN_DIST_FROM_CORE:
			return candidate
	return Vector3(clampf(center_pos.x + 20.0, -world_bound, world_bound), level_builder.get_terrain_height(center_pos.x + 20.0, center_pos.z), center_pos.z)


func _spawn_world_pois() -> void:
	if _pois_container == null or level_builder == null:
		return
	var poi_script: Script = load(POI_SCRIPT_PATH) as Script
	if poi_script == null:
		return
	var specs: Array[Dictionary] = level_builder.get_poi_spawn_specs()
	_strongholds_total = 0
	_strongholds_destroyed = 0
	for i: int in range(specs.size()):
		var spec: Dictionary = specs[i]
		var poi_node: Node3D = poi_script.new() as Node3D
		if poi_node == null:
			continue
		poi_node.call("configure", i + 1, spec)
		_pois_container.add_child(poi_node)
		var raw_pos: Variant = spec.get("pos", Vector3.ZERO)
		if raw_pos is Vector3:
			var p: Vector3 = raw_pos as Vector3
			poi_node.global_position = Vector3(p.x, level_builder.get_terrain_height(p.x, p.z), p.z)
		if int(spec.get("poi_type", 0)) == 4:
			_strongholds_total += 1
	EventBus.stronghold_progress_changed.emit(_strongholds_destroyed, _strongholds_total)


func _spawn_world_hazards() -> void:
	if _hazards_container == null or level_builder == null:
		return
	var hazard_script: Script = load(HAZARD_SCRIPT_PATH) as Script
	if hazard_script == null:
		return
	var specs: Array[Dictionary] = level_builder.get_hazard_spawn_specs()
	for spec: Dictionary in specs:
		var hz_node: Node3D = hazard_script.new() as Node3D
		if hz_node == null:
			continue
		var htype: int = int(spec.get("hazard_type", 0))
		hz_node.call("configure_hazard", htype)
		_hazards_container.add_child(hz_node)
		var raw_pos: Variant = spec.get("pos", Vector3.ZERO)
		if raw_pos is Vector3:
			var p: Vector3 = raw_pos as Vector3
			hz_node.global_position = Vector3(p.x, level_builder.get_terrain_height(p.x, p.z), p.z)


func _process_biome_hazards(delta: float) -> void:
	if _current_mission == null or core == null or not is_instance_valid(core):
		return
	var btype: int = _current_mission.biome_type as int

	# Laufende Telegraph-Einschlaege (Steinbruch / Burgbastion) aktualisieren
	var i: int = _pending_biome_strikes.size() - 1
	while i >= 0:
		var strike: Dictionary = _pending_biome_strikes[i]
		var rem: float = float(strike.get("timer", 0.0)) - delta
		if rem <= 0.0:
			var ring_node: Variant = strike.get("marker", null)
			if is_instance_valid(ring_node):
				var rn: Node = ring_node as Node
				if rn != null:
					rn.queue_free()
			var spos: Vector3 = strike.get("pos", Vector3.ZERO) as Vector3
			var stype: int = int(strike.get("type", 0))
			_resolve_biome_strike(spos, stype)
			_pending_biome_strikes.remove_at(i)
		else:
			strike["timer"] = rem
		i -= 1

	# Periodische Biom-Ereignisse fuer Missionen 4, 5, 8, 9
	_biome_hazard_timer -= delta
	if _biome_hazard_timer > 0.0:
		return

	var world_bound: float = maxf(MedievalLevelBuilder.get_world_bound(get_tree()) - 12.0, 26.0)
	match btype:
		MedievalLevelBuilder.BiomeId.MISTY_FOREST:
			_biome_hazard_timer = 11.0
			core.heal(6.0)
			VisualBuilder.spawn_burst_particles(effects_container, core.global_position + Vector3(0.0, 1.0, 0.0), Color(0.35, 0.92, 0.55, 1.0), 10, 4.5, 0.16)
		MedievalLevelBuilder.BiomeId.STONE_QUARRY:
			_biome_hazard_timer = 9.5
			var ang: float = randf() * TAU
			var dist: float = randf_range(7.0, 15.0)
			var sx: float = clampf(core.global_position.x + cos(ang) * dist, -world_bound, world_bound)
			var sz: float = clampf(core.global_position.z + sin(ang) * dist, -world_bound, world_bound)
			var target_pos: Vector3 = Vector3(sx, level_builder.get_terrain_height(sx, sz), sz)
			_spawn_strike_telegraph(target_pos, 4.8, 1.35, 0, Color(0.95, 0.72, 0.25, 1.0))
		MedievalLevelBuilder.BiomeId.BURNING_FIELDS:
			_biome_hazard_timer = 10.5
			var f_ang: float = randf() * TAU
			var f_dist: float = randf_range(8.0, 16.0)
			var fx: float = clampf(core.global_position.x + cos(f_ang) * f_dist, -world_bound, world_bound)
			var fz: float = clampf(core.global_position.z + sin(f_ang) * f_dist, -world_bound, world_bound)
			var fpos: Vector3 = Vector3(fx, level_builder.get_terrain_height(fx, fz), fz)
			EventBus.spawn_fire_zone.emit(fpos, 4.4, 5.5, 12.0)
		MedievalLevelBuilder.BiomeId.CASTLE_BASTION:
			_biome_hazard_timer = 10.0
			var c_ang: float = randf() * TAU
			var c_dist: float = randf_range(6.0, 14.0)
			var cx: float = clampf(core.global_position.x + cos(c_ang) * c_dist, -world_bound, world_bound)
			var cz: float = clampf(core.global_position.z + sin(c_ang) * c_dist, -world_bound, world_bound)
			var cpos: Vector3 = Vector3(cx, level_builder.get_terrain_height(cx, cz), cz)
			_spawn_strike_telegraph(cpos, 4.4, 1.25, 1, Color(0.96, 0.26, 0.18, 1.0))
		_:
			_biome_hazard_timer = 12.0


func _spawn_strike_telegraph(world_pos: Vector3, radius: float, delay: float, strike_type: int, tint: Color) -> void:
	var marker: MeshInstance3D = MeshInstance3D.new()
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.08
	disc.radial_segments = 18
	marker.mesh = disc
	marker.material_override = VisualBuilder.make_material(tint, 1.4, 0.0, 0.5, 0.45)
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	effects_container.add_child(marker)
	marker.global_position = world_pos + Vector3(0.0, 0.08, 0.0)
	_pending_biome_strikes.append({
		"pos": world_pos,
		"timer": delay,
		"type": strike_type,
		"marker": marker
	})


func _resolve_biome_strike(origin: Vector3, strike_type: int) -> void:
	EventBus.heavy_impact_audio.emit(1.15, 75.0, "stone" if strike_type == 0 else "explosion")
	EventBus.request_screen_shake.emit(0.45, 0.22)
	var col: Color = Color(0.65, 0.62, 0.58, 1.0) if strike_type == 0 else Color(1.0, 0.42, 0.16, 1.0)
	VisualBuilder.spawn_burst_particles(effects_container, origin + Vector3(0.0, 0.6, 0.0), col, 16, 8.5, 0.26)

	var rad_sq: float = 4.8 * 4.8
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node):
			continue
		var enemy: BaseEnemy = node as BaseEnemy
		if enemy != null and enemy.global_position.distance_squared_to(origin) <= rad_sq:
			enemy.take_damage(62.0, Vector3.UP * 2.0, strike_type == 1)

	if core != null and is_instance_valid(core):
		var cdist_sq: float = Vector3(core.global_position.x - origin.x, 0.0, core.global_position.z - origin.z).length_squared()
		if cdist_sq <= rad_sq and core.has_method("take_damage"):
			core.call("take_damage", 12.0, Vector3.ZERO)

	if strike_type == 0:
		var rock_part: PartData = load("res://parts/resources/castle_merlon.tres") as PartData
		if rock_part != null:
			EventBus.spawn_loose_part.emit(rock_part, origin + Vector3(0.0, 0.6, 0.0), Vector3(randf_range(-2.0, 2.0), 0.0, randf_range(-2.0, 2.0)))
	else:
		EventBus.spawn_fire_zone.emit(origin, 3.6, 4.0, 11.0)


func _on_poi_completed(_poi_id: int, poi_type: int, _title: String, _reward_text: String) -> void:
	if poi_type == 4:
		_strongholds_destroyed = mini(_strongholds_destroyed + 1, _strongholds_total)
		EventBus.stronghold_progress_changed.emit(_strongholds_destroyed, _strongholds_total)
		if _strongholds_total > 0 and _strongholds_destroyed >= _strongholds_total:
			wave_spawner.notify_all_strongholds_destroyed()


func _attach_biome_ambient_particles() -> void:
	if camera_rig == null or not is_instance_valid(camera_rig):
		return
	var particles: CPUParticles3D = CPUParticles3D.new()
	particles.name = "BiomeAirParticles"
	particles.amount = 28
	particles.lifetime = 3.6
	particles.emitting = true
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents = Vector3(26.0, 5.5, 22.0)
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var btype: int = int(_current_mission.biome_type) if _current_mission != null else 0
	var pcol: Color = Color(1.0, 0.92, 0.56, 0.55)
	var grav: Vector3 = Vector3(0.45, -0.18, 0.25)
	var psize: float = 0.14
	if btype == 7 or btype == 6:
		pcol = Color(1.0, 0.45, 0.12, 0.72)
		grav = Vector3(0.35, 0.65, 0.15)
		psize = 0.12
	elif btype == 3 or btype == 5:
		pcol = Color(0.74, 0.86, 0.82, 0.34)
		grav = Vector3(0.60, -0.05, 0.20)
		psize = 0.22
	elif btype == 4 or btype == 8:
		pcol = Color(0.76, 0.72, 0.66, 0.40)
		grav = Vector3(0.40, -0.25, 0.10)
	particles.direction = Vector3(0.3, 0.2, 0.1)
	particles.spread = 35.0
	particles.initial_velocity_min = 0.6
	particles.initial_velocity_max = 1.6
	particles.gravity = grav
	particles.scale_amount_min = psize * 0.7
	particles.scale_amount_max = psize * 1.3
	var pm: BoxMesh = BoxMesh.new()
	pm.size = Vector3.ONE
	var mat: StandardMaterial3D = VisualBuilder.make_material(pcol, 1.3 if (btype == 7 or btype == 6) else 0.2, 0.0, 0.6, pcol.a)
	pm.material = mat
	particles.mesh = pm
	particles.position = Vector3(0.0, 5.5, 0.0)
	camera_rig.add_child(particles)
	_ambient_particles = particles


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

	var sp_a: Vector3 = level_builder.get_boss_bastion_pos()
	if core != null and is_instance_valid(core) and sp_a.distance_to(core.global_position) > 75.0:
		var world_bound: float = maxf(MedievalLevelBuilder.get_world_bound(get_tree()) - 8.0, 30.0)
		var away: Vector3 = (sp_a - core.global_position).normalized()
		if away.length_squared() < 0.01:
			away = Vector3.FORWARD
		var bx: float = clampf(core.global_position.x + away.x * 38.0, -world_bound, world_bound)
		var bz: float = clampf(core.global_position.z + away.z * 38.0, -world_bound, world_bound)
		sp_a = Vector3(bx, level_builder.get_terrain_height(bx, bz), bz)
	else:
		sp_a.y = level_builder.get_terrain_height(sp_a.x, sp_a.z)

	var boss_a: BossController = _boss_scene.instantiate() as BossController
	if boss_a == null:
		return
	boss_a.configure(bdata, false)
	enemies_container.add_child(boss_a)
	boss_a.global_position = sp_a
	EventBus.world_event_toast.emit("BOSS NAHT!", "%s — %s" % [bdata.boss_name, bdata.boss_title], VisualBuilder.COL_CRIMSON)

	if bdata.archetype == BossData.BossArchetype.TWIN_TOWERS:
		var boss_b: BossController = _boss_scene.instantiate() as BossController
		if boss_b != null:
			var world_bound: float = maxf(MedievalLevelBuilder.get_world_bound(get_tree()) - 8.0, 30.0)
			var bx_b: float = clampf(sp_a.x + 16.0, -world_bound, world_bound)
			var bz_b: float = clampf(sp_a.z + 12.0, -world_bound, world_bound)
			boss_b.configure(bdata, true)
			enemies_container.add_child(boss_b)
			boss_b.global_position = Vector3(bx_b, level_builder.get_terrain_height(bx_b, bz_b), bz_b)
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
	_pending_biome_strikes.clear()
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
	if EventBus.poi_completed.is_connected(_on_poi_completed):
		EventBus.poi_completed.disconnect(_on_poi_completed)

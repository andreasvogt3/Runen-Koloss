class_name WorldHazard
extends StaticBody3D

## Interaktive mittelalterliche Welt-Fallen: Pulverfaesser, Rollbaum-Stapel & Tor-Barrikaden.

enum HazardType {
	POWDER_CACHE = 0,
	LOG_TRAP = 1,
	GATE_BARRICADE = 2
}

const LOG_DROP_PATHS: Array[String] = [
	"res://parts/resources/wood_palisade.tres",
	"res://parts/resources/windmill_blade.tres"
]

const BARRICADE_DROP_PATHS: Array[String] = [
	"res://parts/resources/iron_ram.tres",
	"res://parts/resources/spear_barricade.tres",
	"res://parts/resources/castle_merlon.tres"
]


class RollingLogRunner:
	extends Node3D

	var _vel: Vector3 = Vector3.ZERO
	var _lifetime: float = 2.4
	var _hit_tick: float = 0.0
	var _rolls: Array[MeshInstance3D] = []
	var _hit_ids: Dictionary = {}

	func configure(start_pos: Vector3, roll_dir: Vector3) -> void:
		var flat_dir: Vector3 = Vector3(roll_dir.x, 0.0, roll_dir.z)
		if flat_dir.length_squared() < 0.01:
			flat_dir = Vector3.FORWARD
		else:
			flat_dir = flat_dir.normalized()
		_vel = flat_dir * 12.5
		rotation.y = atan2(flat_dir.x, flat_dir.z)

		var oak_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
		var iron_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FORGED_IRON)
		for i: int in range(3):
			var log_mi: MeshInstance3D = MeshInstance3D.new()
			var cyl: CylinderMesh = CylinderMesh.new()
			cyl.top_radius = 0.42
			cyl.bottom_radius = 0.42
			cyl.height = 3.2
			cyl.radial_segments = 8
			log_mi.mesh = cyl
			log_mi.material_override = oak_mat
			log_mi.rotation_degrees.z = 90.0
			log_mi.position = Vector3(0.0, 0.44, float(i - 1) * 1.1)
			log_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(log_mi)
			_rolls.append(log_mi)

			var band: MeshInstance3D = MeshInstance3D.new()
			var bcyl: CylinderMesh = CylinderMesh.new()
			bcyl.top_radius = 0.45
			bcyl.bottom_radius = 0.45
			bcyl.height = 0.18
			bcyl.radial_segments = 8
			band.mesh = bcyl
			band.material_override = iron_mat
			band.position = Vector3(0.0, 0.0, 0.0)
			band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			log_mi.add_child(band)
		global_position = start_pos

	func _physics_process(delta: float) -> void:
		_lifetime -= delta
		if _lifetime <= 0.0:
			queue_free()
			return
		global_position += _vel * delta
		var tree: SceneTree = get_tree()
		if tree != null:
			global_position.y = MedievalLevelBuilder.get_ground_y(tree, global_position.x, global_position.z)
			var bound: float = MedievalLevelBuilder.get_world_bound(tree)
			if absf(global_position.x) > bound or absf(global_position.z) > bound:
				queue_free()
				return
		for log_mi: MeshInstance3D in _rolls:
			if is_instance_valid(log_mi):
				log_mi.rotation.x += delta * 14.0

		_hit_tick -= delta
		if _hit_tick > 0.0:
			return
		_hit_tick = 0.12
		if tree == null:
			return
		var hit_rad_sq: float = 2.4 * 2.4
		for node: Node in tree.get_nodes_in_group("enemies"):
			if not is_instance_valid(node):
				continue
			var enemy: BaseEnemy = node as BaseEnemy
			if enemy == null:
				continue
			var eid: int = enemy.get_instance_id()
			if _hit_ids.has(eid):
				continue
			var dx: float = enemy.global_position.x - global_position.x
			var dz: float = enemy.global_position.z - global_position.z
			if (dx * dx + dz * dz) <= hit_rad_sq:
				_hit_ids[eid] = true
				enemy.take_damage(68.0, _vel.normalized() * 14.0, false)


var hazard_type: int = HazardType.POWDER_CACHE
var max_hp: float = 30.0
var current_hp: float = 30.0

var _visual_root: Node3D = null
var _col_shape: CollisionShape3D = null
var _is_triggered: bool = false


func configure_hazard(htype: int) -> void:
	hazard_type = htype
	if is_inside_tree():
		_rebuild_hazard()


func _ready() -> void:
	add_to_group("world_hazards")
	add_to_group("destructible_camps")
	collision_layer = 1
	collision_mask = 0

	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	_col_shape = CollisionShape3D.new()
	_col_shape.name = "CollisionShape3D"
	add_child(_col_shape)

	_rebuild_hazard()


func _rebuild_hazard() -> void:
	if _visual_root == null or _col_shape == null:
		return
	for child: Node in _visual_root.get_children():
		child.queue_free()

	var oak_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var light_wood: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.LIGHT_TIMBER)
	var iron_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FORGED_IRON)
	var crimson_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.CRIMSON_CLOTH)
	var fire_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FIRE_GLOW)
	var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)

	var box: BoxShape3D = BoxShape3D.new()
	match hazard_type:
		HazardType.POWDER_CACHE:
			max_hp = 26.0
			current_hp = max_hp
			box.size = Vector3(2.4, 1.5, 2.4)
			_col_shape.position = Vector3(0.0, 0.75, 0.0)
			var offsets: Array[Vector3] = [Vector3(-0.55, 0.55, -0.35), Vector3(0.55, 0.55, -0.35), Vector3(0.0, 0.55, 0.52)]
			for off: Vector3 in offsets:
				var barrel: MeshInstance3D = MeshInstance3D.new()
				var cyl: CylinderMesh = CylinderMesh.new()
				cyl.top_radius = 0.42
				cyl.bottom_radius = 0.44
				cyl.height = 1.08
				cyl.radial_segments = 10
				barrel.mesh = cyl
				barrel.material_override = oak_mat
				barrel.position = off
				_visual_root.add_child(barrel)

				var band: MeshInstance3D = MeshInstance3D.new()
				var bcyl: CylinderMesh = CylinderMesh.new()
				bcyl.top_radius = 0.46
				bcyl.bottom_radius = 0.46
				bcyl.height = 0.24
				bcyl.radial_segments = 10
				band.mesh = bcyl
				band.material_override = crimson_mat
				band.position = off + Vector3(0.0, 0.14, 0.0)
				_visual_root.add_child(band)

			var beacon: MeshInstance3D = MeshInstance3D.new()
			var orb: SphereMesh = SphereMesh.new()
			orb.radius = 0.26
			beacon.mesh = orb
			beacon.material_override = fire_mat
			beacon.position = Vector3(0.0, 1.48, 0.0)
			beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_visual_root.add_child(beacon)

		HazardType.LOG_TRAP:
			max_hp = 24.0
			current_hp = max_hp
			box.size = Vector3(3.2, 1.6, 2.2)
			_col_shape.position = Vector3(0.0, 0.8, 0.0)
			var log_coords: Array[Vector3] = [Vector3(0.0, 0.42, -0.45), Vector3(0.0, 0.42, 0.45), Vector3(0.0, 1.12, 0.0)]
			for lpos: Vector3 in log_coords:
				var log_mi: MeshInstance3D = MeshInstance3D.new()
				var cyl: CylinderMesh = CylinderMesh.new()
				cyl.top_radius = 0.40
				cyl.bottom_radius = 0.40
				cyl.height = 3.1
				cyl.radial_segments = 8
				log_mi.mesh = cyl
				log_mi.material_override = oak_mat
				log_mi.rotation_degrees.z = 90.0
				log_mi.position = lpos
				_visual_root.add_child(log_mi)
			for side_x: float in [-1.15, 1.15]:
				var brace: MeshInstance3D = MeshInstance3D.new()
				var bbox: BoxMesh = BoxMesh.new()
				bbox.size = Vector3(0.18, 1.25, 0.20)
				brace.mesh = bbox
				brace.material_override = light_wood
				brace.position = Vector3(side_x, 0.62, 0.95)
				brace.rotation_degrees.x = -24.0
				_visual_root.add_child(brace)

		HazardType.GATE_BARRICADE:
			max_hp = 48.0
			current_hp = max_hp
			box.size = Vector3(3.8, 1.8, 1.4)
			_col_shape.position = Vector3(0.0, 0.9, 0.0)
			for post_x: float in [-1.6, 0.0, 1.6]:
				var post: MeshInstance3D = MeshInstance3D.new()
				var pbox: BoxMesh = BoxMesh.new()
				pbox.size = Vector3(0.42, 1.55, 0.42)
				post.mesh = pbox
				post.material_override = stone_mat
				post.position = Vector3(post_x, 0.77, 0.0)
				_visual_root.add_child(post)
			for beam_y: float in [0.52, 1.15]:
				var beam: MeshInstance3D = MeshInstance3D.new()
				var bm: BoxMesh = BoxMesh.new()
				bm.size = Vector3(3.8, 0.28, 0.34)
				beam.mesh = bm
				beam.material_override = oak_mat
				beam.position = Vector3(0.0, beam_y, 0.0)
				_visual_root.add_child(beam)
			for spike_i: int in range(5):
				var spike: MeshInstance3D = MeshInstance3D.new()
				var cone: CylinderMesh = CylinderMesh.new()
				cone.top_radius = 0.03
				cone.bottom_radius = 0.14
				cone.height = 1.0
				cone.radial_segments = 6
				spike.mesh = cone
				spike.material_override = iron_mat
				spike.position = Vector3(-1.4 + float(spike_i) * 0.7, 1.32, 0.35)
				spike.rotation_degrees.x = 42.0
				_visual_root.add_child(spike)

	_col_shape.shape = box


func take_damage(amount: float, impulse: Vector3 = Vector3.ZERO, _is_fire: bool = false) -> void:
	if _is_triggered:
		return
	current_hp -= amount
	VisualBuilder.flash_node_meshes(_visual_root, 0.08)
	if current_hp <= 0.0:
		_trigger_hazard(impulse)


func _trigger_hazard(impulse: Vector3) -> void:
	if _is_triggered:
		return
	_is_triggered = true

	var origin: Vector3 = global_position
	var tree: SceneTree = get_tree()
	match hazard_type:
		HazardType.POWDER_CACHE:
			_detonate_powder_cache(tree, origin)
		HazardType.LOG_TRAP:
			_release_rolling_logs(tree, origin, impulse)
		HazardType.GATE_BARRICADE:
			_shatter_barricade(tree, origin)

	if tree != null:
		var cores: Array[Node] = tree.get_nodes_in_group("player_core")
		if not cores.is_empty() and is_instance_valid(cores[0]) and cores[0].has_method("register_destruction_credit"):
			cores[0].call("register_destruction_credit", 2)
	EventBus.camp_destroyed.emit(origin)
	queue_free()


func _detonate_powder_cache(tree: SceneTree, origin: Vector3) -> void:
	EventBus.heavy_impact_audio.emit(1.35, 95.0, "explosion")
	EventBus.request_screen_shake.emit(0.95, 0.36)
	EventBus.spawn_fire_zone.emit(origin, 5.2, 5.0, 14.0)
	EventBus.world_event_toast.emit("PULVER-DETONATION!", "Sprengfasser in Kettenreaktion!", Color(1.0, 0.56, 0.20, 1.0))

	if tree != null:
		if is_instance_valid(tree.current_scene):
			VisualBuilder.spawn_burst_particles(tree.current_scene, origin + Vector3(0.0, 0.9, 0.0), Color(1.0, 0.45, 0.12, 1.0), 22, 11.0, 0.32)
		var rad_sq: float = 11.5 * 11.5
		for node: Node in tree.get_nodes_in_group("enemies"):
			if not is_instance_valid(node):
				continue
			var enemy: BaseEnemy = node as BaseEnemy
			if enemy == null:
				continue
			var diff: Vector3 = Vector3(enemy.global_position.x - origin.x, 0.0, enemy.global_position.z - origin.z)
			var dsq: float = diff.length_squared()
			if dsq <= rad_sq:
				var push: Vector3 = diff.normalized() * 14.0 if dsq > 0.01 else Vector3.FORWARD * 14.0
				enemy.take_damage(88.0, push, true)
		for bnode: Node in tree.get_nodes_in_group("bosses"):
			if not is_instance_valid(bnode) or not bnode.has_method("take_damage"):
				continue
			var b3: Node3D = bnode as Node3D
			if b3 != null and b3.global_position.distance_squared_to(origin) <= rad_sq:
				b3.call("take_damage", 95.0, Vector3.ZERO, true)
		for hnode: Node in tree.get_nodes_in_group("destructible_camps"):
			if hnode == self or not is_instance_valid(hnode) or not hnode.has_method("take_damage"):
				continue
			var h3: Node3D = hnode as Node3D
			if h3 != null and h3.global_position.distance_squared_to(origin) <= rad_sq:
				h3.call("take_damage", 45.0, Vector3.ZERO, true)


func _release_rolling_logs(tree: SceneTree, origin: Vector3, impulse: Vector3) -> void:
	EventBus.heavy_impact_audio.emit(1.15, 70.0, "wood")
	EventBus.request_screen_shake.emit(0.55, 0.24)
	EventBus.world_event_toast.emit("BAUMSTAMM-LAWINE!", "Rollende Staemme fegen das Feld frei!", Color(0.86, 0.68, 0.36, 1.0))

	var dir: Vector3 = Vector3(impulse.x, 0.0, impulse.z)
	if dir.length_squared() < 0.04 and tree != null:
		var cores: Array[Node] = tree.get_nodes_in_group("player_core")
		if not cores.is_empty() and is_instance_valid(cores[0]):
			var c3: Node3D = cores[0] as Node3D
			if c3 != null:
				dir = Vector3(origin.x - c3.global_position.x, 0.0, origin.z - c3.global_position.z)
	if dir.length_squared() < 0.04:
		dir = Vector3.FORWARD

	var parent_node: Node = get_parent()
	if parent_node != null:
		var runner: RollingLogRunner = RollingLogRunner.new()
		parent_node.add_child(runner)
		runner.configure(origin, dir.normalized())

	_drop_parts_and_shards(origin, LOG_DROP_PATHS, 2, 16)


func _shatter_barricade(tree: SceneTree, origin: Vector3) -> void:
	EventBus.heavy_impact_audio.emit(1.2, 75.0, "wood")
	EventBus.request_screen_shake.emit(0.45, 0.20)
	if tree != null and is_instance_valid(tree.current_scene):
		VisualBuilder.spawn_burst_particles(tree.current_scene, origin + Vector3(0.0, 0.8, 0.0), VisualBuilder.COL_OAK, 16, 8.0, 0.24)
	_drop_parts_and_shards(origin, BARRICADE_DROP_PATHS, 2, 24)


func _drop_parts_and_shards(origin: Vector3, paths: Array[String], part_count: int, xp_total: int) -> void:
	EventBus.spawn_rune_shard.emit(origin + Vector3(0.0, 0.6, 0.0), xp_total)
	if paths.is_empty():
		return
	for i: int in range(part_count):
		var chosen: String = paths[(i + randi()) % paths.size()]
		var part_res: PartData = load(chosen) as PartData
		if part_res == null:
			continue
		var ang: float = randf() * TAU
		var launch: Vector3 = Vector3(cos(ang), 0.0, sin(ang)) * randf_range(3.0, 5.2)
		EventBus.spawn_loose_part.emit(part_res, origin + Vector3(0.0, 0.6, 0.0), launch)

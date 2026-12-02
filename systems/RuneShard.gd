class_name RuneShard
extends Area3D

## Runen-Splitter (XP/Waehrung), die vom Kern automatisch magnetisch eingesammelt werden.

const LAYER_PICKUPS: int = 128
const BASE_MAGNET_RANGE: float = 7.0
const ACTIVE_MAGNET_RANGE: float = 13.5
const PULL_SPEED: float = 22.0
const COLLECT_DISTANCE: float = 1.15
const HOVER_HEIGHT: float = 0.55

var value: int = 5
var _velocity: Vector3 = Vector3.ZERO
var _age: float = 0.0
var _visual: MeshInstance3D = null
var _spawn_pos: Vector3 = Vector3.ZERO


func configure(world_pos: Vector3, shard_value: int, launch_vel: Vector3) -> void:
	_spawn_pos = world_pos
	value = shard_value
	_velocity = launch_vel


func _ready() -> void:
	var gy: float = MedievalLevelBuilder.get_ground_y(get_tree(), _spawn_pos.x, _spawn_pos.z)
	global_position = Vector3(_spawn_pos.x, gy + HOVER_HEIGHT, _spawn_pos.z)
	add_to_group("rune_shards")
	collision_layer = LAYER_PICKUPS
	collision_mask = 0
	monitoring = false
	monitorable = true

	var col: CollisionShape3D = CollisionShape3D.new()
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = 0.45
	col.shape = sphere
	add_child(col)

	_visual = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.32, 0.48, 0.32)
	_visual.mesh = box
	_visual.material_override = VisualBuilder.make_material(VisualBuilder.COL_RUNE_BLUE, 2.0, 0.15, 0.25)
	_visual.rotation_degrees = Vector3(25.0, 0.0, 25.0)
	add_child(_visual)


func _physics_process(delta: float) -> void:
	_age += delta
	if _visual != null:
		_visual.rotate_y(delta * 3.0)
		_visual.position.y = sin(_age * 4.5) * 0.12

	if _velocity.length_squared() > 0.05:
		global_position += _velocity * delta
		_velocity = _velocity.lerp(Vector3.ZERO, minf(delta * 7.0, 1.0))
	global_position.y = MedievalLevelBuilder.get_ground_y(get_tree(), global_position.x, global_position.z) + HOVER_HEIGHT

	var core: Node3D = _find_core()
	if core == null:
		return

	var to_core: Vector3 = Vector3(core.global_position.x - global_position.x, 0.0, core.global_position.z - global_position.z)
	var dist: float = to_core.length()
	var pull_range: float = ACTIVE_MAGNET_RANGE if Input.is_action_pressed("magnet_pull") else BASE_MAGNET_RANGE

	if dist <= COLLECT_DISTANCE:
		if core.has_method("collect_rune_shard"):
			core.call("collect_rune_shard", value)
		else:
			EventBus.xp_gained.emit(value, value)
		VisualBuilder.spawn_burst_particles(get_parent(), global_position, VisualBuilder.COL_RUNE_BLUE, 6, 4.0, 0.14)
		queue_free()
		return

	if dist <= pull_range and _age > 0.18:
		var dir: Vector3 = to_core.normalized()
		global_position += dir * PULL_SPEED * delta


func _find_core() -> Node3D:
	var cores: Array[Node] = get_tree().get_nodes_in_group("player_core")
	if cores.is_empty():
		return null
	return cores[0] as Node3D

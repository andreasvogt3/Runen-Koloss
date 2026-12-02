class_name FireZone
extends Area3D

## Brennende Bodenflaeche durch Pechkessel oder Tribok-Einschlaege. Entzuendet Gegner und Holz-Teile.

const LAYER_WORLD: int = 1
const LAYER_ATTACHED_PARTS: int = 4
const LAYER_ENEMIES: int = 16
const TICK_INTERVAL: float = 0.35
const IGNITE_DURATION: float = 8.0

var radius: float = 3.2
var duration: float = 4.5
var dps: float = 14.0

var _elapsed: float = 0.0
var _tick_timer: float = 0.0
var _disc_mat: StandardMaterial3D = null
var _spawn_pos: Vector3 = Vector3.ZERO


func configure(world_pos: Vector3, zone_radius: float, zone_duration: float, zone_dps: float) -> void:
	_spawn_pos = world_pos
	radius = zone_radius
	duration = zone_duration
	dps = zone_dps


func _ready() -> void:
	var gy: float = MedievalLevelBuilder.get_ground_y(get_tree(), _spawn_pos.x, _spawn_pos.z)
	global_position = Vector3(_spawn_pos.x, gy + 0.08, _spawn_pos.z)
	monitoring = true
	monitorable = false
	collision_layer = 0
	collision_mask = LAYER_WORLD | LAYER_ATTACHED_PARTS | LAYER_ENEMIES

	var col: CollisionShape3D = CollisionShape3D.new()
	var cyl_shape: CylinderShape3D = CylinderShape3D.new()
	cyl_shape.radius = radius
	cyl_shape.height = 1.6
	col.shape = cyl_shape
	add_child(col)

	var disc: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 0.06
	cyl.radial_segments = 24
	disc.mesh = cyl
	_disc_mat = VisualBuilder.make_material(VisualBuilder.COL_FIRE_ORANGE, 1.8, 0.0, 0.4, 0.52)
	disc.material_override = _disc_mat
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(disc)

	var flames: CPUParticles3D = CPUParticles3D.new()
	flames.amount = 22
	flames.lifetime = 0.65
	flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	flames.emission_sphere_radius = radius * 0.72
	flames.direction = Vector3.UP
	flames.spread = 18.0
	flames.initial_velocity_min = 2.0
	flames.initial_velocity_max = 4.5
	flames.gravity = Vector3(0.0, 2.5, 0.0)
	flames.scale_amount_min = 0.16
	flames.scale_amount_max = 0.34
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3.ONE
	box.material = VisualBuilder.make_material(VisualBuilder.COL_FIRE_ORANGE, 2.2, 0.0, 0.4)
	flames.mesh = box
	add_child(flames)


func _physics_process(delta: float) -> void:
	_elapsed += delta
	_tick_timer += delta

	if _elapsed >= duration:
		queue_free()
		return

	if _disc_mat != null:
		var fade: float = clampf(1.0 - (_elapsed / duration), 0.0, 1.0)
		_disc_mat.albedo_color.a = 0.52 * fade

	if _tick_timer >= TICK_INTERVAL:
		_tick_timer = 0.0
		_apply_fire_tick()


func _apply_fire_tick() -> void:
	for body: Node3D in get_overlapping_bodies():
		if body.is_in_group("enemies") and body.has_method("take_damage"):
			body.call("take_damage", dps * TICK_INTERVAL, Vector3.ZERO, true)
		elif body.is_in_group("world_hazards") and body.has_method("take_damage"):
			var htype_val: Variant = body.get("hazard_type")
			if htype_val is int and (htype_val as int) == 0:
				body.call("take_damage", 35.0, Vector3.ZERO, true)

	for area: Area3D in get_overlapping_areas():
		var part_node: Node = area.get_parent()
		if part_node != null and part_node.has_method("is_attached") and part_node.call("is_attached") as bool:
			if part_node.has_method("ignite"):
				part_node.call("ignite", IGNITE_DURATION)

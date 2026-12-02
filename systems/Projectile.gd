class_name Projectile
extends Area3D

## Universelles Projektil fuer Ballisten, Katapulte, Triboke, Feuerpfeile und Belagerungsfelsen.

const LAYER_WORLD: int = 1
const LAYER_PLAYER_CORE: int = 2
const LAYER_ATTACHED_PARTS: int = 4
const LAYER_ENEMIES: int = 16
const LAYER_PLAYER_PROJECTILES: int = 32
const LAYER_ENEMY_PROJECTILES: int = 64

const STRAIGHT_LIFETIME: float = 3.0
const GRAVITY_SCALE_ARC: float = 4.0
const DEFAULT_FIRE_ZONE_DURATION: float = 4.5
const DEFAULT_FIRE_ZONE_DPS: float = 12.0

var is_player_projectile: bool = true
var damage: float = 20.0
var speed: float = 24.0
var knockback_force: float = 6.0
var is_fire: bool = false
var is_arrow: bool = false
var aoe_radius: float = 0.0
var spawns_fire_zone: bool = false
var arc_height: float = 0.0
var projectile_color: Color = VisualBuilder.COL_GOLD

var _direction: Vector3 = Vector3.FORWARD
var _start_pos: Vector3 = Vector3.ZERO
var _target_pos: Vector3 = Vector3.ZERO
var _flight_duration: float = 1.0
var _elapsed: float = 0.0
var _has_impacted: bool = false
var _warning_ring: MeshInstance3D = null


func configure(config: Dictionary) -> void:
	is_player_projectile = config.get("is_player", true) as bool
	damage = config.get("damage", 20.0) as float
	speed = maxf(config.get("speed", 24.0) as float, 2.0)
	knockback_force = config.get("knockback", 6.0) as float
	is_fire = config.get("is_fire", false) as bool
	is_arrow = config.get("is_arrow", false) as bool
	aoe_radius = config.get("aoe_radius", 0.0) as float
	spawns_fire_zone = config.get("spawns_fire_zone", false) as bool
	arc_height = config.get("arc_height", 0.0) as float
	projectile_color = config.get("color", VisualBuilder.COL_GOLD) as Color

	_start_pos = config.get("origin", Vector3.ZERO) as Vector3
	_target_pos = config.get("target_pos", _start_pos + Vector3.FORWARD * 10.0) as Vector3
	var flat_delta: Vector3 = Vector3(_target_pos.x - _start_pos.x, 0.0, _target_pos.z - _start_pos.z)
	if flat_delta.length_squared() < 0.01:
		flat_delta = Vector3.FORWARD
	_direction = flat_delta.normalized()
	_flight_duration = clampf(flat_delta.length() / speed, 0.25, 2.6)


func _ready() -> void:
	global_position = _start_pos
	monitoring = true
	monitorable = false

	if is_player_projectile:
		add_to_group("player_projectiles")
		collision_layer = LAYER_PLAYER_PROJECTILES
		collision_mask = LAYER_WORLD | LAYER_ENEMIES
	else:
		add_to_group("enemy_projectiles")
		collision_layer = LAYER_ENEMY_PROJECTILES
		collision_mask = LAYER_PLAYER_CORE | LAYER_ATTACHED_PARTS

	var col: CollisionShape3D = CollisionShape3D.new()
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = 0.42 if aoe_radius > 0.0 else 0.25
	col.shape = sphere
	add_child(col)

	_build_visual()
	if arc_height > 0.0 and not is_player_projectile:
		_spawn_warning_ring()

	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)


func _build_visual() -> void:
	var visual: Node3D = Node3D.new()
	add_child(visual)

	if aoe_radius > 0.0:
		var boulder: MeshInstance3D = MeshInstance3D.new()
		var sm: SphereMesh = SphereMesh.new()
		sm.radius = 0.42
		sm.height = 0.84
		sm.radial_segments = 8
		sm.rings = 6
		boulder.mesh = sm
		var mat_color: Color = VisualBuilder.COL_FIRE_ORANGE if is_fire else projectile_color
		boulder.material_override = VisualBuilder.make_material(mat_color, 1.4 if is_fire else 0.0, 0.1, 0.75)
		visual.add_child(boulder)
	else:
		var shaft: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(0.11, 0.11, 0.75)
		shaft.mesh = bm
		shaft.material_override = VisualBuilder.make_material(projectile_color, 0.3, 0.2, 0.6)
		visual.add_child(shaft)

		if is_fire:
			var tip: MeshInstance3D = MeshInstance3D.new()
			var tip_sphere: SphereMesh = SphereMesh.new()
			tip_sphere.radius = 0.14
			tip_sphere.height = 0.28
			tip.mesh = tip_sphere
			tip.position = Vector3(0.0, 0.0, -0.38)
			tip.material_override = VisualBuilder.make_material(VisualBuilder.COL_FIRE_ORANGE, 2.2, 0.0, 0.3)
			visual.add_child(tip)

		look_at(_start_pos + _direction, Vector3.UP)


func _spawn_warning_ring() -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var ring: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = aoe_radius
	cyl.bottom_radius = aoe_radius
	cyl.height = 0.05
	cyl.radial_segments = 24
	ring.mesh = cyl
	ring.material_override = VisualBuilder.make_material(VisualBuilder.COL_CRIMSON, 1.1, 0.0, 0.5, 0.28)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent_node.add_child(ring)
	var gy: float = MedievalLevelBuilder.get_ground_y(get_tree(), _target_pos.x, _target_pos.z)
	ring.global_position = Vector3(_target_pos.x, gy + 0.14, _target_pos.z)
	_warning_ring = ring


func _physics_process(delta: float) -> void:
	if _has_impacted:
		return
	_elapsed += delta

	if arc_height > 0.0:
		var t: float = clampf(_elapsed / _flight_duration, 0.0, 1.0)
		var pos: Vector3 = _start_pos.lerp(_target_pos, t)
		pos.y += sin(t * PI) * arc_height
		global_position = pos
		if t >= 1.0:
			var gy: float = MedievalLevelBuilder.get_ground_y(get_tree(), _target_pos.x, _target_pos.z)
			_detonate(Vector3(_target_pos.x, gy + 0.35, _target_pos.z))
	else:
		global_position += _direction * speed * delta
		if _elapsed >= STRAIGHT_LIFETIME:
			_cleanup_and_free()


func _on_area_entered(area: Area3D) -> void:
	if _has_impacted or arc_height > 0.0:
		return
	var owner_node: Node = area.get_parent()
	if owner_node == null:
		return
	if is_player_projectile:
		if owner_node.has_method("take_damage") and owner_node.is_in_group("destructible_camps"):
			owner_node.call("take_damage", damage)
			_impact_straight(global_position)
	else:
		if owner_node.has_method("is_attached") and owner_node.call("is_attached") as bool:
			owner_node.call("take_damage", damage, is_fire, is_arrow)
			_impact_straight(global_position)


func _on_body_entered(body: Node3D) -> void:
	if _has_impacted or arc_height > 0.0:
		return
	if is_player_projectile:
		if body.is_in_group("enemies") and body.has_method("take_damage"):
			body.call("take_damage", damage, _direction * knockback_force, is_fire)
			_impact_straight(global_position)
		elif body.is_in_group("destructible_camps") and body.has_method("take_damage"):
			body.call("take_damage", damage)
			_impact_straight(global_position)
	else:
		if body.is_in_group("player_core") and body.has_method("take_damage"):
			body.call("take_damage", damage, _direction * knockback_force)
			_impact_straight(global_position)


func _impact_straight(pos: Vector3) -> void:
	if aoe_radius > 0.0:
		_detonate(pos)
		return
	_has_impacted = true
	var burst_col: Color = VisualBuilder.COL_FIRE_ORANGE if is_fire else projectile_color
	VisualBuilder.spawn_burst_particles(get_parent(), pos, burst_col, 8, 5.0, 0.16)
	_cleanup_and_free()


func _detonate(pos: Vector3) -> void:
	if _has_impacted:
		return
	_has_impacted = true

	var fx_parent: Node = get_parent()
	var burst_col: Color = VisualBuilder.COL_FIRE_ORANGE if is_fire else VisualBuilder.COL_GRANITE
	VisualBuilder.spawn_burst_particles(fx_parent, pos, burst_col, 22, 9.0, 0.26)
	VisualBuilder.spawn_shockwave_ring(fx_parent, pos, aoe_radius, burst_col, 0.4)

	if spawns_fire_zone:
		EventBus.spawn_fire_zone.emit(pos, maxf(aoe_radius * 0.72, 2.5), DEFAULT_FIRE_ZONE_DURATION, DEFAULT_FIRE_ZONE_DPS)

	if is_player_projectile:
		EventBus.request_screen_shake.emit(0.28, 0.18)
		for node: Node in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(node):
				continue
			var enemy: Node3D = node as Node3D
			if enemy == null:
				continue
			var delta_xz: Vector3 = Vector3(enemy.global_position.x - pos.x, 0.0, enemy.global_position.z - pos.z)
			if delta_xz.length() <= aoe_radius and enemy.has_method("take_damage"):
				var kb_dir: Vector3 = delta_xz.normalized() if delta_xz.length_squared() > 0.01 else Vector3.FORWARD
				enemy.call("take_damage", damage, kb_dir * knockback_force, is_fire)
		for node: Node in get_tree().get_nodes_in_group("destructible_camps"):
			if not is_instance_valid(node):
				continue
			var camp: Node3D = node as Node3D
			if camp == null:
				continue
			var camp_dist: float = Vector3(camp.global_position.x - pos.x, 0.0, camp.global_position.z - pos.z).length()
			if camp_dist <= aoe_radius + 1.0 and camp.has_method("take_damage"):
				camp.call("take_damage", damage)
	else:
		EventBus.request_screen_shake.emit(0.35, 0.22)
		for node: Node in get_tree().get_nodes_in_group("attached_parts"):
			if not is_instance_valid(node):
				continue
			var part: Node3D = node as Node3D
			if part == null:
				continue
			var part_dist: float = Vector3(part.global_position.x - pos.x, 0.0, part.global_position.z - pos.z).length()
			if part_dist <= aoe_radius and part.has_method("take_damage"):
				part.call("take_damage", damage, is_fire, is_arrow)
		for node: Node in get_tree().get_nodes_in_group("player_core"):
			if not is_instance_valid(node):
				continue
			var core: Node3D = node as Node3D
			if core == null:
				continue
			var core_delta: Vector3 = Vector3(core.global_position.x - pos.x, 0.0, core.global_position.z - pos.z)
			if core_delta.length() <= aoe_radius and core.has_method("take_damage"):
				var kb_dir: Vector3 = core_delta.normalized() if core_delta.length_squared() > 0.01 else Vector3.FORWARD
				core.call("take_damage", damage * 0.75, kb_dir * knockback_force)

	_cleanup_and_free()


func destroy_as_intercepted() -> void:
	if _has_impacted:
		return
	_has_impacted = true
	VisualBuilder.spawn_burst_particles(get_parent(), global_position, VisualBuilder.COL_RUNE_BLUE, 6, 4.5, 0.14)
	_cleanup_and_free()


func _cleanup_and_free() -> void:
	if _warning_ring != null and is_instance_valid(_warning_ring):
		_warning_ring.queue_free()
	queue_free()


func _exit_tree() -> void:
	if _warning_ring != null and is_instance_valid(_warning_ring):
		_warning_ring.queue_free()

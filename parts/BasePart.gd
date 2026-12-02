class_name BasePart
extends Node3D

## Repraesentiert ein mittelalterliches Bauteil in den Zustaenden LOOSE, PULLING, ATTACHED und SHRAPNEL.

enum PartState { LOOSE, PULLING, ATTACHED, SHRAPNEL }

const LAYER_WORLD: int = 1
const LAYER_ATTACHED_PARTS: int = 4
const LAYER_LOOSE_PARTS: int = 8
const LAYER_ENEMIES: int = 16
const LAYER_ENEMY_PROJECTILES: int = 64

const LOOSE_GROUND_Y: float = 0.48
const LOOSE_FRICTION: float = 5.5
const PULL_ACCEL: float = 66.0
const PULL_MAX_SPEED: float = 32.0
const SNAP_DISTANCE: float = 0.72
const RAM_COOLDOWN: float = 0.35
const RAM_MIN_SPEED: float = 1.4
const BURN_DPS: float = 2.8
const FIRE_SPREAD_DELAY: float = 1.4
const FIRE_SPREAD_RADIUS: float = 1.9
const SHRAPNEL_SPEED: float = 26.0
const SHRAPNEL_LIFETIME: float = 0.68
const SHRAPNEL_MAX_PIERCE: int = 3
const PITCH_FIRE_ZONE_RADIUS: float = 2.9
const PITCH_FIRE_ZONE_DURATION: float = 4.2
const PITCH_FIRE_ZONE_DPS: float = 13.0

@export var part_data: PartData = null

@onready var visual_root: Node3D = $VisualRoot
@onready var hit_area: Area3D = $HitArea
@onready var fire_visual: Node3D = $FireVisual
@onready var part_weapon: PartWeapon = $PartWeapon

var state: PartState = PartState.LOOSE
var current_hp: float = 50.0
var max_hp_scaled: float = 50.0
var socket_index: int = -1
var is_burning: bool = false

var _loose_velocity: Vector3 = Vector3.ZERO
var _pull_speed: float = 9.0
var _target_socket_node: Node3D = null
var _socket_manager: Node = null
var _core_ref: Node3D = null

var _shrapnel_dir: Vector3 = Vector3.FORWARD
var _shrapnel_timer: float = 0.0
var _shrapnel_damage_mult: float = 1.0
var _shrapnel_hits: int = 0
var _shrapnel_hit_ids: Array[int] = []

var _burn_time_remaining: float = 0.0
var _burn_spread_timer: float = 0.0
var _magnet_lockout_timer: float = 0.0
var _bob_phase: float = 0.0
var _ram_cooldowns: Dictionary = {}
var _fire_particles: CPUParticles3D = null
var _loose_ring: MeshInstance3D = null
var _pull_tether: MeshInstance3D = null
var _spin_pivot: Node3D = null
var _is_destroyed: bool = false


func setup(data: PartData, initial_state: PartState = PartState.LOOSE, launch_vel: Vector3 = Vector3.ZERO) -> void:
	part_data = data
	state = initial_state
	_loose_velocity = launch_vel
	if is_inside_tree():
		_initialize_from_data()


func _ready() -> void:
	_bob_phase = randf() * TAU
	_build_fire_particles()
	_build_pull_tether()
	if part_data != null:
		_initialize_from_data()


func _initialize_from_data() -> void:
	for child: Node in visual_root.get_children():
		child.queue_free()

	max_hp_scaled = part_data.max_hp
	current_hp = max_hp_scaled
	var turret_pivot: Node3D = VisualBuilder.build_part_visual(visual_root, part_data)
	_spin_pivot = turret_pivot if part_data.mesh_type == PartData.MeshType.WINDMILL_BLADE else null
	part_weapon.setup(part_data, turret_pivot, self)
	_build_loose_indicator()
	_apply_state_collision()


func upgrade_to_data(new_data: PartData, hp_mult: float = 1.0) -> void:
	part_data = new_data
	is_burning = false
	_burn_time_remaining = 0.0
	if _fire_particles != null:
		_fire_particles.emitting = false
	for child: Node in visual_root.get_children():
		child.queue_free()
	max_hp_scaled = part_data.max_hp * hp_mult
	current_hp = max_hp_scaled
	var turret_pivot: Node3D = VisualBuilder.build_part_visual(visual_root, part_data)
	part_weapon.setup(part_data, turret_pivot, self)
	play_attach_squash_and_stretch()


func _build_fire_particles() -> void:
	_fire_particles = CPUParticles3D.new()
	_fire_particles.amount = 12
	_fire_particles.lifetime = 0.48
	_fire_particles.emitting = false
	_fire_particles.direction = Vector3.UP
	_fire_particles.spread = 28.0
	_fire_particles.initial_velocity_min = 2.0
	_fire_particles.initial_velocity_max = 4.2
	_fire_particles.gravity = Vector3(0.0, 2.0, 0.0)
	_fire_particles.scale_amount_min = 0.14
	_fire_particles.scale_amount_max = 0.28
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3.ONE
	box.material = VisualBuilder.make_material(VisualBuilder.COL_FIRE_ORANGE, 2.2, 0.0, 0.4)
	_fire_particles.mesh = box
	fire_visual.add_child(_fire_particles)


func _build_pull_tether() -> void:
	_pull_tether = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.09, 0.09, 1.0)
	_pull_tether.mesh = box
	_pull_tether.material_override = MedievalMaterials.get_material(MedievalMaterials.MatType.RUNE_GLOW)
	_pull_tether.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pull_tether.visible = false
	_pull_tether.top_level = true
	add_child(_pull_tether)


func _build_loose_indicator() -> void:
	if _loose_ring != null and is_instance_valid(_loose_ring):
		_loose_ring.queue_free()
	_loose_ring = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.62
	cyl.bottom_radius = 0.62
	cyl.height = 0.04
	cyl.radial_segments = 16
	_loose_ring.mesh = cyl
	_loose_ring.material_override = VisualBuilder.make_material(VisualBuilder.COL_RUNE_BLUE, 1.3, 0.0, 0.4, 0.35)
	_loose_ring.position = Vector3(0.0, -0.38, 0.0)
	_loose_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_loose_ring)
	_loose_ring.visible = (state == PartState.LOOSE)


func _apply_state_collision() -> void:
	remove_from_group("loose_parts")
	remove_from_group("attached_parts")

	match state:
		PartState.LOOSE:
			add_to_group("loose_parts")
			hit_area.collision_layer = LAYER_LOOSE_PARTS
			hit_area.collision_mask = 0
			hit_area.monitoring = false
			hit_area.monitorable = true
			if _loose_ring != null:
				_loose_ring.visible = true
			if _pull_tether != null:
				_pull_tether.visible = false
		PartState.PULLING:
			hit_area.collision_layer = 0
			hit_area.collision_mask = 0
			hit_area.monitoring = false
			hit_area.monitorable = false
			if _loose_ring != null:
				_loose_ring.visible = false
			if _pull_tether != null:
				_pull_tether.visible = true
		PartState.ATTACHED:
			add_to_group("attached_parts")
			hit_area.collision_layer = LAYER_ATTACHED_PARTS
			hit_area.collision_mask = LAYER_WORLD | LAYER_ENEMIES | LAYER_ENEMY_PROJECTILES
			hit_area.monitoring = true
			hit_area.monitorable = true
			if _loose_ring != null:
				_loose_ring.visible = false
			if _pull_tether != null:
				_pull_tether.visible = false
		PartState.SHRAPNEL:
			hit_area.collision_layer = 0
			hit_area.collision_mask = LAYER_WORLD | LAYER_ENEMIES
			hit_area.monitoring = true
			hit_area.monitorable = false
			if _loose_ring != null:
				_loose_ring.visible = false
			if _pull_tether != null:
				_pull_tether.visible = false


func is_attached() -> bool:
	return state == PartState.ATTACHED


func can_be_magnet_pulled() -> bool:
	return state == PartState.LOOSE and _magnet_lockout_timer <= 0.0


func start_pull(target_socket: Node3D, sock_idx: int, manager: Node, core: Node3D) -> void:
	if state != PartState.LOOSE:
		return
	state = PartState.PULLING
	_target_socket_node = target_socket
	socket_index = sock_idx
	_socket_manager = manager
	_core_ref = core
	_pull_speed = 11.0
	_apply_state_collision()


func cancel_pull_to_loose() -> void:
	if state != PartState.PULLING:
		return
	state = PartState.LOOSE
	socket_index = -1
	_target_socket_node = null
	_socket_manager = null
	_apply_state_collision()


func mark_attached(sock_idx: int, manager: Node, core: Node3D, hp_mult: float) -> void:
	state = PartState.ATTACHED
	socket_index = sock_idx
	_socket_manager = manager
	_core_ref = core
	_target_socket_node = null
	if part_data != null:
		var ratio: float = current_hp / maxf(max_hp_scaled, 1.0)
		max_hp_scaled = part_data.max_hp * hp_mult
		current_hp = max_hp_scaled * ratio
	_apply_state_collision()
	play_attach_squash_and_stretch()


func play_attach_squash_and_stretch() -> void:
	visual_root.scale = Vector3(1.42, 0.58, 1.42)
	var tween: Tween = create_tween()
	tween.tween_property(visual_root, "scale", Vector3(0.84, 1.24, 0.84), 0.11).set_ease(Tween.EASE_OUT)
	tween.tween_property(visual_root, "scale", Vector3.ONE, 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func launch_as_shrapnel(direction: Vector3, damage_mult: float) -> void:
	state = PartState.SHRAPNEL
	socket_index = -1
	_target_socket_node = null
	_shrapnel_dir = Vector3(direction.x, 0.0, direction.z).normalized()
	if _shrapnel_dir.length_squared() < 0.01:
		_shrapnel_dir = Vector3.FORWARD
	_shrapnel_timer = 0.0
	_shrapnel_damage_mult = damage_mult
	_shrapnel_hits = 0
	_shrapnel_hit_ids.clear()
	_apply_state_collision()


func ignite(duration: float = 8.0) -> void:
	if part_data == null or not part_data.is_flammable or state != PartState.ATTACHED:
		return
	var was_burning: bool = is_burning
	is_burning = true
	_burn_time_remaining = maxf(_burn_time_remaining, duration)
	if _fire_particles != null:
		_fire_particles.emitting = true
	if not was_burning:
		EventBus.part_burn_state_changed.emit(self, true)


func apply_hp_bonus(hp_mult: float, heal_fraction: float) -> void:
	if part_data == null:
		return
	var old_max: float = max_hp_scaled
	max_hp_scaled = part_data.max_hp * hp_mult
	var delta_hp: float = maxf(max_hp_scaled - old_max, 0.0)
	current_hp = minf(current_hp + delta_hp + max_hp_scaled * heal_fraction, max_hp_scaled)


func take_damage(amount: float, is_fire: bool = false, is_arrow: bool = false) -> void:
	if _is_destroyed or state != PartState.ATTACHED or part_data == null:
		return

	var overload_lvl: int = _get_core_overload_level()
	if part_data.category == PartData.PartCategory.STONE and (is_fire or is_arrow):
		VisualBuilder.spawn_burst_particles(get_parent(), global_position, VisualBuilder.COL_GRANITE, 5, 4.5, 0.12)
		if overload_lvl < 2 or is_fire:
			return
		amount *= 0.25

	if is_fire and part_data.is_flammable:
		ignite(8.5)

	var dmg_mult: float = 1.0
	if is_fire or is_arrow:
		dmg_mult = 1.35 if overload_lvl >= 2 else (1.15 if overload_lvl == 1 else 1.0)
	current_hp -= amount * dmg_mult
	VisualBuilder.flash_node_meshes(visual_root, 0.08)

	if current_hp <= 0.0:
		_shatter()


func _get_core_overload_level() -> int:
	if _core_ref != null and is_instance_valid(_core_ref) and _core_ref.has_method("get_overload_level"):
		return int(_core_ref.call("get_overload_level"))
	return 0


func _shatter() -> void:
	if _is_destroyed:
		return
	_is_destroyed = true

	var fx_parent: Node = get_tree().current_scene if get_tree() != null else get_parent()
	var burst_color: Color = part_data.color if part_data != null else VisualBuilder.COL_OAK
	VisualBuilder.spawn_burst_particles(fx_parent, global_position, burst_color, 16, 7.5, 0.22)

	if part_data != null and part_data.causes_burn:
		EventBus.spawn_fire_zone.emit(global_position, PITCH_FIRE_ZONE_RADIUS, PITCH_FIRE_ZONE_DURATION, PITCH_FIRE_ZONE_DPS)
	if part_data != null and part_data.explodes_on_destroy:
		_detonate_powder_barrel()

	if _socket_manager != null and _socket_manager.has_method("detach_part"):
		_socket_manager.call("detach_part", self)

	if is_burning:
		is_burning = false
		EventBus.part_burn_state_changed.emit(self, false)

	EventBus.part_detached.emit(self, part_data, socket_index)
	queue_free()


func _physics_process(delta: float) -> void:
	if _is_destroyed:
		return

	match state:
		PartState.LOOSE:
			_process_loose(delta)
		PartState.PULLING:
			_process_pulling(delta)
		PartState.ATTACHED:
			_process_attached(delta)
		PartState.SHRAPNEL:
			_process_shrapnel(delta)


func _process_loose(delta: float) -> void:
	_bob_phase += delta * 2.8
	_magnet_lockout_timer = maxf(_magnet_lockout_timer - delta, 0.0)
	if _loose_ring != null and is_instance_valid(_loose_ring):
		_loose_ring.visible = _magnet_lockout_timer <= 0.0
	if _loose_velocity.length_squared() > 0.01:
		global_position += _loose_velocity * delta
		_loose_velocity = _loose_velocity.lerp(Vector3.ZERO, minf(delta * LOOSE_FRICTION, 1.0))
	var gy: float = MedievalLevelBuilder.get_ground_y(get_tree(), global_position.x, global_position.z)
	global_position.y = gy + LOOSE_GROUND_Y + sin(_bob_phase) * 0.08
	visual_root.rotate_y(delta * 0.85)


func _process_pulling(delta: float) -> void:
	if _target_socket_node == null or not is_instance_valid(_target_socket_node) or _socket_manager == null:
		cancel_pull_to_loose()
		return

	_pull_speed = minf(_pull_speed + PULL_ACCEL * delta, PULL_MAX_SPEED)
	var target_pos: Vector3 = _target_socket_node.global_position
	var to_target: Vector3 = target_pos - global_position
	var dist: float = to_target.length()

	if dist <= SNAP_DISTANCE or dist <= _pull_speed * delta:
		var ok: bool = false
		if _socket_manager.has_method("attach_part_to_socket"):
			ok = _socket_manager.call("attach_part_to_socket", self, socket_index) as bool
		if not ok:
			cancel_pull_to_loose()
		return

	var dir: Vector3 = to_target.normalized()
	var swirl_strength: float = clampf((dist - 1.4) / 6.0, 0.0, 0.42)
	var tangent: Vector3 = Vector3(-dir.z, 0.0, dir.x)
	var desired_pos: Vector3 = global_position + (dir + tangent * swirl_strength).normalized() * _pull_speed * delta
	var ground_y: float = MedievalLevelBuilder.get_ground_y(get_tree(), desired_pos.x, desired_pos.z)
	var arc_lift: float = clampf((dist - 0.8) * 0.22, 0.0, 1.45)
	desired_pos.y = maxf(lerpf(global_position.y, target_pos.y + arc_lift, minf(delta * 12.0, 1.0)), ground_y + 0.45)
	global_position = desired_pos
	visual_root.rotate_y(delta * 7.5)
	if _pull_tether != null and is_instance_valid(_pull_tether) and dist > 0.15:
		_pull_tether.visible = true
		_pull_tether.global_position = (global_position + target_pos) * 0.5
		_pull_tether.look_at(target_pos, Vector3.UP)
		_pull_tether.scale = Vector3(1.0, 1.0, dist)


func _process_attached(delta: float) -> void:
	if _spin_pivot != null and is_instance_valid(_spin_pivot):
		_spin_pivot.rotate_z(delta * 5.2)
	_tick_ram_cooldowns(delta)
	_process_ramming()

	if is_burning:
		var overload_lvl: int = _get_core_overload_level()
		var spread_delay: float = FIRE_SPREAD_DELAY * (0.50 if overload_lvl >= 1 else 1.0)
		_burn_time_remaining -= delta
		_burn_spread_timer += delta
		take_damage(BURN_DPS * delta * (1.25 if overload_lvl >= 2 else 1.0), false, false)
		if _is_destroyed:
			return
		if _burn_spread_timer >= spread_delay:
			_burn_spread_timer = 0.0
			_spread_fire_to_neighbors()
		if _burn_time_remaining <= 0.0:
			is_burning = false
			if _fire_particles != null:
				_fire_particles.emitting = false
			EventBus.part_burn_state_changed.emit(self, false)


func _tick_ram_cooldowns(delta: float) -> void:
	if _ram_cooldowns.is_empty():
		return
	var keys_to_erase: Array[int] = []
	for key: Variant in _ram_cooldowns.keys():
		var enemy_id: int = key as int
		var rem: float = (_ram_cooldowns[enemy_id] as float) - delta
		if rem <= 0.0:
			keys_to_erase.append(enemy_id)
		else:
			_ram_cooldowns[enemy_id] = rem
	for enemy_id: int in keys_to_erase:
		_ram_cooldowns.erase(enemy_id)


func _process_ramming() -> void:
	if part_data == null or _core_ref == null or not is_instance_valid(_core_ref):
		return
	var core_vel: Vector3 = Vector3.ZERO
	if "velocity" in _core_ref:
		core_vel = _core_ref.get("velocity") as Vector3
	var speed: float = Vector2(core_vel.x, core_vel.z).length()
	if speed < RAM_MIN_SPEED:
		return

	var ram_mult: float = 1.0
	var iron_maiden_active: bool = false
	var synergy_nodes: Array[Node] = get_tree().get_nodes_in_group("synergy_manager")
	if not synergy_nodes.is_empty():
		if synergy_nodes[0].has_method("get_ram_damage_multiplier"):
			ram_mult = synergy_nodes[0].call("get_ram_damage_multiplier") as float
		if synergy_nodes[0].has_method("has_iron_maiden"):
			iron_maiden_active = synergy_nodes[0].call("has_iron_maiden") as bool

	var speed_factor: float = clampf(speed / 7.5, 0.65, 2.2)
	var final_dmg: float = part_data.contact_damage * speed_factor * ram_mult
	var is_fire_hit: bool = is_burning or part_data.causes_burn

	for body: Node3D in hit_area.get_overlapping_bodies():
		if body.is_in_group("enemies") and body.has_method("take_damage"):
			var id: int = body.get_instance_id()
			if _ram_cooldowns.has(id):
				continue
			_ram_cooldowns[id] = RAM_COOLDOWN
			var kb_dir: Vector3 = Vector3(body.global_position.x - global_position.x, 0.0, body.global_position.z - global_position.z)
			if kb_dir.length_squared() < 0.01:
				kb_dir = Vector3.FORWARD
			else:
				kb_dir = kb_dir.normalized()
			var hit_dmg: float = final_dmg
			if body.is_in_group("bosses"):
				hit_dmg *= part_data.structure_boss_damage_mult
			if iron_maiden_active and part_data.mesh_type == PartData.MeshType.SPEAR_BARRICADE:
				hit_dmg *= 1.5
				if body.has_method("apply_impale"):
					body.call("apply_impale", 0.85)
				if _core_ref.has_method("add_temp_armor"):
					_core_ref.call("add_temp_armor", 12.0, 6.0)
				VisualBuilder.spawn_burst_particles(get_tree().current_scene, body.global_position + Vector3(0.0, 0.6, 0.0), VisualBuilder.COL_GOLD, 8, 5.5, 0.16)
			body.call("take_damage", hit_dmg, kb_dir * (8.0 + speed * 0.6), is_fire_hit)
			if part_data.causes_burn:
				EventBus.spawn_fire_zone.emit(body.global_position, PITCH_FIRE_ZONE_RADIUS * 0.85, PITCH_FIRE_ZONE_DURATION, PITCH_FIRE_ZONE_DPS)
				_spread_fire_to_neighbors()
			if ram_mult >= 2.5:
				EventBus.request_hit_stop.emit(0.04)
				EventBus.request_screen_shake.emit(0.28, 0.14)

		elif body.is_in_group("destructible_camps") and body.has_method("take_damage"):
			var camp_id: int = body.get_instance_id()
			if _ram_cooldowns.has(camp_id):
				continue
			_ram_cooldowns[camp_id] = RAM_COOLDOWN
			body.call("take_damage", final_dmg * part_data.structure_boss_damage_mult)


func _spread_fire_to_neighbors() -> void:
	var spread_rad: float = FIRE_SPREAD_RADIUS * (1.35 if _get_core_overload_level() >= 1 else 1.0)
	for node: Node in get_tree().get_nodes_in_group("attached_parts"):
		if not is_instance_valid(node):
			continue
		var other: BasePart = node as BasePart
		if other == null or other == self:
			continue
		if other.part_data == null or not other.part_data.is_flammable:
			continue
		if global_position.distance_to(other.global_position) <= spread_rad:
			other.ignite(7.5)


func _process_shrapnel(delta: float) -> void:
	_shrapnel_timer += delta
	global_position += _shrapnel_dir * SHRAPNEL_SPEED * delta
	global_position.y = MedievalLevelBuilder.get_ground_y(get_tree(), global_position.x, global_position.z) + 0.58
	visual_root.rotate_y(delta * 14.0)
	visual_root.rotate_x(delta * 9.0)

	var base_dmg: float = part_data.shrapnel_damage if part_data != null else 30.0
	var weight_mult: float = 1.0 + (part_data.weight * 0.045 if part_data != null else 0.0)
	var dmg: float = base_dmg * weight_mult * _shrapnel_damage_mult
	var is_fire_hit: bool = is_burning or (part_data != null and part_data.causes_burn)
	var is_stone: bool = part_data != null and part_data.category == PartData.PartCategory.STONE
	var is_barrel: bool = part_data != null and part_data.explodes_on_destroy

	for body: Node3D in hit_area.get_overlapping_bodies():
		var id: int = body.get_instance_id()
		if _shrapnel_hit_ids.has(id):
			continue
		if body.is_in_group("enemies") and body.has_method("take_damage"):
			_shrapnel_hit_ids.append(id)
			_shrapnel_hits += 1
			var hit_dmg: float = dmg
			if body.is_in_group("bosses") and part_data != null:
				hit_dmg *= part_data.structure_boss_damage_mult
			if body.has_method("on_shrapnel_hit"):
				body.call("on_shrapnel_hit")
			if is_stone and body.has_method("apply_impale"):
				body.call("apply_impale", 1.2)
			if is_burning and part_data != null and part_data.category == PartData.PartCategory.WOOD:
				EventBus.spawn_fire_zone.emit(body.global_position, 2.6, 3.6, 11.0)
			body.call("take_damage", hit_dmg, _shrapnel_dir * 16.0, is_fire_hit)
			EventBus.request_hit_stop.emit(0.04)
			if is_barrel or _shrapnel_hits >= SHRAPNEL_MAX_PIERCE:
				_explode_shrapnel()
				return
		elif body.is_in_group("destructible_camps") and body.has_method("take_damage"):
			_shrapnel_hit_ids.append(id)
			_shrapnel_hits += 1
			var camp_mult: float = part_data.structure_boss_damage_mult if part_data != null else 1.0
			body.call("take_damage", dmg * camp_mult)
			if is_barrel or _shrapnel_hits >= SHRAPNEL_MAX_PIERCE:
				_explode_shrapnel()
				return

	if _shrapnel_timer >= SHRAPNEL_LIFETIME:
		_explode_shrapnel()


func _explode_shrapnel() -> void:
	if _is_destroyed:
		return
	var fx_parent: Node = get_tree().current_scene if get_tree() != null else get_parent()
	var col: Color = part_data.color if part_data != null else VisualBuilder.COL_OAK
	VisualBuilder.spawn_burst_particles(fx_parent, global_position, col, 14, 8.5, 0.22)
	if part_data != null and part_data.causes_burn:
		EventBus.spawn_fire_zone.emit(global_position, PITCH_FIRE_ZONE_RADIUS, PITCH_FIRE_ZONE_DURATION, PITCH_FIRE_ZONE_DPS)
	if part_data != null and part_data.explodes_on_destroy:
		_is_destroyed = true
		_detonate_powder_barrel()
		queue_free()
		return
	_revert_to_recyclable_loose()


func _revert_to_recyclable_loose() -> void:
	state = PartState.LOOSE
	socket_index = -1
	_target_socket_node = null
	_magnet_lockout_timer = 1.5
	_loose_velocity = -_shrapnel_dir * 3.8 + Vector3(randf_range(-2.2, 2.2), 0.0, randf_range(-2.2, 2.2))
	visual_root.rotation = Vector3.ZERO
	current_hp = maxf(current_hp, max_hp_scaled * 0.55)
	_apply_state_collision()


func _detonate_powder_barrel() -> void:
	if part_data == null or not is_inside_tree():
		return
	var rad: float = maxf(part_data.explosion_radius, 5.5)
	var dmg: float = maxf(part_data.explosion_damage, 80.0)
	var fx_parent: Node = get_tree().current_scene
	VisualBuilder.spawn_shockwave_ring(fx_parent, global_position, rad, VisualBuilder.COL_FIRE_ORANGE, 0.42)
	VisualBuilder.spawn_burst_particles(fx_parent, global_position, VisualBuilder.COL_FIRE_ORANGE, 24, 10.5, 0.28)
	SoundManager.play_sfx("powder_boom", -1.5)
	EventBus.request_hit_stop.emit(0.04)
	EventBus.request_screen_shake.emit(0.55, 0.28)

	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node):
			continue
		var enemy: Node3D = node as Node3D
		if enemy == null:
			continue
		var delta_xz: Vector3 = Vector3(enemy.global_position.x - global_position.x, 0.0, enemy.global_position.z - global_position.z)
		if delta_xz.length() <= rad and enemy.has_method("take_damage"):
			var kb_dir: Vector3 = delta_xz.normalized() if delta_xz.length_squared() > 0.01 else Vector3.FORWARD
			enemy.call("take_damage", dmg, kb_dir * 16.0, true)

	for node: Node in get_tree().get_nodes_in_group("destructible_camps"):
		if not is_instance_valid(node):
			continue
		var camp: Node3D = node as Node3D
		if camp == null:
			continue
		if Vector3(camp.global_position.x - global_position.x, 0.0, camp.global_position.z - global_position.z).length() <= rad + 1.0 and camp.has_method("take_damage"):
			camp.call("take_damage", dmg)

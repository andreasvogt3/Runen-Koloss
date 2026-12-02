class_name BaseEnemy
extends CharacterBody3D

## Mittelalterlicher Gegner (Fussknecht, Bogenschuetze, Lanzenreiter, Belagerungskatapult).

const FALLBACK_WORLD_BOUND: float = 138.0
const BURN_DURATION: float = 4.0
const BURN_DPS: float = 7.5
const KNOCKBACK_DECAY: float = 11.0
const PART_DROP_CHANCE: float = 0.30
const ELITE_PART_DROP_CHANCE: float = 0.85
const GARRISON_AGGRO_RADIUS: float = 34.0
const LANCER_TELEGRAPH_TIME: float = 0.42
const LANCER_CHARGE_TIME: float = 0.65
const LANCER_CHARGE_TRIGGER_DIST: float = 8.5
const BANNER_AURA_RADIUS: float = 9.5
const BANNER_AURA_INTERVAL: float = 0.38

enum EnemyRole {
	STANDARD = 0,
	MILITIA = 1,
	SHIELDWALL = 2,
	BANNER_BEARER = 3
}

const RARE_BANNER_DROP_PATHS: Array[String] = [
	"res://parts/resources/iron_ram.tres",
	"res://parts/resources/rune_crystal.tres",
	"res://parts/resources/powder_barrel.tres",
	"res://parts/resources/catapult.tres",
	"res://parts/resources/windmill_blade.tres"
]

const DROP_PART_PATHS: Array[String] = [
	"res://parts/resources/wood_palisade.tres",
	"res://parts/resources/wood_shield.tres",
	"res://parts/resources/castle_merlon.tres",
	"res://parts/resources/millstone.tres",
	"res://parts/resources/ballista.tres",
	"res://parts/resources/catapult.tres",
	"res://parts/resources/spear_barricade.tres",
	"res://parts/resources/pitch_cauldron.tres",
	"res://parts/resources/windmill_blade.tres",
	"res://parts/resources/iron_ram.tres",
	"res://parts/resources/rune_crystal.tres",
	"res://parts/resources/powder_barrel.tres"
]

@export var enemy_data: EnemyData = null

@onready var visual_root: Node3D = $VisualRoot
@onready var collision_shape: CollisionShape3D = $CollisionShape3D

var current_hp: float = 40.0
var max_hp_scaled: float = 40.0
var damage_mult: float = 1.0

var _knockback_vel: Vector3 = Vector3.ZERO
var _attack_timer: float = 0.0
var _burn_timer: float = 0.0
var _burn_tick_accum: float = 0.0
var _impale_timer: float = 0.0
var _is_dead: bool = false

var _lancer_state: int = 0
var _lancer_timer: float = 0.0
var _lancer_dir: Vector3 = Vector3.FORWARD

var _is_garrison: bool = false
var _garrison_anchor: Vector3 = Vector3.ZERO
var _patrol_radius: float = 12.0
var _is_aggro: bool = true
var _is_elite: bool = false
var _patrol_target: Vector3 = Vector3.ZERO
var _patrol_wait: float = 0.0

var _hp_bar_root: Node3D = null
var _hp_fill_mesh: MeshInstance3D = null
var _hp_fill_mat: StandardMaterial3D = null
var _fire_particles: CPUParticles3D = null

var enemy_role: int = EnemyRole.STANDARD
var _core_ref: Node3D = null
var _cached_shield_part: BasePart = null
var _part_scan_timer: float = 0.0
var _sep_timer: float = 0.0
var _sep_cursor: int = 0
var _sep_vel: Vector3 = Vector3.ZERO
var _banner_buff_timer: float = 0.0
var _banner_aura_timer: float = 0.0
var _vortex_timer: float = 0.0
var _vortex_pull_vec: Vector3 = Vector3.ZERO
var _role_knockback_bonus: float = 0.0
var _stun_timer: float = 0.0


func configure(data: EnemyData, hp_scale: float = 1.0, dmg_scale: float = 1.0) -> void:
	enemy_data = data
	damage_mult = dmg_scale
	_is_garrison = false
	_is_aggro = true
	if enemy_data != null:
		max_hp_scaled = enemy_data.max_hp * hp_scale
		current_hp = max_hp_scaled


func configure_role(role: int) -> void:
	enemy_role = role
	if enemy_data == null:
		return
	match enemy_role:
		EnemyRole.MILITIA:
			max_hp_scaled *= 0.56
			current_hp = max_hp_scaled
			damage_mult *= 0.68
		EnemyRole.SHIELDWALL:
			max_hp_scaled *= 1.55
			current_hp = max_hp_scaled
			_role_knockback_bonus = 0.42
		EnemyRole.BANNER_BEARER:
			max_hp_scaled *= 1.75
			current_hp = max_hp_scaled
			_role_knockback_bonus = 0.25


func configure_garrison(anchor: Vector3, patrol_radius: float = 12.0, is_elite: bool = false) -> void:
	_is_garrison = true
	_garrison_anchor = anchor
	_patrol_radius = maxf(patrol_radius, 4.0)
	_is_aggro = false
	_is_elite = is_elite
	_patrol_target = anchor
	_patrol_wait = randf_range(0.4, 2.0)
	if is_elite and enemy_data != null:
		max_hp_scaled *= 2.1
		current_hp = max_hp_scaled
		damage_mult *= 1.35


func _ready() -> void:
	add_to_group("enemies")
	_part_scan_timer = randf_range(0.0, 0.14)
	_sep_timer = randf_range(0.0, 0.18)
	_banner_aura_timer = randf_range(0.05, BANNER_AURA_INTERVAL)
	_sep_cursor = randi() % 16
	if enemy_data != null:
		if max_hp_scaled <= 0.0:
			max_hp_scaled = enemy_data.max_hp
			current_hp = max_hp_scaled
		VisualBuilder.build_enemy_visual(visual_root, enemy_data)
		_apply_role_visual()
		if _is_elite:
			_apply_elite_visual()
		var cyl: CylinderShape3D = CylinderShape3D.new()
		var role_rad_scale: float = 0.85 if enemy_role == EnemyRole.MILITIA else 1.0
		cyl.radius = enemy_data.collision_radius * role_rad_scale * (1.25 if _is_elite else 1.0)
		cyl.height = 1.8 if _is_elite else 1.6
		collision_shape.shape = cyl
		_attack_timer = randf_range(0.2, 0.7)

	_build_hp_bar()
	_build_fire_particles()


func _apply_role_visual() -> void:
	if visual_root == null or not is_instance_valid(visual_root):
		return
	match enemy_role:
		EnemyRole.MILITIA:
			visual_root.scale = Vector3(0.84, 0.84, 0.84)
		EnemyRole.SHIELDWALL:
			visual_root.scale = Vector3(1.08, 1.04, 1.08)
			var tower_shield: MeshInstance3D = MeshInstance3D.new()
			var sbox: BoxMesh = BoxMesh.new()
			sbox.size = Vector3(0.82, 1.12, 0.11)
			tower_shield.mesh = sbox
			tower_shield.material_override = MedievalMaterials.get_material(MedievalMaterials.MatType.FORGED_IRON)
			tower_shield.position = Vector3(0.0, 0.78, 0.44)
			tower_shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			visual_root.add_child(tower_shield)
			var trim: MeshInstance3D = MeshInstance3D.new()
			var tbox: BoxMesh = BoxMesh.new()
			tbox.size = Vector3(0.64, 0.92, 0.13)
			trim.mesh = tbox
			trim.material_override = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
			trim.position = Vector3(0.0, 0.78, 0.44)
			trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			visual_root.add_child(trim)
		EnemyRole.BANNER_BEARER:
			visual_root.scale = Vector3(1.14, 1.14, 1.14)
			var pole: MeshInstance3D = MeshInstance3D.new()
			var pm: CylinderMesh = CylinderMesh.new()
			pm.top_radius = 0.04
			pm.bottom_radius = 0.05
			pm.height = 3.2
			pm.radial_segments = 6
			pole.mesh = pm
			pole.material_override = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
			pole.position = Vector3(0.28, 1.85, -0.18)
			pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			visual_root.add_child(pole)

			var flag: MeshInstance3D = MeshInstance3D.new()
			var fplane: PlaneMesh = PlaneMesh.new()
			fplane.size = Vector2(0.95, 1.35)
			fplane.subdivide_width = 4
			fplane.subdivide_depth = 4
			flag.mesh = fplane
			var banner_shader: Shader = load("res://shaders/banner_wave.gdshader") as Shader
			if banner_shader != null:
				var smat: ShaderMaterial = ShaderMaterial.new()
				smat.shader = banner_shader
				smat.set_shader_parameter("cloth_color", Vector3(0.76, 0.14, 0.12))
				smat.set_shader_parameter("trim_color", Vector3(0.92, 0.72, 0.22))
				smat.set_shader_parameter("wave_speed", 3.6)
				smat.set_shader_parameter("wave_amp", 0.11)
				flag.material_override = smat
			else:
				flag.material_override = MedievalMaterials.get_material(MedievalMaterials.MatType.CRIMSON_CLOTH)
			flag.position = Vector3(0.28, 2.75, -0.66)
			flag.rotation_degrees = Vector3(90.0, 90.0, 0.0)
			flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			visual_root.add_child(flag)

			var aura_ring: MeshInstance3D = MeshInstance3D.new()
			var ring_mesh: CylinderMesh = CylinderMesh.new()
			ring_mesh.top_radius = 1.6
			ring_mesh.bottom_radius = 1.6
			ring_mesh.height = 0.04
			ring_mesh.radial_segments = 16
			aura_ring.mesh = ring_mesh
			aura_ring.material_override = VisualBuilder.make_material(Color(0.95, 0.58, 0.16, 1.0), 1.4, 0.0, 0.5)
			aura_ring.position = Vector3(0.0, 0.06, 0.0)
			aura_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			visual_root.add_child(aura_ring)


func _apply_elite_visual() -> void:
	if visual_root == null or not is_instance_valid(visual_root):
		return
	visual_root.scale = Vector3(1.25, 1.25, 1.25)
	var crest: MeshInstance3D = MeshInstance3D.new()
	var crown: CylinderMesh = CylinderMesh.new()
	crown.top_radius = 0.24
	crown.bottom_radius = 0.34
	crown.height = 0.20
	crown.radial_segments = 6
	crest.mesh = crown
	crest.material_override = MedievalMaterials.get_material(MedievalMaterials.MatType.BURNISHED_GOLD)
	crest.position = Vector3(0.0, 1.48, 0.0)
	crest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual_root.add_child(crest)


func _build_hp_bar() -> void:
	_hp_bar_root = Node3D.new()
	_hp_bar_root.position = Vector3(0.0, 2.15, 0.0)
	_hp_bar_root.visible = false
	add_child(_hp_bar_root)

	var bg: MeshInstance3D = MeshInstance3D.new()
	var bg_box: BoxMesh = BoxMesh.new()
	bg_box.size = Vector3(1.16, 0.14, 0.14)
	bg.mesh = bg_box
	bg.material_override = VisualBuilder.make_material(Color(0.08, 0.08, 0.1, 1.0), 0.0, 0.0, 0.9)
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hp_bar_root.add_child(bg)

	_hp_fill_mesh = MeshInstance3D.new()
	var fill_box: BoxMesh = BoxMesh.new()
	fill_box.size = Vector3(1.08, 0.10, 0.16)
	_hp_fill_mesh.mesh = fill_box
	_hp_fill_mat = VisualBuilder.make_material(VisualBuilder.COL_CRIMSON, 0.6, 0.0, 0.5)
	_hp_fill_mesh.material_override = _hp_fill_mat
	_hp_fill_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hp_bar_root.add_child(_hp_fill_mesh)


func _build_fire_particles() -> void:
	_fire_particles = CPUParticles3D.new()
	_fire_particles.amount = 10
	_fire_particles.lifetime = 0.45
	_fire_particles.emitting = false
	_fire_particles.direction = Vector3.UP
	_fire_particles.spread = 25.0
	_fire_particles.initial_velocity_min = 1.8
	_fire_particles.initial_velocity_max = 3.8
	_fire_particles.gravity = Vector3(0.0, 2.0, 0.0)
	_fire_particles.scale_amount_min = 0.12
	_fire_particles.scale_amount_max = 0.24
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3.ONE
	box.material = VisualBuilder.make_material(VisualBuilder.COL_FIRE_ORANGE, 2.2, 0.0, 0.4)
	_fire_particles.mesh = box
	_fire_particles.position = Vector3(0.0, 0.7, 0.0)
	add_child(_fire_particles)


func _physics_process(delta: float) -> void:
	if _is_dead or enemy_data == null:
		return

	var cadence_mult: float = 1.22 if _banner_buff_timer > 0.0 else 1.0
	_attack_timer = maxf(_attack_timer - delta * cadence_mult, 0.0)
	_impale_timer = maxf(_impale_timer - delta, 0.0)
	_stun_timer = maxf(_stun_timer - delta, 0.0)
	_banner_buff_timer = maxf(_banner_buff_timer - delta, 0.0)
	_vortex_timer = maxf(_vortex_timer - delta, 0.0)
	_part_scan_timer = maxf(_part_scan_timer - delta, 0.0)
	_sep_timer = maxf(_sep_timer - delta, 0.0)
	_process_burn(delta)

	if _stun_timer > 0.0:
		_knockback_vel = _knockback_vel.lerp(Vector3.ZERO, minf(delta * KNOCKBACK_DECAY, 1.0))
		velocity = Vector3(_knockback_vel.x, 0.0, _knockback_vel.z)
		move_and_slide()
		var sbound: float = _get_world_bound()
		global_position.x = clampf(global_position.x, -sbound, sbound)
		global_position.z = clampf(global_position.z, -sbound, sbound)
		global_position.y = MedievalLevelBuilder.get_ground_y(get_tree(), global_position.x, global_position.z)
		return

	if enemy_role == EnemyRole.BANNER_BEARER:
		_banner_aura_timer -= delta
		if _banner_aura_timer <= 0.0:
			_banner_aura_timer = BANNER_AURA_INTERVAL
			_emit_banner_buff_aura()

	var core: Node3D = _find_core()
	if core == null:
		return

	var to_core: Vector3 = Vector3(core.global_position.x - global_position.x, 0.0, core.global_position.z - global_position.z)
	var dist_to_core: float = to_core.length()
	var dir_to_core: Vector3 = to_core.normalized() if dist_to_core > 0.01 else Vector3.FORWARD

	if _is_garrison and not _is_aggro:
		if dist_to_core <= GARRISON_AGGRO_RADIUS:
			_is_aggro = true
		else:
			var patrol_vel: Vector3 = _update_garrison_patrol(delta)
			_knockback_vel = _knockback_vel.lerp(Vector3.ZERO, minf(delta * KNOCKBACK_DECAY, 1.0))
			velocity = Vector3(patrol_vel.x + _knockback_vel.x, 0.0, patrol_vel.z + _knockback_vel.z)
			move_and_slide()
			var pbound: float = _get_world_bound()
			global_position.x = clampf(global_position.x, -pbound, pbound)
			global_position.z = clampf(global_position.z, -pbound, pbound)
			global_position.y = MedievalLevelBuilder.get_ground_y(get_tree(), global_position.x, global_position.z)
			if patrol_vel.length_squared() > 0.02:
				visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(patrol_vel.x, patrol_vel.z), minf(delta * 6.0, 1.0))
			return

	if _sep_timer <= 0.0:
		_sep_timer = 0.18
		_update_swarm_separation()

	var move_vel: Vector3 = Vector3.ZERO

	if enemy_data.enemy_type == EnemyData.EnemyType.LANCER:
		move_vel = _update_lancer_ai(delta, dist_to_core, dir_to_core, core)
	elif enemy_data.is_ranged:
		move_vel = _update_ranged_ai(dist_to_core, dir_to_core, core)
	else:
		move_vel = _update_melee_ai(dist_to_core, dir_to_core, core)

	var role_speed_mult: float = 1.0
	if enemy_role == EnemyRole.MILITIA:
		role_speed_mult = 1.14
	elif enemy_role == EnemyRole.SHIELDWALL:
		role_speed_mult = 0.88
	elif enemy_role == EnemyRole.BANNER_BEARER:
		role_speed_mult = 1.04
	if _banner_buff_timer > 0.0:
		role_speed_mult *= 1.25
	if _vortex_timer > 0.0:
		role_speed_mult *= 0.45

	_knockback_vel = _knockback_vel.lerp(Vector3.ZERO, minf(delta * KNOCKBACK_DECAY, 1.0))
	var impale_scale: float = 0.30 if _impale_timer > 0.0 else 1.0
	var pull_vel: Vector3 = _vortex_pull_vec if _vortex_timer > 0.0 else Vector3.ZERO
	velocity = Vector3(
		move_vel.x * role_speed_mult * impale_scale + _knockback_vel.x + _sep_vel.x + pull_vel.x,
		0.0,
		move_vel.z * role_speed_mult * impale_scale + _knockback_vel.z + _sep_vel.z + pull_vel.z
	)
	move_and_slide()

	var world_bound: float = _get_world_bound()
	global_position.x = clampf(global_position.x, -world_bound, world_bound)
	global_position.z = clampf(global_position.z, -world_bound, world_bound)
	global_position.y = MedievalLevelBuilder.get_ground_y(get_tree(), global_position.x, global_position.z)

	var look_dir: Vector3 = _lancer_dir if (_lancer_state == 2) else dir_to_core
	if look_dir.length_squared() > 0.01:
		var target_yaw: float = atan2(look_dir.x, look_dir.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, minf(delta * 10.0, 1.0))


func apply_banner_buff(duration: float = 1.6) -> void:
	_banner_buff_timer = maxf(_banner_buff_timer, duration)


func apply_vortex_slow(duration: float, pull_vec: Vector3) -> void:
	_vortex_timer = maxf(_vortex_timer, duration)
	_vortex_pull_vec = Vector3(pull_vec.x, 0.0, pull_vec.z)


func apply_stun(duration: float) -> void:
	_stun_timer = maxf(_stun_timer, duration)
	_lancer_state = 0
	if visual_root != null and is_instance_valid(visual_root):
		VisualBuilder.flash_node_meshes(visual_root, 0.14)


func _emit_banner_buff_aura() -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var rad_sq: float = BANNER_AURA_RADIUS * BANNER_AURA_RADIUS
	for child: Node in parent_node.get_children():
		if child == self or not is_instance_valid(child):
			continue
		var ally: BaseEnemy = child as BaseEnemy
		if ally == null or ally._is_dead:
			continue
		var dx: float = ally.global_position.x - global_position.x
		var dz: float = ally.global_position.z - global_position.z
		if (dx * dx + dz * dz) <= rad_sq:
			ally.apply_banner_buff(1.6)


func _update_swarm_separation() -> void:
	_sep_vel = Vector3.ZERO
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var count: int = parent_node.get_child_count()
	if count <= 1:
		return
	var checks: int = mini(count, 10)
	var accum: Vector3 = Vector3.ZERO
	for k: int in range(checks):
		var idx: int = (_sep_cursor + k) % count
		var sibling: Node = parent_node.get_child(idx)
		if sibling == self or not is_instance_valid(sibling):
			continue
		var other: Node3D = sibling as Node3D
		if other == null:
			continue
		var dx: float = global_position.x - other.global_position.x
		var dz: float = global_position.z - other.global_position.z
		var dsq: float = dx * dx + dz * dz
		if dsq > 0.001 and dsq < 2.25:
			var push: float = (1.5 - sqrt(dsq)) / 1.5
			accum.x += dx * push * 2.2
			accum.z += dz * push * 2.2
	_sep_cursor = (_sep_cursor + checks) % count
	_sep_vel = accum.limit_length(2.4)


func _get_world_bound() -> float:
	var tree: SceneTree = get_tree()
	if tree == null:
		return FALLBACK_WORLD_BOUND
	return MedievalLevelBuilder.get_world_bound(tree)


func _update_garrison_patrol(delta: float) -> Vector3:
	if _patrol_wait > 0.0:
		_patrol_wait -= delta
		if _patrol_wait <= 0.0:
			var ang: float = randf() * TAU
			var dist: float = randf_range(3.0, _patrol_radius)
			_patrol_target = _garrison_anchor + Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
		return Vector3.ZERO
	var to_target: Vector3 = Vector3(_patrol_target.x - global_position.x, 0.0, _patrol_target.z - global_position.z)
	if to_target.length() <= 1.2:
		_patrol_wait = randf_range(1.2, 2.8)
		return Vector3.ZERO
	return to_target.normalized() * (enemy_data.move_speed * 0.48)


func _update_melee_ai(dist_to_core: float, dir_to_core: Vector3, core: Node3D) -> Vector3:
	var shield_part: BasePart = _find_blocking_attached_part()
	var effective_reach: float = enemy_data.attack_range + 0.5

	if shield_part != null:
		var part_dist: float = Vector3(shield_part.global_position.x - global_position.x, 0.0, shield_part.global_position.z - global_position.z).length()
		if part_dist <= effective_reach:
			if _attack_timer <= 0.0:
				_attack_timer = enemy_data.attack_cooldown
				shield_part.take_damage(enemy_data.attack_damage * damage_mult, false, false)
			return Vector3.ZERO

	if dist_to_core <= effective_reach:
		if _attack_timer <= 0.0:
			_attack_timer = enemy_data.attack_cooldown
			if core.has_method("take_damage"):
				core.call("take_damage", enemy_data.attack_damage * damage_mult, dir_to_core * 6.0)
		return Vector3.ZERO

	return dir_to_core * enemy_data.move_speed


func _update_ranged_ai(dist_to_core: float, dir_to_core: Vector3, core: Node3D) -> Vector3:
	var preferred_min: float = enemy_data.attack_range * 0.55
	if dist_to_core > enemy_data.attack_range:
		return dir_to_core * enemy_data.move_speed
	if _attack_timer <= 0.0:
		_attack_timer = enemy_data.attack_cooldown
		_fire_ranged_attack(core.global_position)
	if dist_to_core < preferred_min and enemy_data.enemy_type == EnemyData.EnemyType.ARCHER:
		return -dir_to_core * (enemy_data.move_speed * 0.6)
	return Vector3.ZERO


func _update_lancer_ai(delta: float, dist_to_core: float, dir_to_core: Vector3, core: Node3D) -> Vector3:
	if _lancer_state == 1:
		_lancer_timer -= delta
		if _lancer_timer <= 0.0:
			_lancer_state = 2
			_lancer_timer = LANCER_CHARGE_TIME
		return Vector3.ZERO

	if _lancer_state == 2:
		_lancer_timer -= delta
		var shield_part: BasePart = _find_blocking_attached_part()
		if shield_part != null and global_position.distance_to(shield_part.global_position) <= 1.8:
			shield_part.take_damage(enemy_data.attack_damage * damage_mult, false, false)
			_lancer_state = 0
			_attack_timer = enemy_data.attack_cooldown
			return Vector3.ZERO
		if dist_to_core <= 2.1:
			if core.has_method("take_damage"):
				core.call("take_damage", enemy_data.attack_damage * damage_mult, _lancer_dir * 11.0)
			_lancer_state = 0
			_attack_timer = enemy_data.attack_cooldown
			return Vector3.ZERO
		if _lancer_timer <= 0.0:
			_lancer_state = 0
			_attack_timer = enemy_data.attack_cooldown
		return _lancer_dir * (enemy_data.move_speed * enemy_data.charge_multiplier)

	if dist_to_core <= LANCER_CHARGE_TRIGGER_DIST and _attack_timer <= 0.0:
		_lancer_state = 1
		_lancer_timer = LANCER_TELEGRAPH_TIME
		_lancer_dir = dir_to_core
		VisualBuilder.flash_node_meshes(visual_root, 0.14)
		return Vector3.ZERO

	return _update_melee_ai(dist_to_core, dir_to_core, core)


func _fire_ranged_attack(target_pos: Vector3) -> void:
	var origin: Vector3 = global_position + Vector3(0.0, 1.25, 0.0)
	var is_siege: bool = enemy_data.enemy_type == EnemyData.EnemyType.SIEGE_CATAPULT
	var config: Dictionary = {
		"is_player": false,
		"origin": origin,
		"target_pos": Vector3(target_pos.x, 0.55, target_pos.z),
		"damage": enemy_data.attack_damage * damage_mult,
		"speed": enemy_data.projectile_speed,
		"knockback": 10.0 if is_siege else 4.0,
		"is_fire": enemy_data.fires_flaming_arrows,
		"is_arrow": enemy_data.is_arrow_attack,
		"aoe_radius": enemy_data.aoe_radius,
		"spawns_fire_zone": false,
		"arc_height": 6.5 if is_siege else 0.0,
		"color": VisualBuilder.COL_GRANITE if is_siege else VisualBuilder.COL_OAK
	}
	EventBus.spawn_projectile.emit(config)


func _find_blocking_attached_part() -> BasePart:
	if _part_scan_timer > 0.0:
		if _cached_shield_part != null and is_instance_valid(_cached_shield_part):
			var cdx: float = _cached_shield_part.global_position.x - global_position.x
			var cdz: float = _cached_shield_part.global_position.z - global_position.z
			if (cdx * cdx + cdz * cdz) < 6.5:
				return _cached_shield_part
		_cached_shield_part = null
		return null
	_part_scan_timer = 0.14
	var best_part: BasePart = null
	var best_dist_sq: float = 4.8
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	for node: Node in tree.get_nodes_in_group("attached_parts"):
		if not is_instance_valid(node):
			continue
		var part: BasePart = node as BasePart
		if part == null:
			continue
		var dx: float = part.global_position.x - global_position.x
		var dz: float = part.global_position.z - global_position.z
		var dist_sq: float = dx * dx + dz * dz
		if dist_sq < best_dist_sq:
			best_dist_sq = dist_sq
			best_part = part
	_cached_shield_part = best_part
	return best_part


func _find_core() -> Node3D:
	if _core_ref != null and is_instance_valid(_core_ref):
		return _core_ref
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var cores: Array[Node] = tree.get_nodes_in_group("player_core")
	if cores.is_empty():
		return null
	var node: Node = cores[0]
	if is_instance_valid(node):
		_core_ref = node as Node3D
	return _core_ref


func _process_burn(delta: float) -> void:
	if _burn_timer <= 0.0:
		return
	_burn_timer = maxf(_burn_timer - delta, 0.0)
	_burn_tick_accum += delta
	if _burn_tick_accum >= 0.4:
		_burn_tick_accum = 0.0
		take_damage(BURN_DPS * 0.4, Vector3.ZERO, false)
	if _burn_timer <= 0.0 and _fire_particles != null:
		_fire_particles.emitting = false


func apply_impale(duration: float) -> void:
	_impale_timer = maxf(_impale_timer, duration)


func take_damage(amount: float, knockback: Vector3 = Vector3.ZERO, is_fire: bool = false) -> void:
	if _is_dead:
		return
	_is_aggro = true
	current_hp -= amount
	var resist: float = clampf((enemy_data.knockback_resistance if enemy_data != null else 0.0) + _role_knockback_bonus, 0.0, 0.88)
	_knockback_vel += Vector3(knockback.x, 0.0, knockback.z) * (1.0 - resist)

	if is_fire:
		_burn_timer = BURN_DURATION
		if _fire_particles != null:
			_fire_particles.emitting = true

		VisualBuilder.flash_node_meshes(visual_root, 0.08)
	_update_hp_bar()
	if amount >= 1.0:
		var is_crit: bool = amount >= 40.0 or is_fire
		EventBus.spawn_damage_number.emit(global_position, amount, Color(1.0, 0.92, 0.86, 1.0), is_crit)

	if current_hp <= 0.0:
		_die()


func _update_hp_bar() -> void:
	if _hp_bar_root == null or _hp_fill_mesh == null:
		return
	var ratio: float = clampf(current_hp / maxf(max_hp_scaled, 1.0), 0.0, 1.0)
	_hp_bar_root.visible = ratio < 0.99
	_hp_fill_mesh.scale.x = maxf(ratio, 0.02)
	_hp_fill_mesh.position.x = -0.54 * (1.0 - ratio)


func _die() -> void:
	if _is_dead:
		return
	_is_dead = true

	var death_pos: Vector3 = global_position + Vector3(0.0, 0.6, 0.0)
	var col: Color = enemy_data.primary_color if enemy_data != null else VisualBuilder.COL_CRIMSON
	VisualBuilder.spawn_burst_particles(get_tree().current_scene, death_pos, col, 14, 7.0, 0.2)

	var xp_amt: int = enemy_data.xp_value if enemy_data != null else 8
	if enemy_role == EnemyRole.MILITIA:
		xp_amt = maxi(int(round(float(xp_amt) * 0.6)), 3)
	elif enemy_role == EnemyRole.BANNER_BEARER:
		xp_amt *= 3
	elif _is_elite:
		xp_amt *= 3
	EventBus.spawn_rune_shard.emit(death_pos, xp_amt)

	var drop_chance: float = ELITE_PART_DROP_CHANCE if _is_elite else PART_DROP_CHANCE
	if enemy_role == EnemyRole.BANNER_BEARER:
		drop_chance = 1.0
	elif enemy_role == EnemyRole.MILITIA:
		drop_chance = 0.16
	if randf() <= drop_chance:
		var chosen_path: String = DROP_PART_PATHS[randi() % DROP_PART_PATHS.size()]
		if enemy_role == EnemyRole.BANNER_BEARER:
			chosen_path = RARE_BANNER_DROP_PATHS[randi() % RARE_BANNER_DROP_PATHS.size()]
		var part_res: PartData = load(chosen_path) as PartData
		if part_res != null:
			var angle: float = randf() * TAU
			var launch: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * randf_range(2.5, 4.5)
			EventBus.spawn_loose_part.emit(part_res, death_pos, launch)

	EventBus.enemy_killed.emit(self, enemy_data, global_position)
	queue_free()

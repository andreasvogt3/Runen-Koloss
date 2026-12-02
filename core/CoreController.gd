class_name CoreController
extends CharacterBody3D

## Spieler-Kern (Runen-Koloss): traegheitsbasierte WASD-Steuerung, Magnet-Assimilierung und Runen-Ausstoss.

const BASE_MASS: float = 10.0
const BASE_MAX_SPEED: float = 14.4
const BASE_ACCEL: float = 38.0
const BASE_DECEL: float = 21.0
const MIN_SPEED_RATIO: float = 0.36
const MASS_PENALTY_FACTOR: float = 0.30
const SOCKET_SPIN_SPEED: float = 0.42
const FALLBACK_WORLD_BOUND: float = 138.0
const BOUNCE_RESTITUTION: float = 0.42
const BOUNCE_MIN_NUDGE: float = 1.6
const BOUNDARY_THUD_MIN_SPEED: float = 4.5
const BOUNDARY_THUD_COOLDOWN: float = 0.35
const COMBO_WINDOW: float = 4.5
const FURROW_POOL_SIZE: int = 24
const FURROW_STEP_DIST: float = 2.0
const FURROW_MIN_SPEED: float = 5.5
const BOOST_SPEED_MULT: float = 1.65
const BOOST_RAM_MULT: float = 1.45
const BOOST_MIN_START_STAMINA: float = 0.18
const OVERLOAD_L1_PARTS: int = 15
const OVERLOAD_L2_PARTS: int = 23
const INVULN_DURATION: float = 0.22
const CORE_RAM_COOLDOWN: float = 0.4
const CORE_RAM_DAMAGE: float = 10.0
const SHRAPNEL_INNER_RADIUS: float = 6.2
const SHRAPNEL_INNER_DAMAGE: float = 32.0
const SHRAPNEL_INNER_KNOCKBACK: float = 18.0
const SALVO_MAX_PARTS: int = 5
const SALVO_COOLDOWN: float = 1.1
const NOVA_HOLD_THRESHOLD: float = 0.35
const NOVA_COOLDOWN: float = 2.6
const NOVA_RADIUS: float = 9.5
const DASH_SPEED: float = 25.0
const DASH_DURATION: float = 0.18
const DASH_IFRAMES: float = 0.25
const AVALANCHE_PEAK_THRESHOLD: float = 3.2
const AVALANCHE_STOP_THRESHOLD: float = 1.65
const AVALANCHE_COOLDOWN: float = 2.4
const AVALANCHE_RADIUS: float = 9.5
const AVALANCHE_BASE_DAMAGE: float = 45.0
const AVALANCHE_PER_STONE_DAMAGE: float = 4.0
const AVALANCHE_KNOCKBACK: float = 19.0

@export var max_hp: float = 120.0
@export var magnet_radius: float = 9.5
@export var shrapnel_cooldown_duration: float = 2.2

@onready var visual_pivot: Node3D = $CoreVisualPivot
@onready var magnet_aura_root: Node3D = $MagnetAuraVisual
@onready var socket_manager: SocketManager = $SocketManager
@onready var ram_area: Area3D = $RamArea

var current_hp: float = 120.0
var temp_armor: float = 0.0
var total_shards: int = 0
var speed_upgrade_mult: float = 1.0
var mass_penalty_reduction: float = 1.0
var shrapnel_damage_mult: float = 1.0
var part_hp_mult: float = 1.0
var weapon_damage_mult: float = 1.0
var weapon_fire_rate_mult: float = 1.0

var _temp_armor_timer: float = 0.0

var _aura_mesh: MeshInstance3D = null
var _shrapnel_cd: float = 0.0
var _invuln_timer: float = 0.0
var _avalanche_cd: float = 0.0
var _peak_recent_speed: float = 0.0
var _is_dead: bool = false
var _parts_container: Node3D = null
var _ram_cooldowns: Dictionary = {}
var _synergy_manager: Node = null
var _squash_tween: Tween = null
var _shrapnel_holding: bool = false
var _shrapnel_hold_time: float = 0.0
var _nova_fired_while_holding: bool = false
var _dash_timer: float = 0.0
var _dash_vel: Vector3 = Vector3.ZERO
var _boundary_thud_cd: float = 0.0
var _nova_charge_mesh: MeshInstance3D = null

var _momentum: float = 0.0
var _prev_ground_y: float = 0.0
var _momentum_emit_timer: float = 0.0
var _combo_count: int = 0
var _combo_timer: float = 0.0
var _shrine_buff_timer: float = 0.0
var _shrine_buff_type: int = 0
var _furrow_pool: Array[MeshInstance3D] = []
var _furrow_idx: int = 0
var _last_furrow_pos: Vector3 = Vector3.ZERO
var _furrow_mesh: CylinderMesh = null
var _furrow_mat: StandardMaterial3D = null

var _boost_stamina: float = 1.0
var _is_boosting: bool = false
var _boost_exhausted: bool = false
var _evolution_stage: int = 0
var _overload_level: int = 0
var _dominant_theme: String = "Runen"
var _theme_color: Color = Color(0.22, 0.714, 1.0, 1.0)
var _motion_audio_timer: float = 0.0
var _flame_roller_timer: float = 0.0
var _flame_trail_timer: float = 0.0
var _blade_cyclone_timer: float = 0.0
var _blade_slash_timer: float = 0.0
var _maelstrom_timer: float = 0.0
var _maelstrom_tick_timer: float = 0.0
var _eq_leap_timer: float = 0.0
var _stats_emit_timer: float = 0.0

var _core_body_mesh: MeshInstance3D = null
var _stage1_veins: Node3D = null
var _stage2_orbit: Node3D = null
var _stage3_crown: Node3D = null
var _stage4_sparks: CPUParticles3D = null
var _boost_trail_fx: CPUParticles3D = null
var _core_light: OmniLight3D = null
var _foot_beacon: MeshInstance3D = null


func _ready() -> void:
	add_to_group("player_core")
	current_hp = max_hp

	VisualBuilder.build_core_visual(visual_pivot)
	_cache_evolution_visual_nodes()
	_aura_mesh = VisualBuilder.build_magnet_aura(magnet_aura_root)
	magnet_aura_root.visible = false
	_build_nova_charge_ring()
	_prev_ground_y = MedievalLevelBuilder.get_ground_y(get_tree(), global_position.x, global_position.z)
	_last_furrow_pos = global_position

	EventBus.upgrade_selected.connect(_on_upgrade_selected)
	EventBus.part_attached.connect(_on_parts_changed)
	EventBus.part_detached.connect(_on_parts_changed)
	EventBus.enemy_killed.connect(_on_destruction_enemy_killed)
	EventBus.camp_destroyed.connect(_on_destruction_camp_destroyed)
	_refresh_evolution_and_overload()
	_emit_stats()


func _cache_evolution_visual_nodes() -> void:
	if visual_pivot == null or not is_instance_valid(visual_pivot):
		return
	_core_body_mesh = visual_pivot.get_node_or_null("CoreBody") as MeshInstance3D
	_stage1_veins = visual_pivot.get_node_or_null("Stage1Veins") as Node3D
	_stage2_orbit = visual_pivot.get_node_or_null("Stage2OrbitPivot") as Node3D
	_stage3_crown = visual_pivot.get_node_or_null("Stage3CrownPivot") as Node3D
	_stage4_sparks = visual_pivot.get_node_or_null("Stage4OverloadSparks") as CPUParticles3D
	_boost_trail_fx = visual_pivot.get_node_or_null("BoostTrailFX") as CPUParticles3D
	_core_light = visual_pivot.get_node_or_null("CoreLight") as OmniLight3D
	_foot_beacon = visual_pivot.get_node_or_null("CoreFootBeacon") as MeshInstance3D


func set_world_references(parts_container: Node3D, synergy_mgr: Node) -> void:
	_parts_container = parts_container
	_synergy_manager = synergy_mgr


func get_weapon_damage_mult() -> float:
	return weapon_damage_mult


func get_weapon_fire_rate_mult() -> float:
	var shrine_bonus: float = 0.30 if _shrine_buff_timer > 0.0 else 0.0
	return weapon_fire_rate_mult + shrine_bonus


func get_momentum_ratio() -> float:
	return _momentum


func get_momentum_damage_mult() -> float:
	return 1.0 + _momentum * 1.2


func get_combo_count() -> int:
	return _combo_count


func get_combo_shard_mult() -> float:
	return 1.0 + minf(float(_combo_count) * 0.10, 2.0)


func is_boosting() -> bool:
	return _is_boosting


func get_boost_stamina() -> float:
	return _boost_stamina


func get_evolution_stage() -> int:
	return _evolution_stage


func get_overload_level() -> int:
	return _overload_level


func get_overload_ratio() -> float:
	if socket_manager == null:
		return 0.0
	return clampf(float(socket_manager.get_attached_count()) / 26.0, 0.0, 1.0)


func activate_flame_roller(duration: float = 4.0) -> void:
	_flame_roller_timer = maxf(_flame_roller_timer, duration)
	_flame_trail_timer = 0.0
	_play_core_squash(1.1)


func activate_blade_cyclone(duration: float = 3.5) -> void:
	_blade_cyclone_timer = maxf(_blade_cyclone_timer, duration)
	_blade_slash_timer = 0.0
	_play_core_squash(1.15)


func activate_arcane_maelstrom(duration: float = 4.0) -> void:
	_maelstrom_timer = maxf(_maelstrom_timer, duration)
	_maelstrom_tick_timer = 0.0
	_play_core_squash(1.1)


func trigger_earthquake_leap() -> void:
	_eq_leap_timer = 0.24
	_invuln_timer = maxf(_invuln_timer, 0.35)
	_play_core_squash(1.25)


func register_destruction_credit(points: int = 1) -> void:
	_combo_count += maxi(points, 1)
	_combo_timer = COMBO_WINDOW
	EventBus.combo_updated.emit(_combo_count, get_combo_shard_mult(), 1.0)


func apply_shrine_buff(buff_type: int, duration: float = 20.0) -> void:
	_shrine_buff_type = buff_type
	_shrine_buff_timer = maxf(_shrine_buff_timer, duration)
	current_hp = minf(current_hp + max_hp * 0.20, max_hp)
	add_temp_armor(15.0, duration * 0.5)
	_play_core_squash(1.1)
	EventBus.momentum_updated.emit(_momentum, true)
	_emit_stats()


func apply_forge_temper() -> void:
	current_hp = minf(current_hp + 25.0, max_hp)
	add_temp_armor(25.0, 12.0)
	if socket_manager != null:
		socket_manager.apply_hp_upgrade(part_hp_mult, 0.55)
	if _synergy_manager != null and _synergy_manager.has_method("_check_ranged_merge"):
		_synergy_manager.call("_check_ranged_merge")
	_play_core_squash(1.15)
	_emit_stats()


func collect_rune_shard(amount: int) -> void:
	var scaled_amount: int = maxi(int(round(float(amount) * get_combo_shard_mult())), amount)
	total_shards += scaled_amount
	EventBus.xp_gained.emit(scaled_amount, total_shards)


func get_total_mass() -> float:
	return BASE_MASS + socket_manager.get_total_weight()


func get_speed_ratio() -> float:
	var added_weight: float = maxf(get_total_mass() - BASE_MASS, 0.0)
	var effective_weight: float = added_weight * mass_penalty_reduction
	var ratio: float = BASE_MASS / (BASE_MASS + effective_weight * MASS_PENALTY_FACTOR)
	return clampf(ratio, MIN_SPEED_RATIO, 1.0)


func get_effective_magnet_radius() -> float:
	var base_rad: float = magnet_radius + socket_manager.get_total_magnet_bonus()
	if _shrine_buff_timer > 0.0:
		base_rad *= 1.45
	return base_rad


func _get_world_bound() -> float:
	var tree: SceneTree = get_tree()
	if tree == null:
		return FALLBACK_WORLD_BOUND
	return MedievalLevelBuilder.get_world_bound(tree)


func add_temp_armor(amount: float, duration: float = 6.0) -> void:
	temp_armor = minf(temp_armor + amount, 60.0)
	_temp_armor_timer = maxf(_temp_armor_timer, duration)
	EventBus.temp_armor_changed.emit(temp_armor)


func _build_nova_charge_ring() -> void:
	_nova_charge_mesh = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 0.08
	cyl.radial_segments = 28
	_nova_charge_mesh.mesh = cyl
	_nova_charge_mesh.material_override = VisualBuilder.make_material(VisualBuilder.COL_GOLD, 2.0, 0.0, 0.35, 0.38)
	_nova_charge_mesh.position = Vector3(0.0, -0.42, 0.0)
	_nova_charge_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_nova_charge_mesh.visible = false
	add_child(_nova_charge_mesh)


func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	_shrapnel_cd = maxf(_shrapnel_cd - delta, 0.0)
	_invuln_timer = maxf(_invuln_timer - delta, 0.0)
	_avalanche_cd = maxf(_avalanche_cd - delta, 0.0)
	_dash_timer = maxf(_dash_timer - delta, 0.0)
	if temp_armor > 0.0:
		_temp_armor_timer -= delta
		if _temp_armor_timer <= 0.0:
			temp_armor = 0.0
			EventBus.temp_armor_changed.emit(0.0)
	_tick_ram_cooldowns(delta)

	var input_vec: Vector2 = _read_movement_input()
	var move_dir: Vector3 = Vector3(input_vec.x, 0.0, input_vec.y)
	_update_speed_boost(delta, input_vec)
	var speed_ratio: float = get_speed_ratio()
	var combo_speed_bonus: float = minf(float(_combo_count) * 0.015, 0.18) if _combo_timer > 0.0 else 0.0
	var shrine_speed_mult: float = 1.35 if _shrine_buff_timer > 0.0 else 1.0
	var momentum_speed_bonus: float = 1.0 + _momentum * 0.14
	var boost_speed_mult: float = BOOST_SPEED_MULT if _is_boosting else 1.0
	var flame_speed_mult: float = 1.25 if _flame_roller_timer > 0.0 else 1.0
	var target_max_speed: float = BASE_MAX_SPEED * speed_ratio * (speed_upgrade_mult + socket_manager.get_total_speed_bonus() + combo_speed_bonus) * shrine_speed_mult * momentum_speed_bonus * boost_speed_mult * flame_speed_mult

	var overload_accel_mult: float = 1.0 if _overload_level == 0 else (0.68 if _overload_level == 1 else 0.45)
	var overload_decel_mult: float = 1.0 if _overload_level == 0 else (0.62 if _overload_level == 1 else 0.42)
	if _is_boosting:
		overload_accel_mult = maxf(overload_accel_mult, 1.35)

	var is_dashing: bool = _dash_timer > 0.0
	if is_dashing:
		velocity.x = _dash_vel.x
		velocity.z = _dash_vel.z
	elif move_dir.length_squared() > 0.01:
		var accel: float = BASE_ACCEL * (0.50 + 0.50 * speed_ratio) * overload_accel_mult
		var horiz_v: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
		if horiz_v.length_squared() > 1.0 and horiz_v.normalized().dot(move_dir.normalized()) < 0.0:
			accel *= 1.35
		velocity.x = move_toward(velocity.x, move_dir.x * target_max_speed, accel * delta)
		velocity.z = move_toward(velocity.z, move_dir.z * target_max_speed, accel * delta)
	else:
		var decel: float = BASE_DECEL * (0.55 + 0.45 * speed_ratio) * overload_decel_mult
		velocity.x = move_toward(velocity.x, 0.0, decel * delta)
		velocity.z = move_toward(velocity.z, 0.0, decel * delta)

	velocity.y = 0.0
	move_and_slide()

	_apply_arena_boundary(delta, input_vec, is_dashing)
	var ground_y: float = MedievalLevelBuilder.get_ground_y(get_tree(), global_position.x, global_position.z)
	var eq_hop_y: float = sin((_eq_leap_timer / 0.24) * PI) * 2.2 if _eq_leap_timer > 0.0 else 0.0
	global_position.y = ground_y + 0.78 + eq_hop_y

	_update_momentum_and_combo(delta, ground_y, target_max_speed)
	_update_active_ability_auras(delta)
	_update_evolution_visuals(delta)
	_update_roll_furrows(ground_y)
	_update_visual_roll(delta)
	_process_avalanche_synergy(delta, input_vec)
	_process_magnet_pull(delta)
	_process_shrapnel_input(delta, input_vec)
	_process_core_ramming()

	var spin_mult: float = 9.5 if _blade_cyclone_timer > 0.0 else 1.0
	socket_manager.rotate_y(SOCKET_SPIN_SPEED * spin_mult * delta)
	_emit_motion_audio(delta, target_max_speed)
	_stats_emit_timer += delta
	if _stats_emit_timer >= 0.08:
		_stats_emit_timer = 0.0
		_emit_stats()


func _update_speed_boost(delta: float, input_vec: Vector2) -> void:
	var wants_boost: bool = Input.is_action_pressed("speed_boost") and input_vec.length_squared() > 0.02
	var drain_rate: float = 0.55 if _overload_level == 0 else (0.78 if _overload_level == 1 else 1.05)
	var regen_rate: float = 0.52 if _overload_level == 0 else (0.34 if _overload_level == 1 else 0.20)
	var prev_boosting: bool = _is_boosting
	var prev_stamina: float = _boost_stamina

	if _boost_exhausted and _boost_stamina >= 0.30:
		_boost_exhausted = false

	if wants_boost and not _boost_exhausted and (_is_boosting or _boost_stamina >= BOOST_MIN_START_STAMINA):
		_is_boosting = true
		_boost_stamina = maxf(_boost_stamina - drain_rate * delta, 0.0)
		if _boost_stamina <= 0.001:
			_is_boosting = false
			_boost_exhausted = true
	else:
		_is_boosting = false
		_boost_stamina = minf(_boost_stamina + regen_rate * delta, 1.0)

	if _boost_trail_fx != null and is_instance_valid(_boost_trail_fx):
		_boost_trail_fx.emitting = _is_boosting

	if prev_boosting != _is_boosting or absf(_boost_stamina - prev_stamina) >= 0.04 or (_boost_stamina >= 0.99 and prev_stamina < 0.99):
		EventBus.speed_boost_changed.emit(_boost_stamina, _is_boosting, _boost_exhausted)


func _update_active_ability_auras(delta: float) -> void:
	if _eq_leap_timer > 0.0:
		_eq_leap_timer = maxf(_eq_leap_timer - delta, 0.0)
		if _eq_leap_timer <= 0.0:
			_execute_earthquake_slam()

	if _flame_roller_timer > 0.0:
		_flame_roller_timer = maxf(_flame_roller_timer - delta, 0.0)
		_flame_trail_timer -= delta
		if _flame_trail_timer <= 0.0:
			_flame_trail_timer = 0.26
			EventBus.spawn_fire_zone.emit(global_position, 4.2, 4.5, 22.0)

	if _blade_cyclone_timer > 0.0:
		_blade_cyclone_timer = maxf(_blade_cyclone_timer - delta, 0.0)
		_blade_slash_timer -= delta
		if _blade_slash_timer <= 0.0:
			_blade_slash_timer = 0.24
			var rad: float = socket_manager.get_outer_radius() + 2.4
			var r_sq: float = rad * rad
			for node: Node in get_tree().get_nodes_in_group("enemies"):
				if not is_instance_valid(node):
					continue
				var enemy: Node3D = node as Node3D
				if enemy != null and enemy.global_position.distance_squared_to(global_position) <= r_sq and enemy.has_method("take_damage"):
					var kb: Vector3 = (enemy.global_position - global_position).normalized() * 14.0
					enemy.call("take_damage", 26.0, kb, false)
			for p_node: Node in get_tree().get_nodes_in_group("enemy_projectiles"):
				if is_instance_valid(p_node) and p_node is Node3D and (p_node as Node3D).global_position.distance_squared_to(global_position) <= r_sq:
					if p_node.has_method("destroy_as_intercepted"):
						p_node.call("destroy_as_intercepted")

	if _maelstrom_timer > 0.0:
		_maelstrom_timer = maxf(_maelstrom_timer - delta, 0.0)
		_maelstrom_tick_timer -= delta
		_attract_nearby_loose_parts(22.0)
		if _maelstrom_tick_timer <= 0.0:
			_maelstrom_tick_timer = 0.22
			var v_rad_sq: float = 16.0 * 16.0
			for node: Node in get_tree().get_nodes_in_group("enemies"):
				if not is_instance_valid(node):
					continue
				var enemy: Node3D = node as Node3D
				if enemy != null and enemy.global_position.distance_squared_to(global_position) <= v_rad_sq:
					var pull_dir: Vector3 = (global_position - enemy.global_position).normalized() * 7.5
					if enemy.has_method("apply_vortex_slow"):
						enemy.call("apply_vortex_slow", 0.35, pull_dir)
					elif enemy.has_method("take_damage"):
						enemy.call("take_damage", 10.0, pull_dir, false)
			for p_node: Node in get_tree().get_nodes_in_group("enemy_projectiles"):
				if is_instance_valid(p_node) and p_node is Node3D and (p_node as Node3D).global_position.distance_squared_to(global_position) <= v_rad_sq:
					if p_node.has_method("destroy_as_intercepted"):
						p_node.call("destroy_as_intercepted")


func _execute_earthquake_slam() -> void:
	var fx_parent: Node = get_tree().current_scene
	VisualBuilder.spawn_shockwave_ring(fx_parent, global_position, 14.0, VisualBuilder.COL_GOLD, 0.55)
	VisualBuilder.spawn_burst_particles(fx_parent, global_position, VisualBuilder.COL_GRANITE, 30, 11.5, 0.30)
	EventBus.request_hit_stop.emit(0.05)
	EventBus.request_screen_shake.emit(0.72, 0.35)
	EventBus.earthquake_triggered.emit(global_position, 14.0, 95.0)
	var rad_sq: float = 14.0 * 14.0
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node):
			continue
		var enemy: Node3D = node as Node3D
		if enemy != null and enemy.global_position.distance_squared_to(global_position) <= rad_sq and enemy.has_method("take_damage"):
			var kb: Vector3 = (enemy.global_position - global_position).normalized() * 24.0
			if enemy.has_method("apply_stun"):
				enemy.call("apply_stun", 2.2)
			enemy.call("take_damage", 95.0, kb, false)


func _update_evolution_visuals(delta: float) -> void:
	if _stage2_orbit != null and is_instance_valid(_stage2_orbit) and _stage2_orbit.visible:
		_stage2_orbit.rotate_y(delta * 1.9)
	if _stage3_crown != null and is_instance_valid(_stage3_crown) and _stage3_crown.visible:
		_stage3_crown.rotate_y(-delta * 1.1)
	if _overload_level >= 2 and visual_pivot != null and is_instance_valid(visual_pivot):
		visual_pivot.position = Vector3(randf_range(-0.04, 0.04), randf_range(-0.02, 0.02), randf_range(-0.04, 0.04))
	elif visual_pivot != null and is_instance_valid(visual_pivot):
		visual_pivot.position = Vector3.ZERO


func _emit_motion_audio(delta: float, target_max_speed: float) -> void:
	_motion_audio_timer += delta
	if _motion_audio_timer >= 0.10:
		_motion_audio_timer = 0.0
		var speed: float = Vector2(velocity.x, velocity.z).length()
		var ratio: float = clampf(speed / maxf(target_max_speed, 1.0), 0.0, 1.4)
		EventBus.core_motion_audio.emit(ratio, get_total_mass(), _is_boosting)


func _refresh_evolution_and_overload() -> void:
	if socket_manager == null:
		return
	var attached_parts: Array[BasePart] = socket_manager.get_attached_parts()
	var cnt: int = attached_parts.size()

	var stage: int = 0
	if cnt >= 23:
		stage = 4
	elif cnt >= 15:
		stage = 3
	elif cnt >= 8:
		stage = 2
	elif cnt >= 3:
		stage = 1
	_evolution_stage = stage

	var over_lvl: int = 0
	if cnt >= OVERLOAD_L2_PARTS:
		over_lvl = 2
	elif cnt >= OVERLOAD_L1_PARTS:
		over_lvl = 1
	_overload_level = over_lvl

	var theme: Dictionary = VisualBuilder.get_dominant_theme(attached_parts)
	_dominant_theme = str(theme.get("name", "Runen"))
	var raw_col: Variant = theme.get("color", VisualBuilder.COL_RUNE_BLUE)
	_theme_color = (raw_col as Color) if raw_col is Color else VisualBuilder.COL_RUNE_BLUE
	var overload_factor: float = 1.0 if over_lvl >= 2 else (0.35 if over_lvl == 1 else 0.0)

	if _core_body_mesh != null and is_instance_valid(_core_body_mesh) and _core_body_mesh.material_override is ShaderMaterial:
		var sm: ShaderMaterial = _core_body_mesh.material_override as ShaderMaterial
		sm.set_shader_parameter("evolution_stage", float(_evolution_stage))
		sm.set_shader_parameter("overload_factor", overload_factor)
		sm.set_shader_parameter("vein_color", Vector3(_theme_color.r, _theme_color.g, _theme_color.b))

	if _stage1_veins != null and is_instance_valid(_stage1_veins):
		_stage1_veins.visible = _evolution_stage >= 1
	if _stage2_orbit != null and is_instance_valid(_stage2_orbit):
		_stage2_orbit.visible = _evolution_stage >= 2
	if _stage3_crown != null and is_instance_valid(_stage3_crown):
		_stage3_crown.visible = _evolution_stage >= 3
	if _stage4_sparks != null and is_instance_valid(_stage4_sparks):
		_stage4_sparks.emitting = _evolution_stage >= 4
	if _core_light != null and is_instance_valid(_core_light):
		_core_light.light_color = Color(1.0, 0.34, 0.16, 1.0) if over_lvl >= 2 else _theme_color
		_core_light.light_energy = 1.5 + float(_evolution_stage) * 0.28

	EventBus.core_evolution_changed.emit(_evolution_stage, _dominant_theme, _theme_color)
	EventBus.overload_changed.emit(_overload_level, get_overload_ratio(), cnt)


func _update_momentum_and_combo(delta: float, ground_y: float, target_max_speed: float) -> void:
	if _shrine_buff_timer > 0.0:
		_shrine_buff_timer = maxf(_shrine_buff_timer - delta, 0.0)
	var slope_drop: float = _prev_ground_y - ground_y
	_prev_ground_y = ground_y
	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	var mass_factor: float = clampf(get_total_mass() / 16.0, 0.8, 1.55)
	var prev_momentum: float = _momentum
	if slope_drop > 0.008 and horiz_speed > 3.5:
		_momentum = minf(_momentum + slope_drop * 1.15 * mass_factor + delta * 0.25, 1.0)
	elif horiz_speed >= maxf(target_max_speed * 0.72, 6.0):
		_momentum = minf(_momentum + delta * 0.28 * mass_factor, 1.0)
	else:
		_momentum = maxf(_momentum - delta * 0.34, 0.0)

	_momentum_emit_timer += delta
	if _momentum_emit_timer >= 0.08 or absf(_momentum - prev_momentum) >= 0.08:
		_momentum_emit_timer = 0.0
		EventBus.momentum_updated.emit(_momentum, _shrine_buff_timer > 0.0)

	if _combo_count > 0:
		_combo_timer = maxf(_combo_timer - delta, 0.0)
		if _combo_timer <= 0.0:
			_combo_count = 0
			EventBus.combo_updated.emit(0, 1.0, 0.0)
		elif _momentum_emit_timer == 0.0:
			EventBus.combo_updated.emit(_combo_count, get_combo_shard_mult(), clampf(_combo_timer / COMBO_WINDOW, 0.0, 1.0))


func _update_roll_furrows(ground_y: float) -> void:
	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	if horiz_speed < FURROW_MIN_SPEED and _momentum < 0.35:
		return
	var dist_sq: float = Vector2(global_position.x - _last_furrow_pos.x, global_position.z - _last_furrow_pos.z).length_squared()
	if dist_sq < (FURROW_STEP_DIST * FURROW_STEP_DIST):
		return
	_last_furrow_pos = global_position
	var container: Node = get_tree().current_scene
	if container == null:
		return
	if _furrow_mesh == null:
		_furrow_mesh = CylinderMesh.new()
		_furrow_mesh.top_radius = 0.92
		_furrow_mesh.bottom_radius = 1.05
		_furrow_mesh.height = 0.03
		_furrow_mesh.radial_segments = 10
		_furrow_mat = VisualBuilder.make_material(Color(0.19, 0.15, 0.11, 1.0), 0.0, 0.0, 0.96, 0.46)
	var disc: MeshInstance3D = null
	if _furrow_pool.size() < FURROW_POOL_SIZE:
		disc = MeshInstance3D.new()
		disc.mesh = _furrow_mesh
		disc.material_override = _furrow_mat
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		container.add_child(disc)
		_furrow_pool.append(disc)
	else:
		disc = _furrow_pool[_furrow_idx % FURROW_POOL_SIZE]
		_furrow_idx = (_furrow_idx + 1) % FURROW_POOL_SIZE
	if disc != null and is_instance_valid(disc):
		var scale_w: float = clampf(0.85 + (get_total_mass() - 10.0) * 0.03 + _momentum * 0.35, 0.85, 1.65)
		disc.scale = Vector3(scale_w, 1.0, scale_w)
		disc.global_position = Vector3(global_position.x, ground_y + 0.03, global_position.z)


func _apply_arena_boundary(delta: float, input_vec: Vector2, is_dashing: bool) -> void:
	_boundary_thud_cd = maxf(_boundary_thud_cd - delta, 0.0)
	var world_bound: float = _get_world_bound()
	if global_position.x > -world_bound and global_position.x < world_bound and global_position.z > -world_bound and global_position.z < world_bound:
		return

	var res_x: Vector4 = _resolve_boundary_axis(global_position.x, velocity.x, _dash_vel.x, input_vec.x, world_bound, is_dashing)
	var res_z: Vector4 = _resolve_boundary_axis(global_position.z, velocity.z, _dash_vel.z, input_vec.y, world_bound, is_dashing)

	global_position.x = res_x.x
	global_position.z = res_z.x
	velocity.x = res_x.y
	velocity.z = res_z.y

	if is_dashing:
		_dash_vel.x = res_x.z
		_dash_vel.z = res_z.z
		if _dash_vel.length_squared() < 4.0:
			_dash_timer = 0.0
			_dash_vel = Vector3.ZERO
		else:
			velocity.x = _dash_vel.x
			velocity.z = _dash_vel.z

	var max_impact_speed: float = maxf(res_x.w, res_z.w)
	if max_impact_speed >= BOUNDARY_THUD_MIN_SPEED and _boundary_thud_cd <= 0.0:
		_boundary_thud_cd = BOUNDARY_THUD_COOLDOWN
		var speed_t: float = clampf((max_impact_speed - BOUNDARY_THUD_MIN_SPEED) / 14.0, 0.0, 1.0)
		EventBus.request_screen_shake.emit(lerpf(0.14, 0.28, speed_t), 0.12)
		SoundManager.play_sfx("stone_crash", lerpf(-10.0, -4.5, speed_t))
		_play_core_squash(lerpf(0.40, 0.70, speed_t))


func _resolve_boundary_axis(pos: float, vel: float, dash_vel_axis: float, input_axis: float, limit: float, is_dashing: bool) -> Vector4:
	if pos > -limit and pos < limit:
		return Vector4(pos, vel, dash_vel_axis, 0.0)

	var clamped_pos: float = clampf(pos, -limit, limit)
	var wall_normal: float = -1.0 if pos >= limit else 1.0
	var outward_speed: float = -vel * wall_normal
	var outward_input: float = -input_axis * wall_normal
	var new_vel: float = vel
	var new_dash_vel: float = dash_vel_axis
	var impact_speed: float = maxf(outward_speed, 0.0)

	if is_dashing:
		var outward_dash: float = -dash_vel_axis * wall_normal
		if outward_dash > 0.0:
			impact_speed = maxf(impact_speed, outward_dash)
			new_dash_vel = 0.0
		if outward_speed > 0.0:
			new_vel = wall_normal * maxf(outward_speed * BOUNCE_RESTITUTION, BOUNCE_MIN_NUDGE)
	else:
		if outward_speed > 0.0:
			var bounced_speed: float = outward_speed * BOUNCE_RESTITUTION
			if outward_input > 0.05:
				bounced_speed = maxf(bounced_speed, BOUNCE_MIN_NUDGE)
			new_vel = wall_normal * bounced_speed
		elif outward_input > 0.05 and (-new_vel * wall_normal) > -BOUNCE_MIN_NUDGE:
			new_vel = wall_normal * BOUNCE_MIN_NUDGE

	return Vector4(clamped_pos, new_vel, new_dash_vel, impact_speed)


func _read_movement_input() -> Vector2:
	var x: float = Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	var y: float = Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
	var vec: Vector2 = Vector2(x, y)
	if vec.length_squared() > 1.0:
		vec = vec.normalized()
	return vec


func _update_visual_roll(delta: float) -> void:
	var horiz_vel: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var speed: float = horiz_vel.length()
	if speed > 0.15:
		var roll_axis: Vector3 = Vector3.UP.cross(horiz_vel.normalized()).normalized()
		if roll_axis.length_squared() > 0.01:
			visual_pivot.rotate(roll_axis, (speed / 0.78) * delta)
	var target_tilt_x: float = clampf(velocity.z * 0.0085, -0.10, 0.10)
	var target_tilt_z: float = clampf(-velocity.x * 0.0085, -0.10, 0.10)
	socket_manager.rotation.x = lerpf(socket_manager.rotation.x, target_tilt_x, minf(delta * 8.0, 1.0))
	socket_manager.rotation.z = lerpf(socket_manager.rotation.z, target_tilt_z, minf(delta * 8.0, 1.0))


func _play_core_squash(intensity: float = 1.0) -> void:
	if visual_pivot == null or not is_instance_valid(visual_pivot):
		return
	if _squash_tween != null and _squash_tween.is_running():
		_squash_tween.kill()
	var stretch: float = 1.0 + 0.24 * intensity
	var compress: float = 1.0 - 0.18 * intensity
	visual_pivot.scale = Vector3(stretch, compress, stretch)
	_squash_tween = create_tween()
	_squash_tween.tween_property(visual_pivot, "scale", Vector3(0.90, 1.14, 0.90), 0.08).set_ease(Tween.EASE_OUT)
	_squash_tween.tween_property(visual_pivot, "scale", Vector3.ONE, 0.13).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func _process_avalanche_synergy(delta: float, input_vec: Vector2) -> void:
	if _synergy_manager == null or not _synergy_manager.has_method("has_avalanche_mass"):
		return
	if not (_synergy_manager.call("has_avalanche_mass") as bool):
		_peak_recent_speed = 0.0
		return

	var current_speed: float = Vector2(velocity.x, velocity.z).length()
	_peak_recent_speed = maxf(_peak_recent_speed - delta * 2.2, current_speed)

	if _peak_recent_speed >= AVALANCHE_PEAK_THRESHOLD and current_speed <= AVALANCHE_STOP_THRESHOLD and input_vec.length_squared() < 0.05 and _avalanche_cd <= 0.0:
		_trigger_avalanche_earthquake()


func _trigger_avalanche_earthquake() -> void:
	_avalanche_cd = AVALANCHE_COOLDOWN
	_peak_recent_speed = 0.0

	var stone_count: int = 10
	if _synergy_manager != null and _synergy_manager.has_method("get_stone_count"):
		stone_count = _synergy_manager.call("get_stone_count") as int

	var quake_damage: float = AVALANCHE_BASE_DAMAGE + float(stone_count) * AVALANCHE_PER_STONE_DAMAGE
	var fx_parent: Node = get_tree().current_scene
	VisualBuilder.spawn_shockwave_ring(fx_parent, global_position, AVALANCHE_RADIUS, VisualBuilder.COL_GRANITE, 0.5)
	VisualBuilder.spawn_burst_particles(fx_parent, global_position, VisualBuilder.COL_GRANITE, 24, 10.0, 0.28)
	EventBus.request_hit_stop.emit(0.04)
	EventBus.request_screen_shake.emit(0.55, 0.32)
	EventBus.earthquake_triggered.emit(global_position, AVALANCHE_RADIUS, quake_damage)

	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node):
			continue
		var enemy: Node3D = node as Node3D
		if enemy == null:
			continue
		var delta_xz: Vector3 = Vector3(enemy.global_position.x - global_position.x, 0.0, enemy.global_position.z - global_position.z)
		if delta_xz.length() <= AVALANCHE_RADIUS and enemy.has_method("take_damage"):
			var kb_dir: Vector3 = delta_xz.normalized() if delta_xz.length_squared() > 0.01 else Vector3.FORWARD
			enemy.call("take_damage", quake_damage, kb_dir * AVALANCHE_KNOCKBACK, false)


func _process_magnet_pull(_delta: float) -> void:
	var pulling: bool = Input.is_action_pressed("magnet_pull")
	magnet_aura_root.visible = pulling
	SoundManager.set_magnet_hum_active(pulling)
	if pulling and _aura_mesh != null:
		var eff_radius: float = get_effective_magnet_radius()
		var pulse: float = 1.0 + sin(Time.get_ticks_msec() * 0.01) * 0.06
		_aura_mesh.scale = Vector3(eff_radius * pulse, 1.0, eff_radius * pulse)
		_attract_nearby_loose_parts(eff_radius)
	elif Input.is_action_just_released("magnet_pull"):
		socket_manager.cancel_all_pulling_reservations()


func _attract_nearby_loose_parts(eff_radius: float) -> void:
	var radius_sq: float = eff_radius * eff_radius
	for node: Node in get_tree().get_nodes_in_group("loose_parts"):
		if not is_instance_valid(node):
			continue
		var part: BasePart = node as BasePart
		if part == null:
			continue
		if not part.can_be_magnet_pulled():
			continue
		var dx: float = part.global_position.x - global_position.x
		var dz: float = part.global_position.z - global_position.z
		if dx * dx + dz * dz <= radius_sq:
			var sock_idx: int = socket_manager.request_socket_for_part(part)
			if sock_idx != -1:
				var sock_node: Node3D = socket_manager.get_socket_node(sock_idx)
				part.start_pull(sock_node, sock_idx, socket_manager, self)


func _get_aim_direction(input_vec: Vector2) -> Vector3:
	var vp: Viewport = get_viewport()
	if vp != null:
		var cam: Camera3D = vp.get_camera_3d()
		if cam != null:
			var mouse_pos: Vector2 = vp.get_mouse_position()
			var ray_origin: Vector3 = cam.project_ray_origin(mouse_pos)
			var ray_dir: Vector3 = cam.project_ray_normal(mouse_pos)
			var ground_plane: Plane = Plane(Vector3.UP, global_position.y)
			var hit_variant: Variant = ground_plane.intersects_ray(ray_origin, ray_dir)
			if hit_variant is Vector3:
				var hit_pt: Vector3 = hit_variant as Vector3
				var to_mouse: Vector3 = Vector3(hit_pt.x - global_position.x, 0.0, hit_pt.z - global_position.z)
				if to_mouse.length_squared() > 0.25:
					return to_mouse.normalized()
	var move_dir: Vector3 = Vector3(input_vec.x, 0.0, input_vec.y)
	if move_dir.length_squared() > 0.04:
		return move_dir.normalized()
	var vel_dir: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	if vel_dir.length_squared() > 0.2:
		return vel_dir.normalized()
	return Vector3.FORWARD


func _process_shrapnel_input(delta: float, input_vec: Vector2) -> void:
	if Input.is_action_just_pressed("shrapnel_blast"):
		_shrapnel_holding = true
		_shrapnel_hold_time = 0.0
		_nova_fired_while_holding = false

	if _shrapnel_holding and Input.is_action_pressed("shrapnel_blast"):
		_shrapnel_hold_time += delta
		if _nova_charge_mesh != null:
			if _shrapnel_hold_time >= 0.08 and _shrapnel_cd <= 0.0 and socket_manager.get_attached_count() > 0 and not _nova_fired_while_holding:
				var ratio: float = clampf(_shrapnel_hold_time / NOVA_HOLD_THRESHOLD, 0.1, 1.0)
				_nova_charge_mesh.visible = true
				var ring_s: float = lerpf(1.6, NOVA_RADIUS * 0.65, ratio)
				_nova_charge_mesh.scale = Vector3(ring_s, 1.0, ring_s)
			else:
				_nova_charge_mesh.visible = false

		if _shrapnel_hold_time >= NOVA_HOLD_THRESHOLD and not _nova_fired_while_holding:
			_nova_fired_while_holding = true
			if _nova_charge_mesh != null:
				_nova_charge_mesh.visible = false
			_fire_emergency_nova()
		return

	if _shrapnel_holding and not Input.is_action_pressed("shrapnel_blast"):
		_shrapnel_holding = false
		if _nova_charge_mesh != null:
			_nova_charge_mesh.visible = false
		if not _nova_fired_while_holding:
			_fire_targeted_salvo(input_vec)
		_shrapnel_hold_time = 0.0


func _fire_targeted_salvo(input_vec: Vector2) -> void:
	if _shrapnel_cd > 0.0 or socket_manager.get_attached_count() <= 0:
		return
	var aim_dir: Vector3 = _get_aim_direction(input_vec)
	var fired_count: int = socket_manager.fire_targeted_salvo(global_position, aim_dir, SALVO_MAX_PARTS, shrapnel_damage_mult, _parts_container)
	if fired_count <= 0:
		return

	_shrapnel_cd = minf(SALVO_COOLDOWN, shrapnel_cooldown_duration)
	var move_dir: Vector3 = Vector3(input_vec.x, 0.0, input_vec.y)
	var dash_dir: Vector3 = move_dir.normalized() if move_dir.length_squared() > 0.04 else -aim_dir
	_dash_vel = dash_dir * DASH_SPEED
	_dash_timer = DASH_DURATION
	_invuln_timer = maxf(_invuln_timer, DASH_IFRAMES)

	var fx_parent: Node = get_tree().current_scene
	VisualBuilder.spawn_burst_particles(fx_parent, global_position, VisualBuilder.COL_RUNE_BLUE, 14, 8.0, 0.18)
	_play_core_squash(0.95)
	SoundManager.play_sfx("salvo_fire", -1.5)
	EventBus.request_screen_shake.emit(0.32, 0.16)
	EventBus.shrapnel_fired.emit(global_position, fired_count)


func _fire_emergency_nova() -> void:
	if _shrapnel_cd > 0.0 or socket_manager.get_attached_count() <= 0:
		return
	_shrapnel_cd = maxf(NOVA_COOLDOWN, shrapnel_cooldown_duration)
	var fired_count: int = socket_manager.blast_all_parts(global_position, shrapnel_damage_mult * 1.15, _parts_container)
	if fired_count <= 0:
		return

	var fx_parent: Node = get_tree().current_scene
	VisualBuilder.spawn_shockwave_ring(fx_parent, global_position, NOVA_RADIUS, VisualBuilder.COL_RUNE_BLUE, 0.45)
	VisualBuilder.spawn_burst_particles(fx_parent, global_position, VisualBuilder.COL_GOLD, 24, 10.5, 0.24)
	_play_core_squash(1.2)
	SoundManager.play_sfx("nova_blast", -0.5, false)

	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node):
			continue
		var enemy: Node3D = node as Node3D
		if enemy == null:
			continue
		var delta_xz: Vector3 = Vector3(enemy.global_position.x - global_position.x, 0.0, enemy.global_position.z - global_position.z)
		if delta_xz.length() <= NOVA_RADIUS and enemy.has_method("take_damage"):
			var kb_dir: Vector3 = delta_xz.normalized() if delta_xz.length_squared() > 0.01 else Vector3.FORWARD
			if enemy.has_method("on_shrapnel_hit"):
				enemy.call("on_shrapnel_hit")
			enemy.call("take_damage", SHRAPNEL_INNER_DAMAGE * 1.25 * shrapnel_damage_mult, kb_dir * 22.0, false)

	for node: Node in get_tree().get_nodes_in_group("enemy_projectiles"):
		if not is_instance_valid(node):
			continue
		var proj: Node3D = node as Node3D
		if proj != null and proj.global_position.distance_to(global_position) <= NOVA_RADIUS:
			if proj.has_method("destroy_as_intercepted"):
				proj.call("destroy_as_intercepted")

	EventBus.request_hit_stop.emit(0.05)
	EventBus.request_screen_shake.emit(0.65, 0.30)
	EventBus.shrapnel_fired.emit(global_position, fired_count)


func _tick_ram_cooldowns(delta: float) -> void:
	if _ram_cooldowns.is_empty():
		return
	var to_remove: Array[int] = []
	for key: Variant in _ram_cooldowns.keys():
		var id: int = key as int
		var rem: float = (_ram_cooldowns[id] as float) - delta
		if rem <= 0.0:
			to_remove.append(id)
		else:
			_ram_cooldowns[id] = rem
	for id: int in to_remove:
		_ram_cooldowns.erase(id)


func _process_core_ramming() -> void:
	var speed: float = Vector2(velocity.x, velocity.z).length()
	if speed < 2.2:
		return
	var momentum_mult: float = get_momentum_damage_mult()
	var boost_mult: float = BOOST_RAM_MULT if _is_boosting else 1.0
	var flame_mult: float = 2.0 if _flame_roller_timer > 0.0 else 1.0
	var total_ram_mult: float = momentum_mult * boost_mult * flame_mult
	for body: Node3D in ram_area.get_overlapping_bodies():
		if body.is_in_group("enemies") and body.has_method("take_damage"):
			var id: int = body.get_instance_id()
			if _ram_cooldowns.has(id):
				continue
			_ram_cooldowns[id] = CORE_RAM_COOLDOWN
			var kb_dir: Vector3 = Vector3(body.global_position.x - global_position.x, 0.0, body.global_position.z - global_position.z).normalized()
			body.call("take_damage", CORE_RAM_DAMAGE * total_ram_mult, kb_dir * (7.5 * total_ram_mult), _flame_roller_timer > 0.0)
			EventBus.heavy_impact_audio.emit(clampf(total_ram_mult * 0.5, 0.2, 1.0), get_total_mass(), "stone")
			_play_core_squash(0.75)
		elif (body.is_in_group("destructible_camps") or body.is_in_group("world_pois")) and body.has_method("take_damage"):
			var camp_id: int = body.get_instance_id()
			if _ram_cooldowns.has(camp_id):
				continue
			_ram_cooldowns[camp_id] = CORE_RAM_COOLDOWN
			body.call("take_damage", CORE_RAM_DAMAGE * 1.4 * total_ram_mult)
			EventBus.heavy_impact_audio.emit(clampf(total_ram_mult * 0.65, 0.3, 1.0), get_total_mass(), "stone")
			_play_core_squash(0.85)


func take_damage(amount: float, knockback: Vector3 = Vector3.ZERO) -> void:
	if _is_dead or _invuln_timer > 0.0:
		return
	_invuln_timer = INVULN_DURATION
	var remaining_dmg: float = amount
	if temp_armor > 0.0:
		var absorbed: float = minf(temp_armor, remaining_dmg)
		temp_armor -= absorbed
		remaining_dmg -= absorbed
		EventBus.temp_armor_changed.emit(temp_armor)
	current_hp = maxf(current_hp - remaining_dmg, 0.0)
	velocity += Vector3(knockback.x, 0.0, knockback.z) * 0.45

	VisualBuilder.flash_node_meshes(visual_pivot, 0.09)
	_play_core_squash(1.1)
	if _overload_level >= 2 and amount >= 22.0 and socket_manager != null and socket_manager.get_attached_count() > 0:
		var aim_away: Vector3 = Vector3(-knockback.x, 0.0, -knockback.z).normalized()
		socket_manager.fire_targeted_salvo(global_position, aim_away, 2, 0.6, _parts_container)
	EventBus.request_hit_stop.emit(0.04)
	EventBus.request_screen_shake.emit(0.42, 0.22)
	EventBus.core_damaged.emit(current_hp, max_hp, amount)
	_emit_stats()

	if current_hp <= 0.0:
		_die()


func _die() -> void:
	if _is_dead:
		return
	_is_dead = true
	SoundManager.set_magnet_hum_active(false)
	VisualBuilder.spawn_burst_particles(get_tree().current_scene, global_position, VisualBuilder.COL_RUNE_BLUE, 30, 10.0, 0.28)
	var spawner_nodes: Array[Node] = get_tree().get_nodes_in_group("wave_spawner")
	var wave_num: int = 1
	var kills: int = 0
	if not spawner_nodes.is_empty():
		var spawner: Node = spawner_nodes[0]
		if "current_wave_number" in spawner:
			wave_num = spawner.get("current_wave_number") as int
		if "total_kills" in spawner:
			kills = spawner.get("total_kills") as int
	EventBus.game_over.emit(wave_num, kills, total_shards)


func _on_parts_changed(_part: Node3D, _data: Resource, _sock_idx: int) -> void:
	_refresh_evolution_and_overload()
	_emit_stats()


func _on_upgrade_selected(upgrade: Resource) -> void:
	var upg: UpgradeData = upgrade as UpgradeData
	if upg == null:
		return
	match upg.stat_type:
		UpgradeData.StatType.MAGNET_POWER:
			magnet_radius *= (1.0 + upg.value)
		UpgradeData.StatType.CORE_HP:
			max_hp += upg.value
			current_hp = minf(current_hp + max_hp * 0.4, max_hp)
		UpgradeData.StatType.AGILITY:
			speed_upgrade_mult += 0.15
			mass_penalty_reduction = maxf(mass_penalty_reduction * (1.0 - upg.value), 0.3)
		UpgradeData.StatType.SHRAPNEL_POWER:
			shrapnel_damage_mult += upg.value
			shrapnel_cooldown_duration = maxf(shrapnel_cooldown_duration * 0.8, 0.85)
		UpgradeData.StatType.PART_ARMOR:
			part_hp_mult += upg.value
			socket_manager.apply_hp_upgrade(part_hp_mult, 0.5)
		UpgradeData.StatType.WEAPON_POWER:
			weapon_damage_mult += upg.value
			weapon_fire_rate_mult += 0.2
	_emit_stats()


func _emit_stats() -> void:
	var cd_ratio: float = 1.0 - clampf(_shrapnel_cd / maxf(shrapnel_cooldown_duration, 0.1), 0.0, 1.0)
	EventBus.core_stats_changed.emit(
		current_hp,
		max_hp,
		get_total_mass(),
		get_speed_ratio(),
		socket_manager.get_attached_count(),
		socket_manager.get_max_sockets(),
		cd_ratio
	)


func _on_destruction_enemy_killed(_enemy: Node3D, _data: Resource, _pos: Vector3) -> void:
	register_destruction_credit(1)


func _on_destruction_camp_destroyed(_pos: Vector3) -> void:
	register_destruction_credit(2)


func _exit_tree() -> void:
	SoundManager.set_magnet_hum_active(false)
	for disc: MeshInstance3D in _furrow_pool:
		if is_instance_valid(disc):
			disc.queue_free()
	_furrow_pool.clear()
	_furrow_mesh = null
	_furrow_mat = null
	if EventBus.upgrade_selected.is_connected(_on_upgrade_selected):
		EventBus.upgrade_selected.disconnect(_on_upgrade_selected)
	if EventBus.part_attached.is_connected(_on_parts_changed):
		EventBus.part_attached.disconnect(_on_parts_changed)
	if EventBus.part_detached.is_connected(_on_parts_changed):
		EventBus.part_detached.disconnect(_on_parts_changed)
	if EventBus.enemy_killed.is_connected(_on_destruction_enemy_killed):
		EventBus.enemy_killed.disconnect(_on_destruction_enemy_killed)
	if EventBus.camp_destroyed.is_connected(_on_destruction_camp_destroyed):
		EventBus.camp_destroyed.disconnect(_on_destruction_camp_destroyed)

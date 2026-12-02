class_name PartWeapon
extends Node3D

## Steuert Fernkampf-Module (Balliste, Katapult, Tribok) mit Ziel-Priorisierung, Vorhalt und Buff-Feedback.

const TURRET_TURN_SPEED: float = 9.0
const RECOIL_OFFSET: float = 0.16
const DEFAULT_ARC_HEIGHT: float = 4.2
const TREBUCHET_ARC_HEIGHT: float = 6.8
const MUZZLE_HEIGHT_OFFSET: float = 0.55
const TARGET_HEIGHT_OFFSET: float = 0.45

const BOSS_PRIORITY_BONUS: float = 14.0
const SIEGE_PRIORITY_BONUS: float = 9.0
const BANNER_PRIORITY_BONUS: float = 8.0
const LANCER_CHARGE_PRIORITY_BONUS: float = 6.5
const RANGED_PRIORITY_BONUS: float = 5.0
const LANCER_PRIORITY_BONUS: float = 3.0
const CORE_THREAT_RADIUS: float = 5.5
const CORE_THREAT_MAX_BONUS: float = 14.0
const MAX_LEAD_TIME: float = 0.55
const BUFF_CHECK_INTERVAL: float = 0.30
const TARGET_SCAN_INTERVAL: float = 0.10

var _data: PartData = null
var _turret_pivot: Node3D = null
var _cooldown_timer: float = 0.0
var _base_part: Node3D = null
var _recoil_tween: Tween = null
var _buff_ring: MeshInstance3D = null
var _buff_mat: StandardMaterial3D = null
var _buff_check_timer: float = 0.0
var _buff_pulse_phase: float = 0.0
var _cached_crystal_bonus: float = 0.0
var _cached_fire_rate_mult: float = 1.0
var _core_ref: Node3D = null
var _cached_target: Node3D = null
var _target_scan_timer: float = 0.0


func setup(data: PartData, turret_pivot: Node3D, owner_part: Node3D) -> void:
	_data = data
	_turret_pivot = turret_pivot
	_base_part = owner_part
	_buff_check_timer = 0.0
	_cached_target = null
	_target_scan_timer = randf_range(0.0, TARGET_SCAN_INTERVAL)
	if _recoil_tween != null and _recoil_tween.is_running():
		_recoil_tween.kill()
	if _data != null and _data.fire_rate > 0.0:
		_cooldown_timer = randf_range(0.1, 0.5 / _data.fire_rate)


func _physics_process(delta: float) -> void:
	if _data == null or _base_part == null or not is_instance_valid(_base_part):
		_set_buff_ring_visible(false)
		_cached_target = null
		return
	if _data.category != PartData.PartCategory.RANGED:
		_set_buff_ring_visible(false)
		return
	if not _base_part.has_method("is_attached") or not (_base_part.call("is_attached") as bool):
		_set_buff_ring_visible(false)
		_cached_target = null
		return

	_cooldown_timer = maxf(_cooldown_timer - delta, 0.0)
	_target_scan_timer = maxf(_target_scan_timer - delta, 0.0)
	var core_node: Node3D = _get_core_node()
	_update_buff_feedback(delta, core_node)

	var target: Node3D = _get_cached_or_scan_target(core_node)
	if target == null:
		return

	var spawn_origin: Vector3 = global_position + Vector3(0.0, MUZZLE_HEIGHT_OFFSET, 0.0)
	var predicted_pos: Vector3 = _predict_target_position(target, spawn_origin)
	_aim_turret_at(predicted_pos, delta)

	if _cooldown_timer <= 0.0:
		_fire_at(predicted_pos, core_node)


func _get_core_node() -> Node3D:
	if _core_ref != null and is_instance_valid(_core_ref) and _core_ref.is_inside_tree():
		return _core_ref
	var cores: Array[Node] = get_tree().get_nodes_in_group("player_core")
	if cores.is_empty():
		_core_ref = null
		return null
	var raw_core: Node = cores[0]
	if not is_instance_valid(raw_core):
		_core_ref = null
		return null
	_core_ref = raw_core as Node3D
	return _core_ref


func _get_cached_or_scan_target(core_node: Node3D) -> Node3D:
	if _cached_target != null and is_instance_valid(_cached_target) and _cached_target.is_inside_tree():
		var dead_cached: bool = "_is_dead" in _cached_target and (_cached_target.get("_is_dead") as bool)
		if not dead_cached:
			var dx: float = _cached_target.global_position.x - global_position.x
			var dz: float = _cached_target.global_position.z - global_position.z
			var max_range_sq: float = _data.projectile_range * _data.projectile_range
			if (dx * dx + dz * dz) <= max_range_sq and _target_scan_timer > 0.0:
				return _cached_target
	_target_scan_timer = TARGET_SCAN_INTERVAL
	_cached_target = _find_priority_target(core_node)
	return _cached_target


func _find_priority_target(core_node: Node3D) -> Node3D:
	var best_enemy: Node3D = null
	var best_score: float = -INF
	var max_range_sq: float = _data.projectile_range * _data.projectile_range
	var my_pos: Vector3 = global_position
	var core_pos: Vector3 = core_node.global_position if core_node != null else my_pos

	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node):
			continue
		if "_is_dead" in node and (node.get("_is_dead") as bool):
			continue
		var enemy: Node3D = node as Node3D
		if enemy == null:
			continue
		var dx: float = enemy.global_position.x - my_pos.x
		var dz: float = enemy.global_position.z - my_pos.z
		var dist_sq: float = dx * dx + dz * dz
		if dist_sq > max_range_sq:
			continue
		var score: float = _score_target(enemy, sqrt(dist_sq), core_pos)
		if score > best_score:
			best_score = score
			best_enemy = enemy
	return best_enemy


func _score_target(enemy: Node3D, weapon_dist: float, core_pos: Vector3) -> float:
	if not is_instance_valid(enemy):
		return -INF
	var tier_bonus: float = 0.0
	if enemy.is_in_group("bosses") or enemy.is_in_group("boss"):
		tier_bonus = BOSS_PRIORITY_BONUS
	elif enemy is BaseEnemy:
		var base_enemy: BaseEnemy = enemy as BaseEnemy
		var edata: EnemyData = base_enemy.enemy_data
		if edata != null:
			if base_enemy.enemy_role == BaseEnemy.EnemyRole.BANNER_BEARER:
				tier_bonus = BANNER_PRIORITY_BONUS
			elif edata.enemy_type == EnemyData.EnemyType.SIEGE_CATAPULT:
				tier_bonus = SIEGE_PRIORITY_BONUS
			elif edata.enemy_type == EnemyData.EnemyType.LANCER:
				var lancer_state_val: Variant = base_enemy.get("_lancer_state")
				var lancer_state: int = lancer_state_val as int if lancer_state_val is int else 0
				tier_bonus = LANCER_CHARGE_PRIORITY_BONUS if lancer_state > 0 else LANCER_PRIORITY_BONUS
			elif edata.is_ranged:
				tier_bonus = RANGED_PRIORITY_BONUS

	var cdx: float = enemy.global_position.x - core_pos.x
	var cdz: float = enemy.global_position.z - core_pos.z
	var core_dist: float = sqrt(cdx * cdx + cdz * cdz)
	var close_threat_bonus: float = clampf((CORE_THREAT_RADIUS - core_dist) / CORE_THREAT_RADIUS, 0.0, 1.0) * CORE_THREAT_MAX_BONUS
	return tier_bonus + close_threat_bonus - weapon_dist


func _predict_target_position(target: Node3D, origin: Vector3) -> Vector3:
	if not is_instance_valid(target):
		return origin
	var target_pos: Vector3 = target.global_position
	var target_vel: Vector3 = Vector3.ZERO
	if target is CharacterBody3D:
		var body: CharacterBody3D = target as CharacterBody3D
		target_vel = Vector3(body.velocity.x, 0.0, body.velocity.z)
	var flat_delta: Vector3 = Vector3(target_pos.x - origin.x, 0.0, target_pos.z - origin.z)
	var dist: float = flat_delta.length()
	var proj_speed: float = maxf(_data.projectile_speed, 1.0)
	var lead_time: float = clampf(dist / proj_speed, 0.0, MAX_LEAD_TIME)
	return target_pos + target_vel * lead_time


func _aim_turret_at(target_pos: Vector3, delta: float) -> void:
	if _turret_pivot == null or not is_instance_valid(_turret_pivot):
		return
	if _turret_pivot == _base_part:
		return
	var dir: Vector3 = Vector3(target_pos.x - global_position.x, 0.0, target_pos.z - global_position.z)
	if dir.length_squared() < 0.01:
		return
	var target_world_yaw: float = atan2(dir.x, dir.z)
	var parent_raw: Node = _turret_pivot.get_parent()
	var parent_node: Node3D = parent_raw as Node3D if is_instance_valid(parent_raw) else null
	var parent_yaw: float = parent_node.global_rotation.y if parent_node != null else 0.0
	var target_local_yaw: float = target_world_yaw - parent_yaw
	_turret_pivot.rotation.y = lerp_angle(_turret_pivot.rotation.y, target_local_yaw, minf(delta * TURRET_TURN_SPEED, 1.0))


func _query_combat_multipliers(core_node: Node3D) -> Dictionary:
	var fire_rate_mult: float = 1.0
	var dmg_mult: float = 1.0
	var crystal_bonus: float = 0.0

	if core_node != null and is_instance_valid(core_node):
		if core_node.has_method("get_weapon_fire_rate_mult"):
			fire_rate_mult = core_node.call("get_weapon_fire_rate_mult") as float
		if core_node.has_method("get_weapon_damage_mult"):
			dmg_mult = core_node.call("get_weapon_damage_mult") as float
		var raw_sock_mgr: Variant = core_node.get("socket_manager")
		if is_instance_valid(raw_sock_mgr):
			var sock_mgr: Node = raw_sock_mgr as Node
			if sock_mgr != null and sock_mgr.has_method("get_adjacent_fire_rate_bonus"):
				crystal_bonus = sock_mgr.call("get_adjacent_fire_rate_bonus", global_position) as float
				fire_rate_mult += crystal_bonus

	return {
		"fire_rate_mult": fire_rate_mult,
		"dmg_mult": dmg_mult,
		"crystal_bonus": crystal_bonus
	}


func _fire_at(predicted_pos: Vector3, core_node: Node3D) -> void:
	var mults: Dictionary = _query_combat_multipliers(core_node)
	var fire_rate_mult: float = mults["fire_rate_mult"] as float
	var dmg_mult: float = mults["dmg_mult"] as float
	var crystal_bonus: float = mults["crystal_bonus"] as float
	_cached_crystal_bonus = crystal_bonus
	_cached_fire_rate_mult = fire_rate_mult

	var effective_rate: float = maxf(_data.fire_rate * fire_rate_mult, 0.1)
	_cooldown_timer = 1.0 / effective_rate

	var spawn_origin: Vector3 = global_position + Vector3(0.0, MUZZLE_HEIGHT_OFFSET, 0.0)
	var arc: float = 0.0
	if _data.is_aoe_projectile:
		arc = TREBUCHET_ARC_HEIGHT if _data.is_merged_upgrade else DEFAULT_ARC_HEIGHT

	var config: Dictionary = {
		"is_player": true,
		"origin": spawn_origin,
		"target_pos": predicted_pos + Vector3(0.0, TARGET_HEIGHT_OFFSET, 0.0),
		"damage": _data.weapon_damage * dmg_mult,
		"speed": _data.projectile_speed,
		"knockback": 11.0 if _data.is_aoe_projectile else 5.5,
		"is_fire": _data.causes_burn,
		"is_arrow": false,
		"aoe_radius": _data.aoe_radius,
		"spawns_fire_zone": _data.is_merged_upgrade,
		"arc_height": arc,
		"color": _data.accent_color if not _data.is_merged_upgrade else VisualBuilder.COL_GOLD
	}
	EventBus.spawn_projectile.emit(config)
	_play_fire_feedback(spawn_origin, crystal_bonus, fire_rate_mult)


func _update_buff_feedback(delta: float, core_node: Node3D) -> void:
	_buff_check_timer -= delta
	if _buff_check_timer <= 0.0:
		_buff_check_timer = BUFF_CHECK_INTERVAL
		var mults: Dictionary = _query_combat_multipliers(core_node)
		_cached_crystal_bonus = mults["crystal_bonus"] as float
		_cached_fire_rate_mult = mults["fire_rate_mult"] as float

	var has_crystal_buff: bool = _cached_crystal_bonus > 0.001
	var has_crown_synergy: bool = _data.is_merged_upgrade
	if not has_crystal_buff and not has_crown_synergy:
		_set_buff_ring_visible(false)
		return

	_ensure_buff_ring()
	_buff_ring.visible = true
	_buff_pulse_phase += delta * (4.0 + _cached_fire_rate_mult * 1.6)
	var pulse: float = 0.5 + 0.5 * sin(_buff_pulse_phase)
	var ring_color: Color = VisualBuilder.COL_RUNE_BLUE if has_crystal_buff else VisualBuilder.COL_GOLD
	if has_crystal_buff and has_crown_synergy:
		ring_color = VisualBuilder.COL_RUNE_BLUE.lerp(VisualBuilder.COL_GOLD, 0.35)
	_buff_mat.albedo_color = Color(ring_color.r, ring_color.g, ring_color.b, lerpf(0.24, 0.52, pulse))
	_buff_mat.emission = ring_color
	_buff_mat.emission_energy_multiplier = lerpf(1.4, 2.4, pulse)
	var scale_pulse: float = lerpf(0.96, 1.08, pulse)
	_buff_ring.scale = Vector3(scale_pulse, 1.0, scale_pulse)


func _ensure_buff_ring() -> void:
	if _buff_ring != null and is_instance_valid(_buff_ring):
		return
	_buff_ring = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.54
	cyl.bottom_radius = 0.58
	cyl.height = 0.04
	cyl.radial_segments = 16
	_buff_ring.mesh = cyl
	_buff_mat = VisualBuilder.make_material(VisualBuilder.COL_RUNE_BLUE, 1.8, 0.1, 0.35, 0.35)
	_buff_ring.material_override = _buff_mat
	_buff_ring.position = Vector3(0.0, 0.06, 0.0)
	_buff_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_buff_ring.visible = false
	add_child(_buff_ring)


func _set_buff_ring_visible(is_visible: bool) -> void:
	if _buff_ring != null and is_instance_valid(_buff_ring):
		_buff_ring.visible = is_visible


func _play_fire_feedback(spawn_origin: Vector3, crystal_bonus: float, fire_rate_mult: float) -> void:
	if crystal_bonus > 0.001:
		VisualBuilder.spawn_burst_particles(get_tree().current_scene, spawn_origin, VisualBuilder.COL_RUNE_BLUE, 5, 3.8, 0.13)
	_play_recoil(fire_rate_mult)


func _play_recoil(fire_rate_mult: float = 1.0) -> void:
	if _turret_pivot == null or not is_instance_valid(_turret_pivot):
		return
	if _turret_pivot == _base_part:
		return
	if _recoil_tween != null and _recoil_tween.is_running():
		_recoil_tween.kill()
	_turret_pivot.scale = Vector3.ONE
	var speed_scale: float = clampf(fire_rate_mult, 1.0, 2.5)
	var kick_time: float = 0.06 / speed_scale
	var recover_time: float = 0.14 / speed_scale
	_recoil_tween = create_tween()
	_recoil_tween.tween_property(_turret_pivot, "scale", Vector3(1.16, 0.86, 1.16), kick_time)
	_recoil_tween.tween_property(_turret_pivot, "scale", Vector3.ONE, recover_time)

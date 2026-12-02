class_name PartWeapon
extends Node3D

## Steuert Fernkampf-Module (Balliste, Katapult, Tribok) an angedockten Bauteilen.

const TURRET_TURN_SPEED: float = 9.0
const RECOIL_OFFSET: float = 0.16
const DEFAULT_ARC_HEIGHT: float = 4.2
const TREBUCHET_ARC_HEIGHT: float = 6.8

var _data: PartData = null
var _turret_pivot: Node3D = null
var _cooldown_timer: float = 0.0
var _base_part: Node3D = null


func setup(data: PartData, turret_pivot: Node3D, owner_part: Node3D) -> void:
	_data = data
	_turret_pivot = turret_pivot
	_base_part = owner_part
	if _data != null and _data.fire_rate > 0.0:
		_cooldown_timer = randf_range(0.1, 0.5 / _data.fire_rate)


func _physics_process(delta: float) -> void:
	if _data == null or _base_part == null:
		return
	if _data.category != PartData.PartCategory.RANGED:
		return
	if not _base_part.has_method("is_attached") or not (_base_part.call("is_attached") as bool):
		return

	_cooldown_timer = maxf(_cooldown_timer - delta, 0.0)

	var target: Node3D = _find_nearest_enemy()
	if target == null:
		return

	_aim_turret_at(target.global_position, delta)

	if _cooldown_timer <= 0.0:
		_fire_at(target)


func _find_nearest_enemy() -> Node3D:
	var best_enemy: Node3D = null
	var best_dist_sq: float = _data.projectile_range * _data.projectile_range
	var my_pos: Vector3 = global_position

	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node):
			continue
		var enemy: Node3D = node as Node3D
		if enemy == null:
			continue
		var dx: float = enemy.global_position.x - my_pos.x
		var dz: float = enemy.global_position.z - my_pos.z
		var dist_sq: float = dx * dx + dz * dz
		if dist_sq <= best_dist_sq:
			best_dist_sq = dist_sq
			best_enemy = enemy
	return best_enemy


func _aim_turret_at(target_pos: Vector3, delta: float) -> void:
	if _turret_pivot == null or not is_instance_valid(_turret_pivot):
		return
	if _turret_pivot == _base_part:
		return
	var dir: Vector3 = Vector3(target_pos.x - global_position.x, 0.0, target_pos.z - global_position.z)
	if dir.length_squared() < 0.01:
		return
	var target_world_yaw: float = atan2(dir.x, dir.z)
	var parent_node: Node3D = _turret_pivot.get_parent() as Node3D
	var parent_yaw: float = parent_node.global_rotation.y if parent_node != null else 0.0
	var target_local_yaw: float = target_world_yaw - parent_yaw
	_turret_pivot.rotation.y = lerp_angle(_turret_pivot.rotation.y, target_local_yaw, minf(delta * TURRET_TURN_SPEED, 1.0))


func _fire_at(target: Node3D) -> void:
	var fire_rate_mult: float = 1.0
	var dmg_mult: float = 1.0
	var cores: Array[Node] = get_tree().get_nodes_in_group("player_core")
	if not cores.is_empty():
		var core: Node = cores[0]
		if core.has_method("get_weapon_fire_rate_mult"):
			fire_rate_mult = core.call("get_weapon_fire_rate_mult") as float
		if core.has_method("get_weapon_damage_mult"):
			dmg_mult = core.call("get_weapon_damage_mult") as float
		var sock_mgr: Node = core.get("socket_manager") as Node
		if sock_mgr != null and sock_mgr.has_method("get_adjacent_fire_rate_bonus"):
			fire_rate_mult += sock_mgr.call("get_adjacent_fire_rate_bonus", global_position) as float

	var effective_rate: float = maxf(_data.fire_rate * fire_rate_mult, 0.1)
	_cooldown_timer = 1.0 / effective_rate

	var spawn_origin: Vector3 = global_position + Vector3(0.0, 0.55, 0.0)
	var arc: float = 0.0
	if _data.is_aoe_projectile:
		arc = TREBUCHET_ARC_HEIGHT if _data.is_merged_upgrade else DEFAULT_ARC_HEIGHT

	var config: Dictionary = {
		"is_player": true,
		"origin": spawn_origin,
		"target_pos": target.global_position + Vector3(0.0, 0.45, 0.0),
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
	_play_recoil()


func _play_recoil() -> void:
	if _turret_pivot == null or not is_instance_valid(_turret_pivot):
		return
	if _turret_pivot == _base_part:
		return
	var orig_scale: Vector3 = Vector3.ONE
	var tween: Tween = create_tween()
	tween.tween_property(_turret_pivot, "scale", Vector3(1.16, 0.86, 1.16), 0.06)
	tween.tween_property(_turret_pivot, "scale", orig_scale, 0.14)

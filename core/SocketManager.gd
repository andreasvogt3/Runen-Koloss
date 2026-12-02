class_name SocketManager
extends Node3D

## Verwaltet 3 konzentrische Ringe aus Andock-Knotenpunkten (6 / 12 / 24 = 42 Slots) um den Kern.

const RING_CONFIGS: Array[Dictionary] = [
	{"count": 6, "radius": 1.55, "offset": 0.0},
	{"count": 12, "radius": 2.65, "offset": PI / 12.0},
	{"count": 24, "radius": 3.80, "offset": 0.0}
]

const SHRAPNEL_CORE_CLEARANCE: float = 0.65

var _sockets: Array[Node3D] = []
var _occupants: Array[BasePart] = []
var _reserved_by: Array[BasePart] = []
var _ring_indices: Array[int] = []
var _part_hp_mult: float = 1.0


func _ready() -> void:
	_build_concentric_sockets()


func _build_concentric_sockets() -> void:
	for ring_idx: int in range(RING_CONFIGS.size()):
		var cfg: Dictionary = RING_CONFIGS[ring_idx]
		var count: int = cfg["count"] as int
		var radius: float = cfg["radius"] as float
		var angle_offset: float = cfg["offset"] as float

		for i: int in range(count):
			var angle: float = angle_offset + (float(i) / float(count)) * TAU
			var pos: Vector3 = Vector3(sin(angle) * radius, 0.0, cos(angle) * radius)
			var marker: Node3D = Node3D.new()
			marker.name = "Socket_R%d_%d" % [ring_idx + 1, i]
			marker.position = pos
			marker.rotation.y = angle
			add_child(marker)
			_sockets.append(marker)
			_occupants.append(null)
			_reserved_by.append(null)
			_ring_indices.append(ring_idx)


func get_max_sockets() -> int:
	return _sockets.size()


func get_socket_node(index: int) -> Node3D:
	if index < 0 or index >= _sockets.size():
		return null
	return _sockets[index]


func set_part_hp_mult(mult: float) -> void:
	_part_hp_mult = mult


func request_socket_for_part(part: BasePart) -> int:
	if part == null or not is_instance_valid(part):
		return -1

	for ring_idx: int in range(RING_CONFIGS.size()):
		var best_idx: int = -1
		var best_dist_sq: float = INF
		for idx: int in range(_sockets.size()):
			if _ring_indices[idx] != ring_idx:
				continue
			if _occupants[idx] != null and is_instance_valid(_occupants[idx]):
				continue
			if _reserved_by[idx] != null and is_instance_valid(_reserved_by[idx]) and _reserved_by[idx] != part:
				continue
			var sock_pos: Vector3 = _sockets[idx].global_position
			var dist_sq: float = sock_pos.distance_squared_to(part.global_position)
			if dist_sq < best_dist_sq:
				best_dist_sq = dist_sq
				best_idx = idx
		if best_idx != -1:
			_reserved_by[best_idx] = part
			return best_idx
	return -1


func release_reservation(socket_index: int, part: BasePart) -> void:
	if socket_index >= 0 and socket_index < _reserved_by.size():
		if _reserved_by[socket_index] == part:
			_reserved_by[socket_index] = null


func attach_part_to_socket(part: BasePart, socket_index: int) -> bool:
	if part == null or not is_instance_valid(part):
		return false
	if socket_index < 0 or socket_index >= _sockets.size():
		return false
	if _occupants[socket_index] != null and is_instance_valid(_occupants[socket_index]):
		return false

	_reserved_by[socket_index] = null
	_occupants[socket_index] = part

	var socket_node: Node3D = _sockets[socket_index]
	var old_parent: Node = part.get_parent()
	if old_parent != null:
		old_parent.remove_child(part)
	socket_node.add_child(part)
	part.position = Vector3.ZERO
	part.rotation = Vector3.ZERO
	part.scale = Vector3.ONE

	var core_node: Node3D = get_parent() as Node3D
	part.mark_attached(socket_index, self, core_node, _part_hp_mult)
	EventBus.part_attached.emit(part, part.part_data, socket_index)
	return true


func detach_part(part: BasePart) -> void:
	var freed_idx: int = -1
	for idx: int in range(_occupants.size()):
		if _occupants[idx] == part:
			_occupants[idx] = null
			freed_idx = idx
		if _reserved_by[idx] == part:
			_reserved_by[idx] = null
	if freed_idx != -1 and _ring_indices[freed_idx] < 2:
		_compact_into_slot(freed_idx)


func _compact_into_slot(empty_idx: int) -> void:
	var target_ring: int = _ring_indices[empty_idx]
	if _reserved_by[empty_idx] != null and is_instance_valid(_reserved_by[empty_idx]):
		return
	var target_pos: Vector3 = _sockets[empty_idx].global_position
	var best_outer_idx: int = -1
	var best_dist_sq: float = INF
	for idx: int in range(_occupants.size()):
		if _ring_indices[idx] <= target_ring:
			continue
		var occ: Variant = _occupants[idx]
		if not is_instance_valid(occ):
			continue
		var candidate: BasePart = occ as BasePart
		if candidate == null or candidate.part_data == null:
			continue
		if candidate.part_data.category == PartData.PartCategory.RANGED:
			continue
		var dsq: float = _sockets[idx].global_position.distance_squared_to(target_pos)
		if dsq < best_dist_sq:
			best_dist_sq = dsq
			best_outer_idx = idx
	if best_outer_idx == -1:
		return
	var moving_part: BasePart = _occupants[best_outer_idx]
	_occupants[best_outer_idx] = null
	_occupants[empty_idx] = moving_part
	moving_part.socket_index = empty_idx
	var old_parent: Node = moving_part.get_parent()
	if old_parent != null:
		old_parent.remove_child(moving_part)
	var new_socket: Node3D = _sockets[empty_idx]
	new_socket.add_child(moving_part)
	moving_part.rotation = Vector3.ZERO
	var tw: Tween = moving_part.create_tween()
	tw.tween_property(moving_part, "position", Vector3.ZERO, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func get_socket_ring(socket_index: int) -> int:
	if socket_index < 0 or socket_index >= _ring_indices.size():
		return 0
	return _ring_indices[socket_index]


func cancel_all_pulling_reservations() -> void:
	for idx: int in range(_reserved_by.size()):
		var raw_part: Variant = _reserved_by[idx]
		if is_instance_valid(raw_part):
			var res_part: BasePart = raw_part as BasePart
			if res_part != null and res_part.state == BasePart.PartState.PULLING:
				res_part.cancel_pull_to_loose()
		_reserved_by[idx] = null


func blast_all_parts(origin: Vector3, damage_mult: float, parts_container: Node3D) -> int:
	cancel_all_pulling_reservations()
	var fired_count: int = 0
	for idx: int in range(_occupants.size()):
		var part: BasePart = _occupants[idx]
		if part == null or not is_instance_valid(part):
			_occupants[idx] = null
			continue
		var world_pos: Vector3 = part.global_position
		var dir: Vector3 = Vector3(world_pos.x - origin.x, 0.0, world_pos.z - origin.z)
		if dir.length_squared() < 0.01:
			var angle: float = _sockets[idx].global_rotation.y
			dir = Vector3(sin(angle), 0.0, cos(angle))
		else:
			dir = dir.normalized()

		_occupants[idx] = null
		var socket_node: Node3D = _sockets[idx]
		if part.get_parent() == socket_node:
			socket_node.remove_child(part)
		if parts_container != null and is_instance_valid(parts_container):
			parts_container.add_child(part)
		part.global_position = Vector3(world_pos.x, 0.55, world_pos.z) + dir * SHRAPNEL_CORE_CLEARANCE
		part.launch_as_shrapnel(dir, damage_mult)
		EventBus.part_detached.emit(part, part.part_data, idx)
		fired_count += 1
	return fired_count


func fire_targeted_salvo(origin: Vector3, aim_dir: Vector3, max_parts: int, damage_mult: float, parts_container: Node3D) -> int:
	cancel_all_pulling_reservations()
	var flat_aim: Vector3 = Vector3(aim_dir.x, 0.0, aim_dir.z)
	if flat_aim.length_squared() < 0.01:
		flat_aim = Vector3.FORWARD
	else:
		flat_aim = flat_aim.normalized()

	var candidates: Array[Dictionary] = []
	for idx: int in range(_occupants.size()):
		var raw_part: Variant = _occupants[idx]
		if not is_instance_valid(raw_part):
			_occupants[idx] = null
			continue
		var part: BasePart = raw_part as BasePart
		if part == null or part.part_data == null:
			continue
		var score: int = _score_salvo_priority(part, _ring_indices[idx])
		candidates.append({"idx": idx, "part": part, "score": score})

	if candidates.is_empty():
		return 0

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a["score"] as int) > (b["score"] as int)
	)

	var count: int = mini(max_parts, candidates.size())
	var base_yaw: float = atan2(flat_aim.x, flat_aim.z)
	var cone_half_rad: float = deg_to_rad(18.0)

	for i: int in range(count):
		var entry: Dictionary = candidates[i]
		var idx: int = entry["idx"] as int
		var part: BasePart = entry["part"] as BasePart
		var t: float = 0.0 if count == 1 else (float(i) / float(count - 1)) * 2.0 - 1.0
		var shot_yaw: float = base_yaw + t * cone_half_rad
		var shot_dir: Vector3 = Vector3(sin(shot_yaw), 0.0, cos(shot_yaw)).normalized()

		_occupants[idx] = null
		var socket_node: Node3D = _sockets[idx]
		if part.get_parent() == socket_node:
			socket_node.remove_child(part)
		if parts_container != null and is_instance_valid(parts_container):
			parts_container.add_child(part)
		var ring_offset: float = 1.25 + float(_ring_indices[idx]) * 0.45
		part.global_position = Vector3(origin.x, origin.y, origin.z) + shot_dir * ring_offset
		part.launch_as_shrapnel(shot_dir, damage_mult)
		EventBus.part_detached.emit(part, part.part_data, idx)

	return count


func _score_salvo_priority(part: BasePart, ring_idx: int) -> int:
	var score: int = ring_idx * 150
	if part.is_burning and part.part_data.category == PartData.PartCategory.WOOD:
		score += 1000
	elif part.part_data.explodes_on_destroy:
		score += 800
	elif part.part_data.category == PartData.PartCategory.RANGED:
		score -= 500
	else:
		score += 200
	return score


func merge_parts_into_trebuchet(parts_to_merge: Array[BasePart], trebuchet_data: PartData) -> BasePart:
	if parts_to_merge.size() < 3 or trebuchet_data == null:
		return null
	var kept_part: BasePart = parts_to_merge[0]
	if kept_part == null or not is_instance_valid(kept_part):
		return null

	for i: int in range(1, parts_to_merge.size()):
		var sacrificed: BasePart = parts_to_merge[i]
		if sacrificed != null and is_instance_valid(sacrificed):
			var sock_idx: int = sacrificed.socket_index
			var sac_data: PartData = sacrificed.part_data
			detach_part(sacrificed)
			VisualBuilder.spawn_burst_particles(get_tree().current_scene, sacrificed.global_position, VisualBuilder.COL_GOLD, 12, 6.0, 0.2)
			sacrificed.queue_free()
			EventBus.part_detached.emit(sacrificed, sac_data, sock_idx)

	kept_part.upgrade_to_data(trebuchet_data, _part_hp_mult)
	SoundManager.play_sfx("trebuchet_merge", -1.5, false)
	VisualBuilder.spawn_burst_particles(get_tree().current_scene, kept_part.global_position, VisualBuilder.COL_GOLD, 24, 8.0, 0.25)
	return kept_part


func get_attached_parts() -> Array[BasePart]:
	var result: Array[BasePart] = []
	for idx: int in range(_occupants.size()):
		var part: BasePart = _occupants[idx]
		if part != null and is_instance_valid(part):
			result.append(part)
		else:
			_occupants[idx] = null
	return result


func get_attached_count() -> int:
	return get_attached_parts().size()


func get_total_weight() -> float:
	var weight_sum: float = 0.0
	for part: BasePart in get_attached_parts():
		if part.part_data != null:
			weight_sum += part.part_data.weight
	return weight_sum


func get_outer_radius() -> float:
	var max_ring: int = -1
	for idx: int in range(_occupants.size()):
		if _occupants[idx] != null and is_instance_valid(_occupants[idx]):
			if _ring_indices[idx] > max_ring:
				max_ring = _ring_indices[idx]
	match max_ring:
		0:
			return 2.0
		1:
			return 3.1
		2:
			return 4.3
		_:
			return 1.0


func apply_hp_upgrade(new_mult: float, heal_fraction: float) -> void:
	_part_hp_mult = new_mult
	for part: BasePart in get_attached_parts():
		part.apply_hp_bonus(new_mult, heal_fraction)


func get_total_speed_bonus() -> float:
	var bonus: float = 0.0
	for part: BasePart in get_attached_parts():
		if part.part_data != null:
			bonus += part.part_data.speed_bonus
	return minf(bonus, 0.85)


func get_total_magnet_bonus() -> float:
	var bonus: float = 0.0
	for part: BasePart in get_attached_parts():
		if part.part_data != null:
			bonus += part.part_data.magnet_radius_bonus
	return minf(bonus, 12.0)


func get_adjacent_fire_rate_bonus(world_pos: Vector3, radius: float = 3.2) -> float:
	var bonus: float = 0.0
	var r_sq: float = radius * radius
	for part: BasePart in get_attached_parts():
		if part.part_data == null or part.part_data.adjacent_fire_rate_bonus <= 0.0:
			continue
		if part.global_position.distance_squared_to(world_pos) <= r_sq:
			bonus += part.part_data.adjacent_fire_rate_bonus
	return minf(bonus, 1.5)

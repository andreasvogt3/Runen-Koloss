class_name ActiveAbilityManager
extends Node

## Verwaltet die drei aktiven Kombo-Faehigkeiten [Q], [E] und [R] anhand angedockter Bauteile.

var _core: CoreController = null
var _socket_manager: SocketManager = null

var _cooldowns: Dictionary = {
	"Q": 0.0,
	"E": 0.0,
	"R": 0.0
}

var _slot_specs: Dictionary = {}
var _unlocked_once: Dictionary = {
	"Q": false,
	"E": false,
	"R": false
}
var _sync_accum: float = 0.0


func setup(core_ref: CoreController, socket_mgr: SocketManager) -> void:
	_core = core_ref
	_socket_manager = socket_mgr
	if not EventBus.part_attached.is_connected(_on_parts_changed):
		EventBus.part_attached.connect(_on_parts_changed)
	if not EventBus.part_detached.is_connected(_on_parts_changed):
		EventBus.part_detached.connect(_on_parts_changed)
	_reevaluate_abilities()


func _exit_tree() -> void:
	if EventBus.part_attached.is_connected(_on_parts_changed):
		EventBus.part_attached.disconnect(_on_parts_changed)
	if EventBus.part_detached.is_connected(_on_parts_changed):
		EventBus.part_detached.disconnect(_on_parts_changed)


func _on_parts_changed(_part: Node3D, _data: Resource, _socket_idx: int) -> void:
	_reevaluate_abilities()


func _process(delta: float) -> void:
	var any_active_cd: bool = false
	for key: String in ["Q", "E", "R"]:
		var rem: float = float(_cooldowns.get(key, 0.0))
		if rem > 0.0:
			rem = maxf(rem - delta, 0.0)
			_cooldowns[key] = rem
			any_active_cd = true

	if any_active_cd:
		_sync_accum += delta
		if _sync_accum >= 0.12:
			_sync_accum = 0.0
			EventBus.active_abilities_updated.emit(_build_slots_payload())
	else:
		if _sync_accum > 0.0:
			_sync_accum = 0.0
			EventBus.active_abilities_updated.emit(_build_slots_payload())

	if Input.is_action_just_pressed("ability_q"):
		trigger_slot("Q")
	elif Input.is_action_just_pressed("ability_e"):
		trigger_slot("E")
	elif Input.is_action_just_pressed("ability_r"):
		trigger_slot("R")


func _reevaluate_abilities() -> void:
	var wood_cnt: int = 0
	var stone_cnt: int = 0
	var ranged_cnt: int = 0
	var melee_cnt: int = 0
	var powder_cnt: int = 0
	var pitch_cnt: int = 0
	var blade_cnt: int = 0
	var ram_stone_cnt: int = 0
	var crystal_cnt: int = 0
	var trebuchet_cnt: int = 0

	if _socket_manager != null and is_instance_valid(_socket_manager):
		var parts: Array[BasePart] = _socket_manager.get_attached_parts()
		for part: BasePart in parts:
			if part == null or not is_instance_valid(part) or part.part_data == null:
				continue
			var pdata: PartData = part.part_data
			match pdata.category:
				PartData.PartCategory.WOOD:
					wood_cnt += 1
				PartData.PartCategory.STONE:
					stone_cnt += 1
				PartData.PartCategory.RANGED:
					ranged_cnt += 1
				PartData.PartCategory.MELEE:
					melee_cnt += 1
			match pdata.mesh_type:
				PartData.MeshType.POWDER_BARREL:
					powder_cnt += 1
				PartData.MeshType.PITCH_CAULDRON:
					pitch_cnt += 1
				PartData.MeshType.WINDMILL_BLADE:
					blade_cnt += 1
				PartData.MeshType.IRON_RAM, PartData.MeshType.MILLSTONE:
					ram_stone_cnt += 1
				PartData.MeshType.RUNE_CRYSTAL:
					crystal_cnt += 1
				PartData.MeshType.TREBUCHET:
					trebuchet_cnt += 1

	var q_spec: Dictionary = {"slot": "Q", "unlocked": false, "ability_id": "", "name": "Feuer/Pulver", "req": "3x Holz / 2x Pulver", "max_cd": 9.0}
	if powder_cnt >= 2 or (powder_cnt >= 1 and pitch_cnt >= 1):
		q_spec = {"slot": "Q", "unlocked": true, "ability_id": "chain_detonation", "name": "Ketten-Detonation", "req": "", "max_cd": 11.0}
	elif wood_cnt >= 3 or (wood_cnt >= 2 and pitch_cnt >= 1):
		q_spec = {"slot": "Q", "unlocked": true, "ability_id": "flame_roller", "name": "Flammenwalze", "req": "", "max_cd": 9.0}

	var e_spec: Dictionary = {"slot": "E", "unlocked": false, "ability_id": "", "name": "Klinge/Beben", "req": "3x Stein / 2x Klinge", "max_cd": 10.0}
	if blade_cnt >= 2 or melee_cnt >= 3:
		e_spec = {"slot": "E", "unlocked": true, "ability_id": "blade_cyclone", "name": "Klingen-Zyklon", "req": "", "max_cd": 10.0}
	elif stone_cnt >= 3 or ram_stone_cnt >= 2:
		e_spec = {"slot": "E", "unlocked": true, "ability_id": "earthquake_slam", "name": "Erdbeben-Schlag", "req": "", "max_cd": 11.0}

	var r_spec: Dictionary = {"slot": "R", "unlocked": false, "ability_id": "", "name": "Sperrfeuer/Arkan", "req": "3x Fernkampf / 2x Kristall", "max_cd": 15.0}
	if crystal_cnt >= 2:
		r_spec = {"slot": "R", "unlocked": true, "ability_id": "arcane_maelstrom", "name": "Arkaner Mahlstrom", "req": "", "max_cd": 16.0}
	elif ranged_cnt >= 3 or trebuchet_cnt >= 1:
		r_spec = {"slot": "R", "unlocked": true, "ability_id": "siege_barrage", "name": "Belagerungs-Sperrfeuer", "req": "", "max_cd": 15.0}

	var next_specs: Dictionary = {"Q": q_spec, "E": e_spec, "R": r_spec}
	for key: String in ["Q", "E", "R"]:
		var spec: Dictionary = next_specs[key]
		if bool(spec.get("unlocked", false)) and not bool(_unlocked_once.get(key, false)):
			_unlocked_once[key] = true
			SoundManager.play_sfx("ability_unlock", -1.5, false)
			EventBus.world_event_toast.emit("[%s] FREIGESCHALTET!" % key, str(spec.get("name", "")), Color(0.98, 0.82, 0.30, 1.0))
	_slot_specs = next_specs
	EventBus.active_abilities_updated.emit(_build_slots_payload())


func _build_slots_payload() -> Array[Dictionary]:
	var payload: Array[Dictionary] = []
	for key: String in ["Q", "E", "R"]:
		var spec: Dictionary = _slot_specs.get(key, {"slot": key, "unlocked": false, "ability_id": "", "name": "Gesperrt", "req": "", "max_cd": 10.0})
		var cd_rem: float = float(_cooldowns.get(key, 0.0))
		var max_cd: float = maxf(float(spec.get("max_cd", 10.0)), 1.0)
		var entry: Dictionary = spec.duplicate()
		entry["cd_remaining"] = cd_rem
		entry["cd_ratio"] = clampf(1.0 - (cd_rem / max_cd), 0.0, 1.0)
		payload.append(entry)
	return payload


func trigger_slot(slot_key: String) -> bool:
	if _core == null or not is_instance_valid(_core):
		return false
	var spec: Dictionary = _slot_specs.get(slot_key, {})
	if not bool(spec.get("unlocked", false)):
		return false
	var cd_rem: float = float(_cooldowns.get(slot_key, 0.0))
	if cd_rem > 0.01:
		return false

	var ability_id: String = str(spec.get("ability_id", ""))
	var display_name: String = str(spec.get("name", ability_id))
	var max_cd: float = float(spec.get("max_cd", 10.0))
	_cooldowns[slot_key] = max_cd

	match ability_id:
		"chain_detonation":
			_execute_chain_detonation()
		"flame_roller":
			_execute_flame_roller()
		"blade_cyclone":
			_execute_blade_cyclone()
		"earthquake_slam":
			_execute_earthquake_slam()
		"arcane_maelstrom":
			_execute_arcane_maelstrom()
		"siege_barrage":
			_execute_siege_barrage()

	EventBus.ability_triggered.emit(slot_key, ability_id, display_name)
	EventBus.active_abilities_updated.emit(_build_slots_payload())
	return true


func _execute_chain_detonation() -> void:
	SoundManager.play_sfx("ability_q_fire", -1.0, false)
	EventBus.request_screen_shake.emit(0.9, 0.30)
	var origin: Vector3 = _core.global_position
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	if is_instance_valid(tree.current_scene):
		VisualBuilder.spawn_burst_particles(tree.current_scene, origin + Vector3(0.0, 1.0, 0.0), Color(1.0, 0.44, 0.14, 1.0), 26, 12.0, 0.30)
	var rad_sq: float = 14.0 * 14.0
	for node: Node in tree.get_nodes_in_group("enemies"):
		if not is_instance_valid(node):
			continue
		var enemy: BaseEnemy = node as BaseEnemy
		if enemy == null:
			continue
		var diff: Vector3 = Vector3(enemy.global_position.x - origin.x, 0.0, enemy.global_position.z - origin.z)
		var dsq: float = diff.length_squared()
		if dsq <= rad_sq:
			var push: Vector3 = diff.normalized() * 12.5 if dsq > 0.01 else Vector3.FORWARD * 12.5
			enemy.take_damage(78.0, push, true)
	for bnode: Node in tree.get_nodes_in_group("bosses"):
		if not is_instance_valid(bnode) or not bnode.has_method("take_damage"):
			continue
		var b3: Node3D = bnode as Node3D
		if b3 != null and b3.global_position.distance_squared_to(origin) <= rad_sq:
			b3.call("take_damage", 88.0, Vector3.ZERO, true)
	EventBus.spawn_fire_zone.emit(origin + Vector3(2.8, 0.0, 0.0), 5.2, 4.5, 14.0)
	EventBus.spawn_fire_zone.emit(origin + Vector3(-2.8, 0.0, 0.0), 5.2, 4.5, 14.0)


func _execute_flame_roller() -> void:
	SoundManager.play_sfx("ability_q_fire", -1.0, false)
	_core.activate_flame_roller(4.2)
	EventBus.spawn_fire_zone.emit(_core.global_position, 4.5, 4.0, 12.0)


func _execute_blade_cyclone() -> void:
	SoundManager.play_sfx("ability_e_quake", -1.0, false)
	_core.activate_blade_cyclone(3.8)
	var origin: Vector3 = _core.global_position
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	if is_instance_valid(tree.current_scene):
		VisualBuilder.spawn_burst_particles(tree.current_scene, origin + Vector3(0.0, 0.9, 0.0), Color(0.86, 0.90, 0.98, 1.0), 24, 11.0, 0.25)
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
			var push: Vector3 = diff.normalized() * 11.0 if dsq > 0.01 else Vector3.FORWARD * 11.0
			enemy.take_damage(64.0, push, false)
	for bnode: Node in tree.get_nodes_in_group("bosses"):
		if not is_instance_valid(bnode) or not bnode.has_method("take_damage"):
			continue
		var b3: Node3D = bnode as Node3D
		if b3 != null and b3.global_position.distance_squared_to(origin) <= rad_sq:
			b3.call("take_damage", 72.0, Vector3.ZERO, false)


func _execute_earthquake_slam() -> void:
	SoundManager.play_sfx("ability_e_quake", -1.0, false)
	_core.trigger_earthquake_leap()


func _execute_arcane_maelstrom() -> void:
	SoundManager.play_sfx("ability_r_ult", -0.8, false)
	EventBus.request_screen_shake.emit(0.8, 0.30)
	_core.activate_arcane_maelstrom(4.2)
	var origin: Vector3 = _core.global_position
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	if is_instance_valid(tree.current_scene):
		VisualBuilder.spawn_burst_particles(tree.current_scene, origin + Vector3(0.0, 1.2, 0.0), Color(0.32, 0.86, 1.0, 1.0), 30, 13.0, 0.32)
	var rad_sq: float = 16.0 * 16.0
	for node: Node in tree.get_nodes_in_group("enemies"):
		if not is_instance_valid(node):
			continue
		var enemy: BaseEnemy = node as BaseEnemy
		if enemy == null:
			continue
		var to_center: Vector3 = Vector3(origin.x - enemy.global_position.x, 0.0, origin.z - enemy.global_position.z)
		var dsq: float = to_center.length_squared()
		if dsq <= rad_sq:
			var pull_vec: Vector3 = to_center.normalized() * 8.5 if dsq > 0.04 else Vector3.ZERO
			enemy.apply_vortex_slow(2.5, pull_vec)
			enemy.take_damage(58.0, pull_vec * 0.4, false)
	for bnode: Node in tree.get_nodes_in_group("bosses"):
		if not is_instance_valid(bnode) or not bnode.has_method("take_damage"):
			continue
		var b3: Node3D = bnode as Node3D
		if b3 != null and b3.global_position.distance_squared_to(origin) <= rad_sq:
			b3.call("take_damage", 85.0, Vector3.ZERO, false)


func _execute_siege_barrage() -> void:
	SoundManager.play_sfx("ability_r_ult", -0.8, false)
	EventBus.request_screen_shake.emit(0.75, 0.28)
	var origin: Vector3 = _core.global_position + Vector3(0.0, 1.4, 0.0)
	var tree: SceneTree = get_tree()
	if tree == null:
		return

	var targets: Array[Vector3] = []
	var rad_sq: float = 38.0 * 38.0
	for bnode: Node in tree.get_nodes_in_group("bosses"):
		if is_instance_valid(bnode):
			var b3: Node3D = bnode as Node3D
			if b3 != null and b3.global_position.distance_squared_to(origin) <= rad_sq:
				targets.append(b3.global_position)
	for node: Node in tree.get_nodes_in_group("enemies"):
		if targets.size() >= 8:
			break
		if not is_instance_valid(node):
			continue
		var e3: Node3D = node as Node3D
		if e3 != null and e3.global_position.distance_squared_to(origin) <= rad_sq:
			targets.append(e3.global_position)

	for i: int in range(8):
		var target_pos: Vector3
		if not targets.is_empty():
			target_pos = targets[i % targets.size()] + Vector3(randf_range(-1.4, 1.4), 0.0, randf_range(-1.4, 1.4))
		else:
			var ang: float = (float(i) / 8.0) * TAU
			target_pos = Vector3(origin.x + cos(ang) * 14.0, 0.5, origin.z + sin(ang) * 14.0)
		var config: Dictionary = {
			"is_player": true,
			"origin": origin,
			"target_pos": Vector3(target_pos.x, 0.5, target_pos.z),
			"damage": 52.0,
			"speed": 26.0,
			"knockback": 10.0,
			"is_fire": true,
			"is_arrow": false,
			"aoe_radius": 4.2,
			"spawns_fire_zone": (i % 3 == 0),
			"arc_height": 6.5,
			"color": Color(0.95, 0.62, 0.20, 1.0)
		}
		EventBus.spawn_projectile.emit(config)

class_name SynergyManager
extends Node

## Ueberwacht angedockte Bauteile, steuert die 4 Runen-Synergien und ihre Kampf-Effekte.

const STONE_THRESHOLD: int = 10
const SPEAR_THRESHOLD: int = 2
const MERGE_COUNT: int = 3
const BURNING_RAM_BASE_MULTIPLIER: float = 2.45
const BURNING_RAM_MIN_ACTIVE_MULTIPLIER: float = 2.50
const BURNING_RAM_MAX_MULTIPLIER: float = 4.10
const TREBUCHET_RESOURCE_PATH: String = "res://parts/resources/trebuchet.tres"

const FLAME_TRAIL_MIN_SPEED: float = 3.2
const FLAME_AURA_INTERVAL: float = 1.45
const AVALANCHE_MOMENTUM_SPEED: float = 4.5
const AVALANCHE_BOLSTER_INTERVAL: float = 4.0
const AVALANCHE_REACT_COOLDOWN: float = 0.50
const IRON_MAIDEN_RETAL_COOLDOWN: float = 0.75
const SIEGE_CROWN_RANGE: float = 28.0

var _socket_manager: SocketManager = null
var _core_ref: Node3D = null
var _trebuchet_data: PartData = null
var _active_ids: Dictionary = {}

var _stone_count: int = 0
var _outer_stone_count: int = 0
var _burning_wood_count: int = 0
var _outer_burning_wood_count: int = 0
var _trebuchet_count: int = 0
var _inner_crown_ranged_score: int = 0
var _spear_count: int = 0
var _outer_spear_count: int = 0

var _is_evaluating: bool = false
var _flame_trail_timer: float = 0.0
var _flame_aura_timer: float = 0.0
var _avalanche_bolster_timer: float = 0.0
var _avalanche_react_cd: float = 0.0
var _siege_volley_timer: float = 1.6
var _iron_maiden_pulse_timer: float = 0.0
var _iron_maiden_retal_cd: float = 0.0
var _sfx_last_msec: Dictionary = {}
var _activation_fx_msec: Dictionary = {}


func _ready() -> void:
	add_to_group("synergy_manager")
	_trebuchet_data = load(TREBUCHET_RESOURCE_PATH) as PartData

	EventBus.part_attached.connect(_on_parts_changed)
	EventBus.part_detached.connect(_on_parts_changed)
	EventBus.part_burn_state_changed.connect(_on_burn_state_changed)
	EventBus.shrapnel_fired.connect(_on_shrapnel_fired)
	EventBus.earthquake_triggered.connect(_on_earthquake_triggered)
	EventBus.core_damaged.connect(_on_core_damaged)


func set_socket_manager(mgr: SocketManager) -> void:
	_socket_manager = mgr
	_evaluate_synergies()


func get_ram_damage_multiplier() -> float:
	if not _active_ids.has("burning_ram"):
		return 1.0
	var stack_bonus: float = minf(float(_burning_wood_count) * 0.22, 1.10)
	var ring_bonus: float = minf(float(_outer_burning_wood_count) * 0.10, 0.50)
	return clampf(BURNING_RAM_BASE_MULTIPLIER + stack_bonus + ring_bonus, BURNING_RAM_MIN_ACTIVE_MULTIPLIER, BURNING_RAM_MAX_MULTIPLIER)


func has_avalanche_mass() -> bool:
	return _active_ids.has("avalanche_mass")


func has_iron_maiden() -> bool:
	return _active_ids.has("iron_maiden")


func get_stone_count() -> int:
	return _stone_count


func get_burning_wood_count() -> int:
	return _burning_wood_count


func get_trebuchet_count() -> int:
	return _trebuchet_count


func get_spear_count() -> int:
	return _spear_count


func get_siege_crown_haste() -> float:
	if not _active_ids.has("siege_crown"):
		return 0.0
	var treb_bonus: float = minf(float(maxi(_trebuchet_count - 1, 0)) * 0.08, 0.24)
	var crown_bonus: float = minf(float(_inner_crown_ranged_score) * 0.05, 0.25)
	return clampf(0.18 + treb_bonus + crown_bonus, 0.18, 0.67)


func get_iron_maiden_retaliation_damage() -> float:
	if not _active_ids.has("iron_maiden"):
		return 0.0
	var stack_dmg: float = minf(float(_spear_count), 10.0) * 6.5
	var outer_dmg: float = minf(float(_outer_spear_count), 8.0) * 3.5
	return 20.0 + stack_dmg + outer_dmg


func _physics_process(delta: float) -> void:
	_avalanche_react_cd = maxf(_avalanche_react_cd - delta, 0.0)
	_iron_maiden_retal_cd = maxf(_iron_maiden_retal_cd - delta, 0.0)

	if _socket_manager == null or not is_instance_valid(_socket_manager) or _active_ids.is_empty():
		return

	var core: Node3D = _get_core_node()
	if core == null or (core.get("_is_dead") == true):
		return

	if _active_ids.has("burning_ram"):
		_process_burning_ram(delta, core)
	if _active_ids.has("avalanche_mass"):
		_process_avalanche_mass(delta, core)
	if _active_ids.has("siege_crown"):
		_process_siege_crown(delta, core)
	if _active_ids.has("iron_maiden"):
		_process_iron_maiden(delta, core)


func _process_burning_ram(delta: float, core: Node3D) -> void:
	var core_vel: Vector3 = _get_core_velocity(core)
	var speed: float = Vector2(core_vel.x, core_vel.z).length()

	if speed >= FLAME_TRAIL_MIN_SPEED:
		_flame_trail_timer += delta
		var trail_interval: float = clampf(1.35 - float(maxi(_burning_wood_count - 1, 0)) * 0.12, 0.70, 1.35)
		if _flame_trail_timer >= trail_interval:
			_flame_trail_timer = 0.0
			var trail_radius: float = clampf(2.1 + float(_burning_wood_count) * 0.22 + float(_outer_burning_wood_count) * 0.10, 2.1, 3.6)
			var trail_duration: float = clampf(2.8 + float(_burning_wood_count) * 0.25, 2.8, 4.4)
			var trail_dps: float = clampf(9.0 + float(_burning_wood_count) * 2.0, 9.0, 21.0)
			EventBus.spawn_fire_zone.emit(core.global_position, trail_radius, trail_duration, trail_dps)
	else:
		_flame_trail_timer = minf(_flame_trail_timer, 0.45)

	_flame_aura_timer += delta
	if _flame_aura_timer >= FLAME_AURA_INTERVAL:
		_flame_aura_timer = 0.0
		var aura_radius: float = _socket_manager.get_outer_radius() + 1.6 + minf(float(_burning_wood_count) * 0.20, 1.2)
		var aura_dmg: float = 7.0 + minf(float(_burning_wood_count), 6.0) * 2.5
		var scorched_any: bool = _apply_radial_pulse(
			core.global_position,
			aura_radius,
			aura_dmg,
			4.5,
			true,
			0.0
		)
		if scorched_any:
			_spawn_burst_safe(core.global_position + Vector3(0.0, 0.45, 0.0), VisualBuilder.COL_FIRE_ORANGE, 10, 6.5, 0.20)
			_play_throttled_sfx("fire_crackle", -8.5, 1.2)


func _process_avalanche_mass(delta: float, core: Node3D) -> void:
	var core_vel: Vector3 = _get_core_velocity(core)
	var speed: float = Vector2(core_vel.x, core_vel.z).length()
	if speed < AVALANCHE_MOMENTUM_SPEED:
		return

	_avalanche_bolster_timer += delta
	if _avalanche_bolster_timer < AVALANCHE_BOLSTER_INTERVAL:
		return
	_avalanche_bolster_timer = 0.0

	var current_armor: float = 0.0
	if "temp_armor" in core:
		current_armor = core.get("temp_armor") as float
	if current_armor < 18.0 and core.has_method("add_temp_armor"):
		var excess: int = maxi(_stone_count - STONE_THRESHOLD, 0)
		var armor_gain: float = clampf(4.0 + float(excess) * 0.55 + float(_outer_stone_count) * 0.15, 4.0, 11.0)
		core.call("add_temp_armor", armor_gain, 4.5)
		_spawn_burst_safe(core.global_position + Vector3(0.0, 0.35, 0.0), VisualBuilder.COL_GRANITE, 8, 5.0, 0.18)


func _process_siege_crown(delta: float, core: Node3D) -> void:
	var haste: float = get_siege_crown_haste()
	if haste > 0.0:
		for part: BasePart in _socket_manager.get_attached_parts():
			if part.part_data == null or part.part_data.category != PartData.PartCategory.RANGED:
				continue
			if is_instance_valid(part.part_weapon) and part.part_weapon._cooldown_timer > 0.0:
				part.part_weapon._cooldown_timer = maxf(part.part_weapon._cooldown_timer - delta * haste, 0.0)

	_siege_volley_timer -= delta
	if _siege_volley_timer > 0.0:
		return

	var volley_interval: float = clampf(3.8 - float(maxi(_trebuchet_count - 1, 0)) * 0.35 - float(_inner_crown_ranged_score) * 0.12, 2.2, 3.8)
	var target: Node3D = _find_siege_focus_target(core.global_position, SIEGE_CROWN_RANGE)
	if target == null:
		_siege_volley_timer = 0.45
		return

	_siege_volley_timer = volley_interval
	var dmg: float = 34.0 + float(_trebuchet_count) * 14.0 + float(_inner_crown_ranged_score) * 3.5
	var config: Dictionary = {
		"is_player": true,
		"origin": core.global_position + Vector3(0.0, 1.05, 0.0),
		"target_pos": target.global_position + Vector3(0.0, 0.45, 0.0),
		"damage": dmg,
		"speed": 21.0,
		"knockback": 10.5,
		"is_fire": true,
		"is_arrow": false,
		"aoe_radius": 3.6,
		"spawns_fire_zone": true,
		"arc_height": 6.2,
		"color": VisualBuilder.COL_GOLD
	}
	EventBus.spawn_projectile.emit(config)
	_spawn_burst_safe(core.global_position + Vector3(0.0, 0.95, 0.0), VisualBuilder.COL_GOLD, 10, 6.5, 0.18)
	_play_throttled_sfx("iron_clank", -6.5, 0.85)


func _process_iron_maiden(delta: float, core: Node3D) -> void:
	_iron_maiden_pulse_timer += delta
	var pulse_interval: float = clampf(3.2 - float(maxi(_spear_count - SPEAR_THRESHOLD, 0)) * 0.18 - float(_outer_spear_count) * 0.10, 2.0, 3.2)
	if _iron_maiden_pulse_timer < pulse_interval:
		return

	var trigger_radius: float = _socket_manager.get_outer_radius() + 2.2
	if not _has_enemy_within(core.global_position, trigger_radius):
		_iron_maiden_pulse_timer = pulse_interval - 0.35
		return

	_iron_maiden_pulse_timer = 0.0
	var sweep_radius: float = _socket_manager.get_outer_radius() + 2.5 + minf(float(_outer_spear_count) * 0.25, 1.5)
	var sweep_dmg: float = 14.0 + minf(float(_spear_count), 10.0) * 4.2 + minf(float(_outer_spear_count), 8.0) * 2.5
	var hit_any: bool = _apply_radial_pulse(
		core.global_position,
		sweep_radius,
		sweep_dmg,
		9.5,
		false,
		0.65
	)
	if hit_any:
		_spawn_shockwave_safe(core.global_position, sweep_radius, VisualBuilder.COL_CRIMSON, 0.30)
		_spawn_burst_safe(core.global_position + Vector3(0.0, 0.45, 0.0), VisualBuilder.COL_GOLD, 12, 7.5, 0.18)
		_play_throttled_sfx("iron_clank", -6.5, 0.80)


func _on_earthquake_triggered(origin: Vector3, radius: float, _damage: float) -> void:
	if not _active_ids.has("avalanche_mass") or _avalanche_react_cd > 0.0:
		return
	_avalanche_react_cd = AVALANCHE_REACT_COOLDOWN

	var excess: int = maxi(_stone_count - STONE_THRESHOLD, 0)
	var core: Node3D = _get_core_node()
	if core != null and (core.get("_is_dead") != true) and core.has_method("add_temp_armor"):
		var armor_gain: float = clampf(10.0 + float(excess) * 1.4 + float(_outer_stone_count) * 0.40, 10.0, 28.0)
		core.call("add_temp_armor", armor_gain, 5.5)

	var aftershock_radius: float = radius * 1.16
	var aftershock_dmg: float = 12.0 + minf(float(excess), 12.0) * 2.2 + minf(float(_outer_stone_count), 12.0) * 0.8
	var aftershock_kb: float = 10.0 + minf(float(excess), 10.0) * 0.8
	_apply_radial_pulse(origin, aftershock_radius, aftershock_dmg, aftershock_kb, false, 0.0)
	_spawn_shockwave_safe(origin, aftershock_radius, VisualBuilder.COL_GRANITE, 0.52)
	_play_throttled_sfx("stone_crash", -3.5, 0.50)


func _on_core_damaged(_current_hp: float, _max_hp: float, amount: float) -> void:
	if amount <= 0.0 or not _active_ids.has("iron_maiden") or _iron_maiden_retal_cd > 0.0:
		return
	if _socket_manager == null or not is_instance_valid(_socket_manager):
		return
	var core: Node3D = _get_core_node()
	if core == null or (core.get("_is_dead") == true):
		return

	_iron_maiden_retal_cd = IRON_MAIDEN_RETAL_COOLDOWN
	var retal_radius: float = _socket_manager.get_outer_radius() + 3.2 + minf(float(maxi(_spear_count - SPEAR_THRESHOLD, 0)), 6.0) * 0.35
	var retal_dmg: float = get_iron_maiden_retaliation_damage()
	var impale_dur: float = clampf(0.75 + float(_spear_count) * 0.10, 0.75, 1.45)

	_apply_radial_pulse(core.global_position, retal_radius, retal_dmg, 13.5, false, impale_dur)
	if core.has_method("add_temp_armor"):
		var retal_armor: float = clampf(4.0 + float(_outer_spear_count) * 1.2, 4.0, 12.0)
		core.call("add_temp_armor", retal_armor, 4.0)

	_spawn_shockwave_safe(core.global_position, retal_radius, VisualBuilder.COL_CRIMSON, 0.36)
	_spawn_burst_safe(core.global_position + Vector3(0.0, 0.55, 0.0), VisualBuilder.COL_GOLD, 14, 8.0, 0.20)
	EventBus.request_screen_shake.emit(0.24, 0.14)
	_play_throttled_sfx("iron_clank", -2.5, 0.45)


func _on_parts_changed(_part: Node3D, _data: Resource, _sock_idx: int) -> void:
	_evaluate_synergies()


func _on_burn_state_changed(_part: Node3D, _is_burning: bool) -> void:
	_evaluate_synergies()


func _on_shrapnel_fired(_origin: Vector3, _part_count: int) -> void:
	_evaluate_synergies()


func _evaluate_synergies() -> void:
	if _is_evaluating or _socket_manager == null or not is_instance_valid(_socket_manager):
		return
	_is_evaluating = true

	_check_ranged_merge()

	var attached: Array[BasePart] = _socket_manager.get_attached_parts()
	var stones: int = 0
	var outer_stones: int = 0
	var burning_wood: int = 0
	var outer_burning_wood: int = 0
	var trebuchets: int = 0
	var inner_ranged_score: int = 0
	var spears: int = 0
	var outer_spears: int = 0

	for part: BasePart in attached:
		if part.part_data == null:
			continue
		var ring_idx: int = _socket_manager.get_socket_ring(part.socket_index)
		if part.part_data.category == PartData.PartCategory.STONE:
			stones += 1
			if ring_idx >= 1:
				outer_stones += 1
		if part.part_data.category == PartData.PartCategory.WOOD and part.is_burning:
			burning_wood += 1
			if ring_idx >= 1:
				outer_burning_wood += 1
		if part.part_data.category == PartData.PartCategory.RANGED:
			if part.part_data.is_merged_upgrade:
				trebuchets += 1
			if ring_idx == 0:
				inner_ranged_score += 2
			elif ring_idx == 1:
				inner_ranged_score += 1
		if part.part_data.mesh_type == PartData.MeshType.SPEAR_BARRICADE:
			spears += 1
			if ring_idx >= 1:
				outer_spears += 1

	_stone_count = stones
	_outer_stone_count = outer_stones
	_burning_wood_count = burning_wood
	_outer_burning_wood_count = outer_burning_wood
	_trebuchet_count = trebuchets
	_inner_crown_ranged_score = inner_ranged_score
	_spear_count = spears
	_outer_spear_count = outer_spears

	var ram_pct: int = int(round((BURNING_RAM_BASE_MULTIPLIER + minf(float(burning_wood) * 0.22, 1.10) + minf(float(outer_burning_wood) * 0.10, 0.50)) * 100.0))
	_set_synergy_state(
		"burning_ram",
		burning_wood > 0,
		"Brennender Rammbock",
		"%d%% Kontaktschaden, Flammen-Aura & Feuerspur!" % maxi(ram_pct, 250),
		VisualBuilder.COL_FIRE_ORANGE
	)
	_set_synergy_state(
		"avalanche_mass",
		stones >= STONE_THRESHOLD,
		"Lawinen-Masse",
		"Ab 10 Steinen: Erdbeben-Schockwelle, Nachbeben & Steinruestung!",
		VisualBuilder.COL_GRANITE
	)
	_set_synergy_state(
		"siege_crown",
		trebuchets > 0,
		"Belagerungs-Krone",
		"Tribok-Fusion: Schnellere Artillerie & goldene Fokus-Salven!",
		VisualBuilder.COL_GOLD
	)
	_set_synergy_state(
		"iron_maiden",
		spears >= SPEAR_THRESHOLD,
		"Eiserne Jungfrau",
		"Speer-Barrikaden spiessen auf, geben Ruestung & kontern mit Schockwelle!",
		VisualBuilder.COL_CRIMSON
	)

	var active_list: Array[Dictionary] = _build_active_summary()
	EventBus.synergies_updated.emit(active_list, _stone_count, _burning_wood_count, _trebuchet_count, _spear_count)
	_is_evaluating = false


func _check_ranged_merge() -> void:
	if _trebuchet_data == null:
		return
	var attached: Array[BasePart] = _socket_manager.get_attached_parts()
	var groups: Dictionary = {}

	for part: BasePart in attached:
		if part.part_data == null:
			continue
		if part.part_data.category != PartData.PartCategory.RANGED:
			continue
		if part.part_data.is_merged_upgrade:
			continue
		var key: String = part.part_data.part_name
		if not groups.has(key):
			var empty_arr: Array[BasePart] = []
			groups[key] = empty_arr
		var bucket: Array[BasePart] = groups[key] as Array[BasePart]
		bucket.append(part)

	for key: Variant in groups.keys():
		var bucket: Array[BasePart] = groups[str(key)] as Array[BasePart]
		if bucket.size() < MERGE_COUNT:
			continue
		bucket.sort_custom(func(a: BasePart, b: BasePart) -> bool:
			return _socket_manager.get_socket_ring(a.socket_index) < _socket_manager.get_socket_ring(b.socket_index)
		)
		while bucket.size() >= MERGE_COUNT:
			var trio: Array[BasePart] = [bucket[0], bucket[1], bucket[2]]
			bucket.remove_at(2)
			bucket.remove_at(1)
			bucket.remove_at(0)
			var merged: BasePart = _socket_manager.merge_parts_into_trebuchet(trio, _trebuchet_data)
			if merged != null:
				_spawn_shockwave_safe(merged.global_position, 5.5, VisualBuilder.COL_GOLD, 0.45)
				EventBus.request_hit_stop.emit(0.04)
				EventBus.request_screen_shake.emit(0.45, 0.25)
				_play_throttled_sfx("iron_clank", -2.5, 0.35)


func _set_synergy_state(syn_id: String, active: bool, display_name: String, description: String, fx_color: Color) -> void:
	var was_active: bool = _active_ids.has(syn_id)
	if active and not was_active:
		_active_ids[syn_id] = {"id": syn_id, "name": display_name, "desc": description}
		EventBus.synergy_activated.emit(syn_id, display_name, description)
		var now_msec: int = Time.get_ticks_msec()
		var last_fx_msec: int = _activation_fx_msec.get(syn_id, -99999) as int
		if now_msec - last_fx_msec >= 1000:
			_activation_fx_msec[syn_id] = now_msec
			var core: Node3D = _get_core_node()
			if core != null:
				_spawn_shockwave_safe(core.global_position, 4.4, fx_color, 0.38)
	elif active and was_active:
		_active_ids[syn_id] = {"id": syn_id, "name": display_name, "desc": description}
	elif not active and was_active:
		_active_ids.erase(syn_id)
		EventBus.synergy_deactivated.emit(syn_id)


func _build_active_summary() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for key: Variant in _active_ids.keys():
		result.append(_active_ids[str(key)] as Dictionary)
	return result


func _get_core_node() -> Node3D:
	if _core_ref != null and is_instance_valid(_core_ref):
		return _core_ref
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var cores: Array[Node] = tree.get_nodes_in_group("player_core")
	if cores.is_empty():
		return null
	var raw_core: Node = cores[0]
	if not is_instance_valid(raw_core):
		return null
	_core_ref = raw_core as Node3D
	return _core_ref


func _get_core_velocity(core: Node3D) -> Vector3:
	if "velocity" in core:
		return core.get("velocity") as Vector3
	return Vector3.ZERO


func _has_enemy_within(origin: Vector3, radius: float) -> bool:
	var tree: SceneTree = get_tree()
	if tree == null:
		return false
	var rad_sq: float = radius * radius
	for node: Node in tree.get_nodes_in_group("enemies"):
		if not is_instance_valid(node):
			continue
		var enemy: Node3D = node as Node3D
		if enemy == null or (enemy.get("_is_dead") == true):
			continue
		var dx: float = enemy.global_position.x - origin.x
		var dz: float = enemy.global_position.z - origin.z
		if dx * dx + dz * dz <= rad_sq:
			return true
	return false


func _find_siege_focus_target(origin: Vector3, max_range: float) -> Node3D:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var max_range_sq: float = max_range * max_range
	var best_boss: Node3D = null
	var best_boss_dist_sq: float = max_range_sq
	var best_enemy: Node3D = null
	var best_enemy_dist_sq: float = max_range_sq

	for node: Node in tree.get_nodes_in_group("enemies"):
		if not is_instance_valid(node):
			continue
		var enemy: Node3D = node as Node3D
		if enemy == null or (enemy.get("_is_dead") == true):
			continue
		var dx: float = enemy.global_position.x - origin.x
		var dz: float = enemy.global_position.z - origin.z
		var dist_sq: float = dx * dx + dz * dz
		if dist_sq > max_range_sq:
			continue
		if enemy.is_in_group("bosses"):
			if dist_sq <= best_boss_dist_sq:
				best_boss_dist_sq = dist_sq
				best_boss = enemy
		elif dist_sq <= best_enemy_dist_sq:
			best_enemy_dist_sq = dist_sq
			best_enemy = enemy

	return best_boss if best_boss != null else best_enemy


func _apply_radial_pulse(
	origin: Vector3,
	radius: float,
	damage: float,
	knockback_force: float,
	is_fire: bool,
	impale_duration: float
) -> bool:
	var tree: SceneTree = get_tree()
	if tree == null:
		return false
	var rad_sq: float = radius * radius
	var hit_any: bool = false

	for node: Node in tree.get_nodes_in_group("enemies"):
		if not is_instance_valid(node):
			continue
		var enemy: Node3D = node as Node3D
		if enemy == null or (enemy.get("_is_dead") == true):
			continue
		var delta_xz: Vector3 = Vector3(enemy.global_position.x - origin.x, 0.0, enemy.global_position.z - origin.z)
		var dist_sq: float = delta_xz.length_squared()
		if dist_sq > rad_sq:
			continue
		var kb_dir: Vector3 = delta_xz.normalized() if dist_sq > 0.01 else Vector3.FORWARD
		if impale_duration > 0.0 and enemy.has_method("apply_impale"):
			enemy.call("apply_impale", impale_duration)
		if enemy.has_method("take_damage"):
			enemy.call("take_damage", damage, kb_dir * knockback_force, is_fire)
			hit_any = true

	return hit_any


func _spawn_shockwave_safe(pos: Vector3, max_radius: float, color: Color, duration: float) -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var fx_parent: Node = tree.current_scene
	if fx_parent == null or not is_instance_valid(fx_parent):
		return
	VisualBuilder.spawn_shockwave_ring(fx_parent, pos, max_radius, color, duration)


func _spawn_burst_safe(pos: Vector3, color: Color, count: int, speed: float, scale_val: float) -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var fx_parent: Node = tree.current_scene
	if fx_parent == null or not is_instance_valid(fx_parent):
		return
	VisualBuilder.spawn_burst_particles(fx_parent, pos, color, count, speed, scale_val)


func _play_throttled_sfx(sfx_name: String, volume_db: float, min_interval_sec: float) -> void:
	var now_msec: int = Time.get_ticks_msec()
	var last_msec: int = _sfx_last_msec.get(sfx_name, -99999) as int
	if float(now_msec - last_msec) * 0.001 < min_interval_sec:
		return
	_sfx_last_msec[sfx_name] = now_msec
	SoundManager.play_sfx(sfx_name, volume_db)


func _exit_tree() -> void:
	if EventBus.part_attached.is_connected(_on_parts_changed):
		EventBus.part_attached.disconnect(_on_parts_changed)
	if EventBus.part_detached.is_connected(_on_parts_changed):
		EventBus.part_detached.disconnect(_on_parts_changed)
	if EventBus.part_burn_state_changed.is_connected(_on_burn_state_changed):
		EventBus.part_burn_state_changed.disconnect(_on_burn_state_changed)
	if EventBus.shrapnel_fired.is_connected(_on_shrapnel_fired):
		EventBus.shrapnel_fired.disconnect(_on_shrapnel_fired)
	if EventBus.earthquake_triggered.is_connected(_on_earthquake_triggered):
		EventBus.earthquake_triggered.disconnect(_on_earthquake_triggered)
	if EventBus.core_damaged.is_connected(_on_core_damaged):
		EventBus.core_damaged.disconnect(_on_core_damaged)

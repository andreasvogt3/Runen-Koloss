class_name SynergyManager
extends Node

## Ueberwacht angedockte Bauteile und aktiviert die 4 Runen-Synergien des Kolosses.

const STONE_THRESHOLD: int = 10
const SPEAR_THRESHOLD: int = 2
const MERGE_COUNT: int = 3
const BURNING_RAM_MULTIPLIER: float = 3.0
const TREBUCHET_RESOURCE_PATH: String = "res://parts/resources/trebuchet.tres"

var _socket_manager: SocketManager = null
var _trebuchet_data: PartData = null
var _active_ids: Dictionary = {}
var _stone_count: int = 0
var _burning_wood_count: int = 0
var _trebuchet_count: int = 0
var _spear_count: int = 0
var _is_evaluating: bool = false


func _ready() -> void:
	add_to_group("synergy_manager")
	_trebuchet_data = load(TREBUCHET_RESOURCE_PATH) as PartData

	EventBus.part_attached.connect(_on_parts_changed)
	EventBus.part_detached.connect(_on_parts_changed)
	EventBus.part_burn_state_changed.connect(_on_burn_state_changed)
	EventBus.shrapnel_fired.connect(_on_shrapnel_fired)


func set_socket_manager(mgr: SocketManager) -> void:
	_socket_manager = mgr
	_evaluate_synergies()


func get_ram_damage_multiplier() -> float:
	if _active_ids.has("burning_ram"):
		return BURNING_RAM_MULTIPLIER
	return 1.0


func has_avalanche_mass() -> bool:
	return _active_ids.has("avalanche_mass")


func has_iron_maiden() -> bool:
	return _active_ids.has("iron_maiden")


func get_stone_count() -> int:
	return _stone_count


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
	var burning_wood: int = 0
	var trebuchets: int = 0
	var spears: int = 0

	for part: BasePart in attached:
		if part.part_data == null:
			continue
		if part.part_data.category == PartData.PartCategory.STONE:
			stones += 1
		if part.part_data.category == PartData.PartCategory.WOOD and part.is_burning:
			burning_wood += 1
		if part.part_data.is_merged_upgrade:
			trebuchets += 1
		if part.part_data.mesh_type == PartData.MeshType.SPEAR_BARRICADE:
			spears += 1

	_stone_count = stones
	_burning_wood_count = burning_wood
	_trebuchet_count = trebuchets
	_spear_count = spears

	_set_synergy_state(
		"burning_ram",
		burning_wood > 0,
		"Brennender Rammbock",
		"300% Kontaktschaden beim Rammen mit brennendem Holz!"
	)
	_set_synergy_state(
		"avalanche_mass",
		stones >= STONE_THRESHOLD,
		"Lawinen-Masse",
		"Ab 10 Steinen loest Anhalten eine Erdbeben-Schockwelle aus!"
	)
	_set_synergy_state(
		"siege_crown",
		trebuchets > 0,
		"Belagerungs-Krone",
		"3 gleiche Geschuetze zu einem maechtigen Tribok verschmolzen!"
	)
	_set_synergy_state(
		"iron_maiden",
		spears >= SPEAR_THRESHOLD,
		"Eiserne Jungfrau",
		"Speer-Barrikaden spiessen Gegner auf und gewaehren +12 Zusatz-Ruestung!"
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
		var bucket: Array[BasePart] = groups[key as String] as Array[BasePart]
		while bucket.size() >= MERGE_COUNT:
			var trio: Array[BasePart] = [bucket[0], bucket[1], bucket[2]]
			bucket.remove_at(2)
			bucket.remove_at(1)
			bucket.remove_at(0)
			var merged: BasePart = _socket_manager.merge_parts_into_trebuchet(trio, _trebuchet_data)
			if merged != null:
				VisualBuilder.spawn_shockwave_ring(get_tree().current_scene, merged.global_position, 5.5, VisualBuilder.COL_GOLD, 0.45)
				EventBus.request_hit_stop.emit(0.04)
				EventBus.request_screen_shake.emit(0.45, 0.25)


func _set_synergy_state(syn_id: String, active: bool, display_name: String, description: String) -> void:
	var was_active: bool = _active_ids.has(syn_id)
	if active and not was_active:
		_active_ids[syn_id] = {"id": syn_id, "name": display_name, "desc": description}
		EventBus.synergy_activated.emit(syn_id, display_name, description)
	elif not active and was_active:
		_active_ids.erase(syn_id)
		EventBus.synergy_deactivated.emit(syn_id)


func _build_active_summary() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for key: Variant in _active_ids.keys():
		result.append(_active_ids[key as String] as Dictionary)
	return result


func _exit_tree() -> void:
	if EventBus.part_attached.is_connected(_on_parts_changed):
		EventBus.part_attached.disconnect(_on_parts_changed)
	if EventBus.part_detached.is_connected(_on_parts_changed):
		EventBus.part_detached.disconnect(_on_parts_changed)
	if EventBus.part_burn_state_changed.is_connected(_on_burn_state_changed):
		EventBus.part_burn_state_changed.disconnect(_on_burn_state_changed)
	if EventBus.shrapnel_fired.is_connected(_on_shrapnel_fired):
		EventBus.shrapnel_fired.disconnect(_on_shrapnel_fired)

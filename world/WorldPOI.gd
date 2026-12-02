class_name WorldPOI
extends StaticBody3D

## Interaktive Welt-Begegnungen (Belagerungs-Depots, Runen-Schreine, Schmiede-Altaere, Konvois, Festungen, Schatzkarren).

enum PoiType {
	SIEGE_DEPOT,
	RUNE_SHRINE,
	FORGE_ALTAR,
	SUPPLY_CONVOY,
	STRONGHOLD,
	TREASURE_CART
}

const PROXIMITY_RADIUS: float = 4.8
const FORGE_RECHARGE_DURATION: float = 35.0
const CONVOY_SPEED: float = 4.2

const DEPOT_PARTS: Array[String] = [
	"res://parts/resources/ballista.tres",
	"res://parts/resources/catapult.tres",
	"res://parts/resources/powder_barrel.tres",
	"res://parts/resources/iron_ram.tres",
	"res://parts/resources/rune_crystal.tres"
]

const CONVOY_PARTS: Array[String] = [
	"res://parts/resources/iron_ram.tres",
	"res://parts/resources/spear_barricade.tres",
	"res://parts/resources/windmill_blade.tres",
	"res://parts/resources/powder_barrel.tres"
]

var poi_id: int = 0
var poi_type: PoiType = PoiType.SIEGE_DEPOT
var title: String = "Welt-Ziel"

var _visual_root: Node3D = null
var _collision_shape: CollisionShape3D = null
var _spin_prop: MeshInstance3D = null

var _max_hp: float = 120.0
var _current_hp: float = 120.0
var _is_completed: bool = false
var _cooldown_timer: float = 0.0
var _waypoints: Array[Vector3] = []
var _waypoint_idx: int = 0
var _emit_accum: float = 0.0


func configure(id_val: int, spec: Dictionary) -> void:
	poi_id = id_val
	var raw_type: Variant = spec.get("poi_type", 0)
	poi_type = (int(raw_type) as PoiType) if raw_type != null else PoiType.SIEGE_DEPOT
	title = str(spec.get("title", "Welt-Ziel"))
	var raw_wp: Variant = spec.get("waypoints", [])
	_waypoints.clear()
	if raw_wp is Array:
		for wp: Variant in raw_wp as Array:
			if wp is Vector3:
				_waypoints.append(wp as Vector3)


func _ready() -> void:
	add_to_group("world_pois")
	collision_layer = 1
	collision_mask = 0

	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	_collision_shape = CollisionShape3D.new()
	add_child(_collision_shape)

	_build_poi_geometry()
	EventBus.poi_registered.emit(poi_id, int(poi_type), title, global_position)


func _build_poi_geometry() -> void:
	var box: BoxShape3D = BoxShape3D.new()
	match poi_type:
		PoiType.RUNE_SHRINE:
			_max_hp = 99999.0
			_spin_prop = VisualBuilder.build_rune_shrine(_visual_root)
			collision_layer = 0
			box.size = Vector3(0.5, 0.5, 0.5)
		PoiType.FORGE_ALTAR:
			_max_hp = 99999.0
			_spin_prop = VisualBuilder.build_forge_altar(_visual_root)
			collision_layer = 0
			box.size = Vector3(0.5, 0.5, 0.5)
		PoiType.SUPPLY_CONVOY:
			_max_hp = 95.0
			add_to_group("destructible_camps")
			VisualBuilder.build_supply_wagon(_visual_root)
			box.size = Vector3(2.8, 2.2, 3.8)
		PoiType.STRONGHOLD:
			_max_hp = 210.0
			add_to_group("destructible_camps")
			VisualBuilder.build_stronghold_keep(_visual_root)
			box.size = Vector3(4.8, 5.2, 4.8)
		PoiType.TREASURE_CART:
			_max_hp = 72.0
			add_to_group("destructible_camps")
			VisualBuilder.build_wooden_cart(_visual_root)
			box.size = Vector3(2.2, 1.8, 2.4)
		_:
			# SIEGE_DEPOT
			_max_hp = 125.0
			add_to_group("destructible_camps")
			VisualBuilder.build_watchtower(_visual_root)
			box.size = Vector3(3.0, 4.0, 3.0)

	_current_hp = _max_hp
	_collision_shape.shape = box
	_collision_shape.position = Vector3(0.0, box.size.y * 0.5, 0.0)


func _physics_process(delta: float) -> void:
	if _spin_prop != null and is_instance_valid(_spin_prop):
		_spin_prop.rotate_y(delta * (1.8 if _cooldown_timer <= 0.0 else 0.3))

	if _is_completed:
		return

	if _cooldown_timer > 0.0:
		_cooldown_timer = maxf(_cooldown_timer - delta, 0.0)
		if _cooldown_timer <= 0.0 and poi_type == PoiType.FORGE_ALTAR:
			EventBus.poi_updated.emit(poi_id, global_position, true)

	if poi_type == PoiType.SUPPLY_CONVOY and _waypoints.size() >= 2:
		_step_convoy_patrol(delta)

	if poi_type == PoiType.RUNE_SHRINE or poi_type == PoiType.FORGE_ALTAR:
		_check_core_proximity()


func _step_convoy_patrol(delta: float) -> void:
	var target: Vector3 = _waypoints[_waypoint_idx]
	var to_target: Vector3 = Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
	if to_target.length() <= 2.2:
		_waypoint_idx = (_waypoint_idx + 1) % _waypoints.size()
		return
	var dir: Vector3 = to_target.normalized()
	global_position.x += dir.x * CONVOY_SPEED * delta
	global_position.z += dir.z * CONVOY_SPEED * delta
	global_position.y = MedievalLevelBuilder.get_ground_y(get_tree(), global_position.x, global_position.z)
	if _visual_root != null:
		_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, atan2(dir.x, dir.z), minf(delta * 5.0, 1.0))
	_emit_accum += delta
	if _emit_accum >= 0.25:
		_emit_accum = 0.0
		EventBus.poi_updated.emit(poi_id, global_position, true)


func _check_core_proximity() -> void:
	if _cooldown_timer > 0.0:
		return
	var cores: Array[Node] = get_tree().get_nodes_in_group("player_core")
	if cores.is_empty() or not is_instance_valid(cores[0]):
		return
	var core: Node3D = cores[0] as Node3D
	if core == null:
		return
	var dist_xz: float = Vector2(core.global_position.x - global_position.x, core.global_position.z - global_position.z).length()
	if dist_xz > PROXIMITY_RADIUS:
		return

	if poi_type == PoiType.RUNE_SHRINE:
		_is_completed = true
		if core.has_method("apply_shrine_buff"):
			core.call("apply_shrine_buff", 1, 20.0)
		EventBus.spawn_rune_shard.emit(global_position + Vector3(0.0, 1.2, 0.0), 35)
		VisualBuilder.spawn_shockwave_ring(get_tree().current_scene, global_position, 7.0, VisualBuilder.COL_RUNE_BLUE, 0.45)
		EventBus.poi_updated.emit(poi_id, global_position, false)
		EventBus.poi_completed.emit(poi_id, int(poi_type), title, "+35% Tempo, Magnet & Feuerrate (20s)")
		EventBus.world_event_toast.emit("RUNEN-SCHREIN ERWECKT", title + ": Overdrive aktiv!", VisualBuilder.COL_RUNE_BLUE)
	elif poi_type == PoiType.FORGE_ALTAR:
		_cooldown_timer = FORGE_RECHARGE_DURATION
		if core.has_method("apply_forge_temper"):
			core.call("apply_forge_temper")
		VisualBuilder.spawn_shockwave_ring(get_tree().current_scene, global_position, 6.5, VisualBuilder.COL_GOLD, 0.45)
		EventBus.poi_updated.emit(poi_id, global_position, false)
		EventBus.poi_completed.emit(poi_id, int(poi_type), title, "Bauteile gehaertet & +25 Gold-Ruestung!")
		EventBus.world_event_toast.emit("SCHMIEDE-ALTAR", "Alle Bauteile repariert & gehaertet!", VisualBuilder.COL_GOLD)


func take_damage(amount: float, _knockback: Vector3 = Vector3.ZERO, _is_fire: bool = false) -> void:
	if _is_completed or poi_type == PoiType.RUNE_SHRINE or poi_type == PoiType.FORGE_ALTAR:
		return
	_current_hp -= amount
	VisualBuilder.flash_node_meshes(_visual_root, 0.08)
	if amount >= 1.0:
		EventBus.spawn_damage_number.emit(global_position + Vector3(0.0, 1.4, 0.0), amount, VisualBuilder.COL_GOLD, amount >= 45.0)
	if _current_hp <= 0.0:
		_complete_destructible_poi()


func _complete_destructible_poi() -> void:
	if _is_completed:
		return
	_is_completed = true

	var fx_parent: Node = get_tree().current_scene
	var fx_pos: Vector3 = global_position + Vector3(0.0, 1.0, 0.0)
	VisualBuilder.spawn_debris_chunks(fx_parent, fx_pos, MedievalMaterials.MatType.WEATHERED_STONE, 16, 8.5)
	VisualBuilder.spawn_burst_particles(fx_parent, fx_pos, VisualBuilder.COL_GOLD, 18, 9.0, 0.24)
	VisualBuilder.spawn_shockwave_ring(fx_parent, global_position, 8.5, VisualBuilder.COL_GOLD, 0.42)
	EventBus.request_hit_stop.emit(0.04)
	EventBus.request_screen_shake.emit(0.45, 0.25)

	var drop_count: int = 5 if poi_type == PoiType.SIEGE_DEPOT else (4 if poi_type == PoiType.STRONGHOLD else 3)
	var pool: Array[String] = DEPOT_PARTS if (poi_type == PoiType.SIEGE_DEPOT or poi_type == PoiType.STRONGHOLD) else CONVOY_PARTS
	for i: int in range(drop_count):
		var path: String = pool[i % pool.size()]
		var res: Resource = load(path)
		if is_instance_valid(res) and res is PartData:
			var ang: float = (float(i) / float(drop_count)) * TAU
			var launch: Vector3 = Vector3(cos(ang), 0.0, sin(ang)) * randf_range(4.0, 7.0)
			EventBus.spawn_loose_part.emit(res as PartData, fx_pos, launch)

	var shard_count: int = 6 if poi_type == PoiType.TREASURE_CART else 4
	for j: int in range(shard_count):
		EventBus.spawn_rune_shard.emit(fx_pos + Vector3(randf_range(-1.2, 1.2), 0.0, randf_range(-1.2, 1.2)), 14)

	var cores: Array[Node] = get_tree().get_nodes_in_group("player_core")
	if not cores.is_empty() and is_instance_valid(cores[0]) and cores[0].has_method("register_destruction_credit"):
		cores[0].call("register_destruction_credit", 3)

	var reward_msg: String = "Fette Beute geborgen!"
	if poi_type == PoiType.STRONGHOLD:
		reward_msg = "Festung geschleift!"
		EventBus.world_event_toast.emit("FESTUNG ZERSTOERT", title + " liegt in Truemmern!", VisualBuilder.COL_CRIMSON)
	elif poi_type == PoiType.SIEGE_DEPOT:
		reward_msg = "Belagerungswaffen gepluendert!"
		EventBus.world_event_toast.emit("WAFFEN-DEPOT GEKNACKT", title + ": Geschuetze erbeutet!", VisualBuilder.COL_GOLD)
	elif poi_type == PoiType.SUPPLY_CONVOY:
		reward_msg = "Konvoi abgefangen!"
		EventBus.world_event_toast.emit("KONVOI ZERSCHLAGEN", title + ": Nachschub erbeutet!", VisualBuilder.COL_GOLD)
	else:
		EventBus.world_event_toast.emit("SCHATZKARREN GEPLUENDERT", title, VisualBuilder.COL_GOLD)

	EventBus.poi_updated.emit(poi_id, global_position, false)
	EventBus.poi_completed.emit(poi_id, int(poi_type), title, reward_msg)
	EventBus.camp_destroyed.emit(global_position)
	queue_free()

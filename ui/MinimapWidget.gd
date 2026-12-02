class_name MinimapWidget
extends Control

## Handgefertigte mittelalterliche Echtzeit-Minimap mit Terrain-Strassen, Fluss, POIs, Garnisonen & Kompass.

const MAP_SIZE: float = 188.0
const RADAR_WORLD_RADIUS: float = 108.0
const REDRAW_INTERVAL: float = 0.065

var _snapshot_loaded: bool = false
var _roads: Array[PackedVector2Array] = []
var _river: PackedVector2Array = PackedVector2Array()
var _boss_bastion: Vector2 = Vector2.ZERO
var _pois: Dictionary = {}
var _core_ref: Node3D = null
var _redraw_timer: float = 0.0
var _pulse_time: float = 0.0
var _player_yaw: float = 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(MAP_SIZE, MAP_SIZE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	EventBus.poi_registered.connect(_on_poi_registered)
	EventBus.poi_updated.connect(_on_poi_updated)
	EventBus.poi_completed.connect(_on_poi_completed)


func _exit_tree() -> void:
	if EventBus.poi_registered.is_connected(_on_poi_registered):
		EventBus.poi_registered.disconnect(_on_poi_registered)
	if EventBus.poi_updated.is_connected(_on_poi_updated):
		EventBus.poi_updated.disconnect(_on_poi_updated)
	if EventBus.poi_completed.is_connected(_on_poi_completed):
		EventBus.poi_completed.disconnect(_on_poi_completed)
	_pois.clear()


func _process(delta: float) -> void:
	_pulse_time += delta
	_redraw_timer -= delta
	if _redraw_timer <= 0.0:
		_redraw_timer = REDRAW_INTERVAL
		if not _snapshot_loaded:
			_try_load_snapshot()
		queue_redraw()


func _try_load_snapshot() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var builders: Array[Node] = tree.get_nodes_in_group("level_builder")
	if builders.is_empty() or not is_instance_valid(builders[0]):
		return
	var b: Node = builders[0]
	if not b.has_method("get_minimap_snapshot"):
		return
	var snap: Dictionary = b.call("get_minimap_snapshot") as Dictionary
	if snap.is_empty():
		return
	_snapshot_loaded = true
	var raw_roads: Variant = snap.get("roads", [])
	_roads.clear()
	if raw_roads is Array:
		for poly: Variant in raw_roads as Array:
			if poly is PackedVector2Array:
				_roads.append(poly as PackedVector2Array)
	var raw_river: Variant = snap.get("river", PackedVector2Array())
	if raw_river is PackedVector2Array:
		_river = raw_river as PackedVector2Array
	var raw_bastion: Variant = snap.get("boss_bastion", Vector2.ZERO)
	if raw_bastion is Vector2:
		_boss_bastion = raw_bastion as Vector2


func _get_core_node() -> Node3D:
	if _core_ref != null and is_instance_valid(_core_ref) and _core_ref.is_inside_tree():
		return _core_ref
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var cores: Array[Node] = tree.get_nodes_in_group("player_core")
	if cores.is_empty() or not is_instance_valid(cores[0]):
		_core_ref = null
		return null
	_core_ref = cores[0] as Node3D
	return _core_ref


func _on_poi_registered(poi_id: int, poi_type: int, title: String, world_pos: Vector3) -> void:
	_pois[poi_id] = {
		"type": poi_type,
		"title": title,
		"pos": Vector2(world_pos.x, world_pos.z),
		"active": true
	}
	queue_redraw()


func _on_poi_updated(poi_id: int, world_pos: Vector3, active: bool) -> void:
	if _pois.has(poi_id):
		var entry: Dictionary = _pois[poi_id] as Dictionary
		entry["pos"] = Vector2(world_pos.x, world_pos.z)
		entry["active"] = active
		_pois[poi_id] = entry


func _on_poi_completed(poi_id: int, _poi_type: int, _title: String, _reward: String) -> void:
	if _pois.has(poi_id):
		var entry: Dictionary = _pois[poi_id] as Dictionary
		entry["active"] = false
		_pois[poi_id] = entry
	queue_redraw()


func _world_to_map(world_xz: Vector2, center_xz: Vector2, map_center: Vector2, inner_radius: float) -> Vector2:
	var rel: Vector2 = (world_xz - center_xz) / RADAR_WORLD_RADIUS
	return map_center + rel * inner_radius


func _draw() -> void:
	var sz: Vector2 = size
	var center: Vector2 = sz * 0.5
	var outer_r: float = minf(sz.x, sz.y) * 0.48
	var inner_r: float = outer_r - 7.0

	# Pergament- & Eisenrahmen-Scheibe
	draw_circle(center, outer_r + 2.0, Color(0.05, 0.06, 0.08, 0.94))
	draw_circle(center, inner_r, Color(0.11, 0.14, 0.12, 0.92))
	draw_arc(center, inner_r * 0.50, 0.0, TAU, 36, Color(0.35, 0.40, 0.36, 0.22), 1.0)
	draw_arc(center, inner_r * 0.85, 0.0, TAU, 48, Color(0.35, 0.40, 0.36, 0.18), 1.0)

	var core: Node3D = _get_core_node()
	var player_xz: Vector2 = Vector2(core.global_position.x, core.global_position.z) if core != null else Vector2.ZERO
	if core != null and core is CharacterBody3D:
		var body: CharacterBody3D = core as CharacterBody3D
		var hv: Vector2 = Vector2(body.velocity.x, body.velocity.z)
		if hv.length_squared() > 0.4:
			_player_yaw = atan2(hv.x, -hv.y)

	# Fluss zeichnen (innerhalb Kreis)
	if _river.size() >= 2:
		for i: int in range(_river.size() - 1):
			var p0: Vector2 = _world_to_map(_river[i], player_xz, center, inner_r)
			var p1: Vector2 = _world_to_map(_river[i + 1], player_xz, center, inner_r)
			if p0.distance_to(center) <= inner_r and p1.distance_to(center) <= inner_r:
				draw_line(p0, p1, Color(0.20, 0.56, 0.78, 0.85), 5.0, true)

	# Gekruemmte Strassen zeichnen
	for road: PackedVector2Array in _roads:
		if road.size() < 2:
			continue
		for i: int in range(road.size() - 1):
			var rp0: Vector2 = _world_to_map(road[i], player_xz, center, inner_r)
			var rp1: Vector2 = _world_to_map(road[i + 1], player_xz, center, inner_r)
			if rp0.distance_to(center) <= inner_r and rp1.distance_to(center) <= inner_r:
				draw_line(rp0, rp1, Color(0.62, 0.52, 0.38, 0.72), 2.4, true)

	var tree: SceneTree = get_tree()
	if tree != null:
		# Zerstoerbare Gebaeude
		for camp: Node in tree.get_nodes_in_group("destructible_camps"):
			if not is_instance_valid(camp) or not (camp is Node3D) or camp.is_in_group("world_hazards"):
				continue
			var c3: Node3D = camp as Node3D
			var cp: Vector2 = _world_to_map(Vector2(c3.global_position.x, c3.global_position.z), player_xz, center, inner_r)
			if cp.distance_to(center) <= inner_r - 3.0:
				draw_circle(cp, 2.2, Color(0.86, 0.68, 0.36, 0.78))

		# Interaktive Welt-Fallen (Pulverfaesser, Rollstaemme, Barrikaden) als Rauten
		for hz: Node in tree.get_nodes_in_group("world_hazards"):
			if not is_instance_valid(hz) or not (hz is Node3D):
				continue
			var h3: Node3D = hz as Node3D
			var hp: Vector2 = _world_to_map(Vector2(h3.global_position.x, h3.global_position.z), player_xz, center, inner_r)
			if hp.distance_to(center) > inner_r - 3.0:
				continue
			var htype: int = int(hz.get("hazard_type")) if ("hazard_type" in hz) else 0
			var hcol: Color = Color(1.0, 0.44, 0.14, 0.95) if htype == 0 else (Color(0.95, 0.72, 0.24, 0.92) if htype == 1 else Color(0.72, 0.64, 0.52, 0.90))
			var hr: float = 3.2
			var diamond: PackedVector2Array = PackedVector2Array([
				hp + Vector2(0.0, -hr), hp + Vector2(hr, 0.0), hp + Vector2(0.0, hr), hp + Vector2(-hr, 0.0)
			])
			draw_colored_polygon(diamond, hcol)
			draw_polyline(diamond + PackedVector2Array([diamond[0]]), Color(0.08, 0.06, 0.05, 0.95), 1.0, true)

		# Gegner (Bannertraeger gold-umrandet)
		for en: Node in tree.get_nodes_in_group("enemies"):
			if not is_instance_valid(en) or not (en is Node3D):
				continue
			var e3: Node3D = en as Node3D
			var ep: Vector2 = _world_to_map(Vector2(e3.global_position.x, e3.global_position.z), player_xz, center, inner_r)
			if ep.distance_to(center) <= inner_r - 3.0:
				if en is BaseEnemy and (en as BaseEnemy).enemy_role == BaseEnemy.EnemyRole.BANNER_BEARER:
					draw_circle(ep, 3.2, Color(0.98, 0.80, 0.22, 0.95))
					draw_circle(ep, 2.2, Color(0.96, 0.24, 0.20, 0.95))
				else:
					draw_circle(ep, 2.1, Color(0.95, 0.28, 0.25, 0.85))

	# POIs (inkl. Festungen & Runen-Schreine)
	for poi_key: Variant in _pois.keys():
		var entry: Dictionary = _pois[poi_key] as Dictionary
		if not bool(entry.get("active", false)):
			continue
		var ptype: int = int(entry.get("type", 0))
		var wxz: Vector2 = entry.get("pos", Vector2.ZERO) as Vector2
		var mp: Vector2 = _world_to_map(wxz, player_xz, center, inner_r)
		var off: Vector2 = mp - center
		var clamped_edge: bool = false
		if off.length() > inner_r - 5.0:
			if ptype != 4 and ptype != 1 and ptype != 2:
				continue
			mp = center + off.normalized() * (inner_r - 4.0)
			clamped_edge = true
		var col: Color = Color(1.0, 0.84, 0.26, 1.0)
		if ptype == 1:
			col = Color(0.32, 0.90, 1.0, 1.0)
		elif ptype == 2:
			col = Color(1.0, 0.62, 0.20, 1.0)
		elif ptype == 3:
			col = Color(0.42, 0.76, 1.0, 1.0)
		elif ptype == 4:
			col = Color(1.0, 0.28, 0.24, 1.0)
		var r_sz: float = 3.2 if clamped_edge else 4.2
		draw_circle(mp, r_sz + 1.2, Color(0.05, 0.05, 0.06, 0.9))
		draw_circle(mp, r_sz, col)

	# Boss oder Boss-Bastion Marker (inkl. Randpfeil)
	var boss_xz: Vector2 = _boss_bastion
	var boss_live: bool = false
	if tree != null:
		var bosses: Array[Node] = tree.get_nodes_in_group("bosses")
		if not bosses.is_empty() and is_instance_valid(bosses[0]) and bosses[0] is Node3D:
			var b3: Node3D = bosses[0] as Node3D
			boss_xz = Vector2(b3.global_position.x, b3.global_position.z)
			boss_live = true

	if boss_live or _boss_bastion.length_squared() > 1.0:
		var bp: Vector2 = _world_to_map(boss_xz, player_xz, center, inner_r)
		var boff: Vector2 = bp - center
		if boff.length() > inner_r - 5.0:
			bp = center + boff.normalized() * (inner_r - 3.5)
		var pulse_r: float = (6.2 if boss_live else 5.0) + sin(_pulse_time * 6.0) * 1.4
		draw_arc(bp, pulse_r, 0.0, TAU, 16, Color(1.0, 0.28, 0.24, 0.95), 2.0)
		draw_circle(bp, 3.8 if boss_live else 3.0, Color(1.0, 0.85, 0.30, 1.0) if boss_live else Color(0.86, 0.24, 0.22, 0.90))

	# Spieler-Pfeil im Zentrum
	var dir_vec: Vector2 = Vector2(sin(_player_yaw), -cos(_player_yaw))
	var side_vec: Vector2 = Vector2(-dir_vec.y, dir_vec.x)
	var pts: PackedVector2Array = PackedVector2Array([
		center + dir_vec * 7.5,
		center - dir_vec * 5.0 + side_vec * 5.0,
		center - dir_vec * 2.5,
		center - dir_vec * 5.0 - side_vec * 5.0
	])
	draw_colored_polygon(pts, Color(0.32, 0.92, 1.0, 1.0))
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.95, 0.82, 0.36, 1.0), 1.4, true)

	# Doppelter Eisen-/Gold-Ring & Kompass-Kerben
	draw_arc(center, inner_r + 1.5, 0.0, TAU, 64, Color(0.878, 0.682, 0.235, 0.92), 2.2)
	draw_arc(center, outer_r + 1.0, 0.0, TAU, 64, Color(0.28, 0.30, 0.34, 0.96), 2.4)
	for tick_ang: float in [0.0, PI * 0.5, PI, PI * 1.5]:
		var u: Vector2 = Vector2(cos(tick_ang), sin(tick_ang))
		draw_line(center + u * (inner_r - 2.0), center + u * (outer_r + 1.5), Color(0.96, 0.82, 0.38, 0.95), 2.2)

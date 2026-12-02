class_name MedievalLevelBuilder
extends Node3D

## Prozeduraler 320m-Terrain-, Strassennetz- und Distrikt-Generator fuer 10 Mittelalter-Biome.

enum BiomeId {
	MILL_VILLAGE,
	MARKET_TOWN,
	RIVER_BRIDGE,
	MISTY_FOREST,
	STONE_QUARRY,
	RUINED_ABBEY,
	WAR_CAMP,
	BURNING_FIELDS,
	CASTLE_BASTION,
	THRONE_COURT
}

enum PoiType {
	SIEGE_DEPOT = 0,
	RUNE_SHRINE = 1,
	FORGE_ALTAR = 2,
	SUPPLY_CONVOY = 3,
	STRONGHOLD = 4,
	TREASURE_CART = 5
}

const TERRAIN_SIZE: float = 320.0
const WORLD_PLAYABLE_HALF: float = 138.0
const GRID_SUBDIVISIONS: int = 112
const ARENA_WALL_HALF: float = 140.0
const BORDER_MIN_OUTER: float = 138.0
const BORDER_MAX_OUTER: float = 158.0
const CENTER_CLEAR_RADIUS: float = 12.0
const ROAD_CLEAR_HALF_WIDTH: float = 4.4
const SPAWN_MARKER_CLEAR_RADIUS: float = 5.0

const RIVER_WATER_Y: float = -0.52
const RIVER_HALF_WIDTH: float = 8.4

const CAMP_SCENE_PATH: String = "res://world/DestructibleCamp.tscn"
const TERRAIN_SHADER_PATH: String = "res://shaders/terrain_splat.gdshader"
const WATER_SHADER_PATH: String = "res://shaders/medieval_water.gdshader"
const FOLIAGE_BUILDER_PATH: String = "res://world/WorldFoliageBuilder.gd"

const SPAWN_MARKER_COORDS: Array[Vector2] = [
	Vector2(48.0, 0.0),
	Vector2(41.6, 24.0),
	Vector2(24.0, 41.6),
	Vector2(0.0, 48.0),
	Vector2(-24.0, 41.6),
	Vector2(-41.6, 24.0),
	Vector2(-48.0, 0.0),
	Vector2(-41.6, -24.0),
	Vector2(-24.0, -41.6),
	Vector2(0.0, -48.0),
	Vector2(24.0, -41.6),
	Vector2(41.6, -24.0)
]

const RIVER_BRIDGE_Z: Array[float] = [-84.0, 0.0, 84.0]
const RIVER_FORD_Z: Array[float] = [-42.0, 42.0]
const GATE_POSITIONS: Array[Vector2] = [
	Vector2(0.0, -139.5),
	Vector2(0.0, 139.5),
	Vector2(-139.5, 0.0),
	Vector2(139.5, 0.0)
]

var current_biome: int = BiomeId.MILL_VILLAGE
var _generated_root: Node3D = null
var _camp_scene: PackedScene = null
var _foliage_builder: Node = null
var _terrain_shader: Shader = null
var _water_shader: Shader = null

var _layout_biome: int = -1
var _districts: Array[Dictionary] = []
var _boss_bastion_2d: Vector2 = Vector2(76.0, -56.0)
var _road_polylines: Array[PackedVector2Array] = []
var _road_widths: Array[float] = []
var _road_aabbs: Array[Rect2] = []
var _river_polyline: PackedVector2Array = PackedVector2Array()
var _placed_structures_2d: Array[Vector2] = []
var _poi_specs: Array[Dictionary] = []
var _poi_positions_2d: Array[Vector2] = []
var _garrison_anchors: Array[Vector3] = []
var _hazard_specs: Array[Dictionary] = []


func _ready() -> void:
	add_to_group("level_builder")
	_camp_scene = load(CAMP_SCENE_PATH) as PackedScene
	_terrain_shader = load(TERRAIN_SHADER_PATH) as Shader
	_water_shader = load(WATER_SHADER_PATH) as Shader
	_ensure_biome_layout()


static func get_world_bound(tree: SceneTree) -> float:
	if tree == null:
		return WORLD_PLAYABLE_HALF
	var builders: Array[Node] = tree.get_nodes_in_group("level_builder")
	if builders.is_empty():
		return WORLD_PLAYABLE_HALF
	var first_node: Node = builders[0]
	if not is_instance_valid(first_node):
		return WORLD_PLAYABLE_HALF
	var builder: MedievalLevelBuilder = first_node as MedievalLevelBuilder
	if builder == null:
		return WORLD_PLAYABLE_HALF
	return builder.get_playable_half()


func get_playable_half() -> float:
	return WORLD_PLAYABLE_HALF


static func get_ground_y(tree: SceneTree, x: float, z: float) -> float:
	if tree == null:
		return 0.0
	var builders: Array[Node] = tree.get_nodes_in_group("level_builder")
	if builders.is_empty():
		return 0.0
	var first_node: Node = builders[0]
	if not is_instance_valid(first_node):
		return 0.0
	var builder: MedievalLevelBuilder = first_node as MedievalLevelBuilder
	if builder == null:
		return 0.0
	return builder.get_terrain_height(x, z)


static func _smoothstep(edge0: float, edge1: float, val: float) -> float:
	var t: float = clampf((val - edge0) / maxf(edge1 - edge0, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func get_foliage_builder() -> Node:
	return _foliage_builder


func get_boss_bastion_pos() -> Vector3:
	_ensure_biome_layout()
	return Vector3(_boss_bastion_2d.x, get_terrain_height(_boss_bastion_2d.x, _boss_bastion_2d.y), _boss_bastion_2d.y)


func get_garrison_anchors() -> Array[Vector3]:
	_ensure_biome_layout()
	var result: Array[Vector3] = []
	for pt: Vector3 in _garrison_anchors:
		result.append(pt)
	return result


func get_poi_spawn_specs() -> Array[Dictionary]:
	_ensure_biome_layout()
	var result: Array[Dictionary] = []
	for spec: Dictionary in _poi_specs:
		result.append(spec.duplicate(true))
	return result


func get_hazard_spawn_specs() -> Array[Dictionary]:
	_ensure_biome_layout()
	var result: Array[Dictionary] = []
	for spec: Dictionary in _hazard_specs:
		result.append(spec.duplicate(true))
	return result


func get_minimap_snapshot() -> Dictionary:
	_ensure_biome_layout()
	var district_list: Array[Dictionary] = []
	for d: Dictionary in _districts:
		var dname: String = str(d.get("name", "Bezirk"))
		var dpos: Vector2 = _dict_vec2(d, "pos", Vector2.ZERO)
		district_list.append({
			"name": dname,
			"pos": dpos
		})
	var roads_copy: Array[PackedVector2Array] = []
	for poly: PackedVector2Array in _road_polylines:
		roads_copy.append(poly)
	return {
		"world_half": WORLD_PLAYABLE_HALF,
		"roads": roads_copy,
		"river": _river_polyline,
		"districts": district_list,
		"boss_bastion": _boss_bastion_2d
	}


func is_point_clear_for_foliage(pos: Vector2, min_center_dist: float = CENTER_CLEAR_RADIUS, object_radius: float = 0.0) -> bool:
	if not _is_clear_corridor(pos, min_center_dist, object_radius):
		return false
	for spos: Vector2 in _placed_structures_2d:
		if pos.distance_to(spos) < (4.2 + object_radius):
			return false
	for ppos: Vector2 in _poi_positions_2d:
		if pos.distance_to(ppos) < (4.8 + object_radius):
			return false
	if pos.distance_to(_boss_bastion_2d) < (15.0 + object_radius):
		return false
	return true


func _dict_vec2(d: Dictionary, key: String, fallback: Vector2) -> Vector2:
	if not d.has(key):
		return fallback
	var v: Variant = d[key]
	if typeof(v) == TYPE_VECTOR2:
		return v
	return fallback


func _get_river_center_x(z: float) -> float:
	return 22.0 * cos(z * 0.021) + 7.5 * sin(z * 0.036)


func _get_river_tangent_angle(z: float) -> float:
	var dx: float = _get_river_center_x(z + 1.0) - _get_river_center_x(z - 1.0)
	return atan2(dx, 2.0)


func _is_near_river_crossing(z: float, half_span: float) -> bool:
	for bz: float in RIVER_BRIDGE_Z:
		if absf(z - bz) < half_span:
			return true
	for fz: float in RIVER_FORD_Z:
		if absf(z - fz) < half_span:
			return true
	return false


func _is_clear_corridor(pos: Vector2, min_center_dist: float = CENTER_CLEAR_RADIUS, object_radius: float = 0.0) -> bool:
	_ensure_biome_layout()
	if pos.length() < (min_center_dist + object_radius):
		return false
	if maxf(absf(pos.x), absf(pos.y)) > (WORLD_PLAYABLE_HALF - 3.5 - object_radius):
		return false
	if _distance_to_roads(pos) < (1.4 + object_radius):
		return false
	if current_biome == BiomeId.RIVER_BRIDGE:
		var rx: float = _get_river_center_x(pos.y)
		if absf(pos.x - rx) < (RIVER_HALF_WIDTH + 3.2 + object_radius):
			return false
	for gate: Vector2 in GATE_POSITIONS:
		if pos.distance_to(gate) < (12.0 + object_radius):
			return false
	for sp: Vector2 in SPAWN_MARKER_COORDS:
		if pos.distance_to(sp) < (SPAWN_MARKER_CLEAR_RADIUS + object_radius):
			return false
	return true


func get_terrain_height(x: float, z: float) -> float:
	_ensure_biome_layout()
	var dist_center: float = sqrt(x * x + z * z)
	var courtyard_blend: float = _smoothstep(10.5, 24.0, dist_center)
	var raw_hill: float = _compute_raw_hill_height(x, z)
	var base_h: float = raw_hill * courtyard_blend

	# Sanfte Glaettung entlang kurviger Strassen
	var road_w: float = _compute_road_weight(x, z)
	base_h *= lerpf(1.0, 0.78, road_w)

	# Distrikt-Plateaus auf natuerlicher Gelaendehoehe fuer saubere Gebaeude-Fundamente
	for d: Dictionary in _districts:
		var dpos: Vector2 = _dict_vec2(d, "pos", Vector2.ZERO)
		var drad: float = float(d.get("radius", 18.0))
		var target_h: float = float(d.get("base_y", 0.0))
		var dist_d: float = Vector2(x, z).distance_to(dpos)
		if dist_d < drad + 12.0:
			var flat_t: float = 1.0 - _smoothstep(drad * 0.55, drad + 12.0, dist_d)
			base_h = lerpf(base_h, target_h, flat_t * 0.88)

	# Biom-spezifische Relief-Formung
	match current_biome:
		BiomeId.STONE_QUARRY:
			var step1: float = _smoothstep(34.0, 50.0, dist_center) * 1.45
			var step2: float = _smoothstep(74.0, 92.0, dist_center) * 1.65
			base_h = base_h * 0.45 + step1 + step2

		BiomeId.CASTLE_BASTION, BiomeId.THRONE_COURT, BiomeId.MARKET_TOWN:
			base_h *= 0.46
			var dist_boss: float = Vector2(x, z).distance_to(_boss_bastion_2d)
			var boss_terrace: float = (1.0 - _smoothstep(14.0, 28.0, dist_boss)) * 1.45
			base_h += boss_terrace

		BiomeId.RIVER_BRIDGE:
			var rx: float = _get_river_center_x(z)
			var dist_river: float = absf(x - rx)
			var bank_clear: float = _smoothstep(9.0, 19.0, dist_river)
			var river_bed: float = -1.62 * (1.0 - _smoothstep(5.4, 13.5, dist_river))

			# 2 flache Kies-Furten (begehbar/befahrbar)
			var ford_blend: float = 0.0
			for fz: float in RIVER_FORD_Z:
				ford_blend = maxf(ford_blend, 1.0 - _smoothstep(4.5, 9.5, absf(z - fz)))
			var bed_with_fords: float = lerpf(river_bed, -0.56, ford_blend * (1.0 - _smoothstep(7.5, 13.5, dist_river)))

			# 3 breite Steinbruecken mit sanften Zufahrtsrampen
			var bridge_z_blend: float = 0.0
			for bz: float in RIVER_BRIDGE_Z:
				bridge_z_blend = maxf(bridge_z_blend, 1.0 - _smoothstep(5.2, 10.0, absf(z - bz)))
			var bridge_span_blend: float = 1.0 - _smoothstep(8.2, 17.5, dist_river)
			var bridge_arch: float = 0.56 * (1.0 - _smoothstep(8.2, 16.5, dist_river))
			var bank_h: float = base_h * 0.62 * bank_clear
			base_h = lerpf(bank_h + bed_with_fords, bridge_arch, bridge_z_blend * bridge_span_blend)

		_:
			base_h *= 0.95

	# Aeusserer Gebirgsrand (138m..160m) mit Paessen fuer Torhaeuser und Flusslauf
	var edge: float = maxf(absf(x), absf(z))
	if edge > 134.0:
		var rim_t: float = _smoothstep(136.0, 159.0, edge)
		var pass_carve: float = 1.0
		for gate: Vector2 in GATE_POSITIONS:
			var gd: float = Vector2(x, z).distance_to(gate)
			pass_carve = minf(pass_carve, _smoothstep(7.5, 20.0, gd))
		if current_biome == BiomeId.RIVER_BRIDGE:
			var rx_rim: float = _get_river_center_x(z)
			pass_carve = minf(pass_carve, _smoothstep(7.5, 16.0, absf(x - rx_rim)))
		var ridge_var: float = 0.78 + 0.24 * sin(x * 0.075 + 0.6) * cos(z * 0.075 - 0.4) + 0.16 * cos((x - z) * 0.052)
		base_h += rim_t * pass_carve * 15.5 * ridge_var

	return base_h


func _compute_raw_hill_height(x: float, z: float) -> float:
	var w1: float = sin(x * 0.023 + 0.45) * cos(z * 0.020 - 0.35) * 2.45
	var w2: float = cos((x * 0.78 - z * 0.62) * 0.017) * 1.55
	var w3: float = sin((x + z) * 0.031 + 1.15) * 0.68
	var h: float = w1 + w2 + w3
	if h < 0.0:
		return maxf(h * 0.54, -2.0)
	return minf(h * 0.98, 4.5)


func get_splat_weights(x: float, z: float) -> Color:
	_ensure_biome_layout()
	var pos: Vector2 = Vector2(x, z)
	var r_road: float = _compute_road_weight(x, z)

	var edge: float = maxf(absf(x), absf(z))
	var rim_rock: float = _smoothstep(134.0, 148.0, edge) * 0.92
	var hill_crest: float = _smoothstep(2.5, 4.3, _compute_raw_hill_height(x, z)) * 0.42
	var g_rock: float = maxf(rim_rock, hill_crest)
	if current_biome == BiomeId.STONE_QUARRY:
		var dist_c: float = pos.length()
		var terrace_rock: float = _smoothstep(32.0, 48.0, dist_c) * 0.55 + _smoothstep(72.0, 90.0, dist_c) * 0.32
		g_rock = maxf(g_rock, clampf(terrace_rock, 0.0, 0.88))

	var b_mud: float = 0.0
	match current_biome:
		BiomeId.RIVER_BRIDGE:
			var rx: float = _get_river_center_x(z)
			var dist_river: float = absf(x - rx)
			var bank_mud: float = 1.0 - _smoothstep(7.2, 15.0, dist_river)
			var bridge_suppress: float = 0.0
			for bz: float in RIVER_BRIDGE_Z:
				bridge_suppress = maxf(bridge_suppress, 1.0 - _smoothstep(5.0, 9.0, absf(z - bz)))
			b_mud = bank_mud * (1.0 - bridge_suppress * 0.85)
		BiomeId.BURNING_FIELDS, BiomeId.WAR_CAMP:
			var scorch_n: float = 0.5 + 0.5 * sin(x * 0.048 + 1.2) * cos(z * 0.044 - 0.7)
			b_mud = _smoothstep(0.56, 0.88, scorch_n) * 0.82
		BiomeId.RUINED_ABBEY, BiomeId.MISTY_FOREST:
			var moss_n: float = 0.5 + 0.5 * cos(x * 0.042 - 0.5) * sin(z * 0.039 + 0.8)
			b_mud = _smoothstep(0.50, 0.85, moss_n) * 0.65
		_:
			var dirt_n: float = 0.5 + 0.5 * sin((x + z) * 0.038)
			b_mud = _smoothstep(0.68, 0.94, dirt_n) * 0.35

	return Color(
		clampf(r_road, 0.0, 1.0),
		clampf(g_rock, 0.0, 1.0),
		clampf(b_mud, 0.0, 1.0),
		1.0
	)


func _compute_road_weight(x: float, z: float) -> float:
	var pos: Vector2 = Vector2(x, z)
	var dist_center: float = pos.length()
	var weight: float = 1.0 - _smoothstep(9.5, 13.8, dist_center)

	for d: Dictionary in _districts:
		var dpos: Vector2 = _dict_vec2(d, "pos", Vector2.ZERO)
		var plaza_r: float = 13.2 if bool(d.get("is_boss", false)) else 9.8
		var dist_d: float = pos.distance_to(dpos)
		if dist_d < plaza_r + 4.5:
			var pw: float = (1.0 - _smoothstep(plaza_r - 1.5, plaza_r + 4.5, dist_d)) * 0.95
			weight = maxf(weight, pw)

	var signed_road_dist: float = _distance_to_roads(pos)
	if signed_road_dist < 2.6:
		var rw: float = 1.0 - _smoothstep(-0.3, 2.6, signed_road_dist)
		weight = maxf(weight, rw)

	return clampf(weight, 0.0, 1.0)


func _distance_to_roads(pos: Vector2) -> float:
	var best_dist: float = 9999.0
	for i: int in range(_road_polylines.size()):
		var box: Rect2 = _road_aabbs[i]
		if not box.has_point(pos):
			continue
		var poly: PackedVector2Array = _road_polylines[i]
		var half_w: float = _road_widths[i]
		for s: int in range(poly.size() - 1):
			var d: float = _point_to_segment_dist(pos, poly[s], poly[s + 1]) - half_w
			if d < best_dist:
				best_dist = d
	return best_dist


static func _point_to_segment_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var len_sq: float = ab.length_squared()
	if len_sq <= 0.0001:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	var proj: Vector2 = a + ab * t
	return p.distance_to(proj)


func build_level(biome_id: int, village_density: float, camps_container: Node3D) -> void:
	current_biome = biome_id
	_layout_biome = -1
	_ensure_biome_layout()

	if _camp_scene == null:
		_camp_scene = load(CAMP_SCENE_PATH) as PackedScene
	if _terrain_shader == null:
		_terrain_shader = load(TERRAIN_SHADER_PATH) as Shader
	if _water_shader == null:
		_water_shader = load(WATER_SHADER_PATH) as Shader

	if _generated_root != null and is_instance_valid(_generated_root):
		_generated_root.queue_free()
	_foliage_builder = null

	_generated_root = Node3D.new()
	_generated_root.name = "GeneratedLevel"
	add_child(_generated_root)

	_build_terrain_mesh()
	_build_perimeter_fortifications()
	_build_biome_landmarks()
	_build_biome_sightline_landmarks()
	_spawn_village_structures(village_density, camps_container)
	_populate_foliage()


func _populate_foliage() -> void:
	if not ResourceLoader.exists(FOLIAGE_BUILDER_PATH):
		return
	var foliage_res: Resource = load(FOLIAGE_BUILDER_PATH)
	if not is_instance_valid(foliage_res):
		return
	var foliage_script: GDScript = foliage_res as GDScript
	if foliage_script == null:
		return
	var inst: Variant = foliage_script.new()
	if not is_instance_valid(inst):
		return
	var inst_node: Node = inst as Node
	if inst_node == null:
		return
	_foliage_builder = inst_node
	_foliage_builder.name = "WorldFoliageBuilder"
	_generated_root.add_child(_foliage_builder)
	var height_fn: Callable = Callable(self, "get_terrain_height")
	var splat_fn: Callable = Callable(self, "get_splat_weights")
	var clear_fn: Callable = Callable(self, "is_point_clear_for_foliage")
	_foliage_builder.call("populate_world", _generated_root, current_biome, height_fn, splat_fn, WORLD_PLAYABLE_HALF, clear_fn)


func _build_terrain_mesh() -> void:
	var stride: int = GRID_SUBDIVISIONS + 1
	var half: float = TERRAIN_SIZE * 0.5
	var step: float = TERRAIN_SIZE / float(GRID_SUBDIVISIONS)

	var heights: PackedFloat32Array = PackedFloat32Array()
	heights.resize(stride * stride)
	var splats: PackedColorArray = PackedColorArray()
	splats.resize(stride * stride)

	for gz: int in range(stride):
		var z: float = -half + float(gz) * step
		var row_offset: int = gz * stride
		for gx: int in range(stride):
			var x: float = -half + float(gx) * step
			var idx: int = row_offset + gx
			heights[idx] = get_terrain_height(x, z)
			splats[idx] = get_splat_weights(x, z)

	var normals: PackedVector3Array = PackedVector3Array()
	normals.resize(stride * stride)
	var two_step: float = step * 2.0
	for gz: int in range(stride):
		var gz_prev: int = maxi(gz - 1, 0)
		var gz_next: int = mini(gz + 1, GRID_SUBDIVISIONS)
		for gx: int in range(stride):
			var gx_prev: int = maxi(gx - 1, 0)
			var gx_next: int = mini(gx + 1, GRID_SUBDIVISIONS)
			var h_l: float = heights[gz * stride + gx_prev]
			var h_r: float = heights[gz * stride + gx_next]
			var h_u: float = heights[gz_prev * stride + gx]
			var h_d: float = heights[gz_next * stride + gx]
			var n: Vector3 = Vector3(h_l - h_r, two_step, h_u - h_d).normalized()
			normals[gz * stride + gx] = n

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for gz: int in range(GRID_SUBDIVISIONS):
		for gx: int in range(GRID_SUBDIVISIONS):
			var i00: int = gz * stride + gx
			var i10: int = i00 + 1
			var i01: int = (gz + 1) * stride + gx
			var i11: int = i01 + 1

			var x0: float = -half + float(gx) * step
			var x1: float = x0 + step
			var z0: float = -half + float(gz) * step
			var z1: float = z0 + step

			var v00: Vector3 = Vector3(x0, heights[i00], z0)
			var v10: Vector3 = Vector3(x1, heights[i10], z0)
			var v01: Vector3 = Vector3(x0, heights[i01], z1)
			var v11: Vector3 = Vector3(x1, heights[i11], z1)

			var uv00: Vector2 = Vector2(float(gx) / float(GRID_SUBDIVISIONS), float(gz) / float(GRID_SUBDIVISIONS))
			var uv10: Vector2 = Vector2(float(gx + 1) / float(GRID_SUBDIVISIONS), float(gz) / float(GRID_SUBDIVISIONS))
			var uv01: Vector2 = Vector2(float(gx) / float(GRID_SUBDIVISIONS), float(gz + 1) / float(GRID_SUBDIVISIONS))
			var uv11: Vector2 = Vector2(float(gx + 1) / float(GRID_SUBDIVISIONS), float(gz + 1) / float(GRID_SUBDIVISIONS))

			st.set_normal(normals[i00]); st.set_color(splats[i00]); st.set_uv(uv00); st.add_vertex(v00)
			st.set_normal(normals[i10]); st.set_color(splats[i10]); st.set_uv(uv10); st.add_vertex(v10)
			st.set_normal(normals[i11]); st.set_color(splats[i11]); st.set_uv(uv11); st.add_vertex(v11)

			st.set_normal(normals[i00]); st.set_color(splats[i00]); st.set_uv(uv00); st.add_vertex(v00)
			st.set_normal(normals[i11]); st.set_color(splats[i11]); st.set_uv(uv11); st.add_vertex(v11)
			st.set_normal(normals[i01]); st.set_color(splats[i01]); st.set_uv(uv01); st.add_vertex(v01)

	var terrain_mesh: ArrayMesh = st.commit()

	var body: StaticBody3D = StaticBody3D.new()
	body.name = "TerrainBody"
	body.collision_layer = 1
	body.collision_mask = 0
	_generated_root.add_child(body)

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = terrain_mesh
	mi.material_override = _get_biome_terrain_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mi)

	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = terrain_mesh.create_trimesh_shape()
	body.add_child(col)


func _get_biome_terrain_material() -> Material:
	if _terrain_shader == null:
		return MedievalMaterials.get_material(MedievalMaterials.MatType.MOSS_GROUND)

	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = _terrain_shader
	var palette: Dictionary = _get_biome_shader_palette(current_biome)
	mat.set_shader_parameter("base_col_a", palette["base_a"])
	mat.set_shader_parameter("base_col_b", palette["base_b"])
	mat.set_shader_parameter("road_col_a", palette["road_a"])
	mat.set_shader_parameter("road_col_b", palette["road_b"])
	mat.set_shader_parameter("rock_col", palette["rock"])
	mat.set_shader_parameter("mud_col", palette["mud"])
	mat.set_shader_parameter("slope_rock_strength", float(palette["slope"]))
	mat.set_shader_parameter("cloud_strength", float(palette["cloud"]))
	return mat


func _get_biome_shader_palette(biome_id: int) -> Dictionary:
	match biome_id:
		BiomeId.MARKET_TOWN:
			return {
				"base_a": Color(0.24, 0.35, 0.19), "base_b": Color(0.32, 0.44, 0.24),
				"road_a": Color(0.45, 0.44, 0.42), "road_b": Color(0.58, 0.56, 0.53),
				"rock": Color(0.46, 0.45, 0.43), "mud": Color(0.30, 0.25, 0.19),
				"slope": 0.55, "cloud": 0.12
			}
		BiomeId.RIVER_BRIDGE:
			return {
				"base_a": Color(0.20, 0.36, 0.20), "base_b": Color(0.28, 0.45, 0.25),
				"road_a": Color(0.42, 0.41, 0.39), "road_b": Color(0.54, 0.52, 0.48),
				"rock": Color(0.38, 0.41, 0.44), "mud": Color(0.34, 0.27, 0.19),
				"slope": 0.62, "cloud": 0.14
			}
		BiomeId.MISTY_FOREST:
			return {
				"base_a": Color(0.16, 0.28, 0.17), "base_b": Color(0.23, 0.35, 0.21),
				"road_a": Color(0.31, 0.25, 0.19), "road_b": Color(0.40, 0.33, 0.25),
				"rock": Color(0.33, 0.37, 0.38), "mud": Color(0.22, 0.26, 0.16),
				"slope": 0.68, "cloud": 0.18
			}
		BiomeId.STONE_QUARRY:
			return {
				"base_a": Color(0.29, 0.34, 0.22), "base_b": Color(0.38, 0.42, 0.28),
				"road_a": Color(0.46, 0.45, 0.43), "road_b": Color(0.58, 0.56, 0.52),
				"rock": Color(0.49, 0.50, 0.52), "mud": Color(0.36, 0.34, 0.30),
				"slope": 0.85, "cloud": 0.12
			}
		BiomeId.RUINED_ABBEY:
			return {
				"base_a": Color(0.24, 0.32, 0.22), "base_b": Color(0.33, 0.39, 0.27),
				"road_a": Color(0.44, 0.43, 0.40), "road_b": Color(0.55, 0.53, 0.48),
				"rock": Color(0.43, 0.44, 0.42), "mud": Color(0.24, 0.31, 0.19),
				"slope": 0.65, "cloud": 0.15
			}
		BiomeId.WAR_CAMP:
			return {
				"base_a": Color(0.27, 0.31, 0.18), "base_b": Color(0.36, 0.38, 0.22),
				"road_a": Color(0.34, 0.26, 0.19), "road_b": Color(0.44, 0.35, 0.26),
				"rock": Color(0.34, 0.34, 0.36), "mud": Color(0.23, 0.18, 0.15),
				"slope": 0.65, "cloud": 0.14
			}
		BiomeId.BURNING_FIELDS:
			return {
				"base_a": Color(0.48, 0.41, 0.19), "base_b": Color(0.62, 0.52, 0.22),
				"road_a": Color(0.36, 0.28, 0.20), "road_b": Color(0.45, 0.36, 0.25),
				"rock": Color(0.35, 0.32, 0.30), "mud": Color(0.19, 0.15, 0.13),
				"slope": 0.60, "cloud": 0.16
			}
		BiomeId.CASTLE_BASTION:
			return {
				"base_a": Color(0.21, 0.29, 0.19), "base_b": Color(0.29, 0.37, 0.24),
				"road_a": Color(0.42, 0.43, 0.46), "road_b": Color(0.53, 0.54, 0.57),
				"rock": Color(0.40, 0.42, 0.46), "mud": Color(0.26, 0.23, 0.20),
				"slope": 0.72, "cloud": 0.14
			}
		BiomeId.THRONE_COURT:
			return {
				"base_a": Color(0.18, 0.22, 0.20), "base_b": Color(0.25, 0.29, 0.26),
				"road_a": Color(0.36, 0.37, 0.41), "road_b": Color(0.48, 0.48, 0.52),
				"rock": Color(0.33, 0.34, 0.39), "mud": Color(0.26, 0.16, 0.15),
				"slope": 0.74, "cloud": 0.10
			}
		_:
			return {
				"base_a": Color(0.24, 0.38, 0.19), "base_b": Color(0.34, 0.48, 0.24),
				"road_a": Color(0.40, 0.33, 0.25), "road_b": Color(0.50, 0.42, 0.32),
				"rock": Color(0.38, 0.40, 0.43), "mud": Color(0.29, 0.22, 0.16),
				"slope": 0.65, "cloud": 0.14
			}


func _build_perimeter_fortifications() -> void:
	var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)
	var rune_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.RUNE_GLOW)
	var oak_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var banner_mat: StandardMaterial3D = _get_biome_banner_material()

	# 4 befestigte Steintore an den Strassen-Ausgaengen (N/S/W/O)
	for i: int in range(GATE_POSITIONS.size()):
		var gpos: Vector2 = GATE_POSITIONS[i]
		var is_ns: bool = absf(gpos.y) > absf(gpos.x)
		_build_fortified_gatehouse(gpos, is_ns, stone_mat, oak_mat, banner_mat, rune_mat)

	# 4 massive Eck-Wachtuerme auf den Berg-Bastionen
	for cx: float in [-ARENA_WALL_HALF, ARENA_WALL_HALF]:
		for cz: float in [-ARENA_WALL_HALF, ARENA_WALL_HALF]:
			var gy: float = get_terrain_height(cx, cz)
			_add_perimeter_pillar(Vector3(cx, gy, cz), Vector3(7.5, 11.5, 7.5), stone_mat, rune_mat, true)

	# 12 Runen-Obelisken entlang der 140m-Grenze als sichtbare Arena-Markierung
	for k: int in range(12):
		var angle: float = (float(k) / 12.0) * TAU + 0.26
		var rx: float = clampf(cos(angle) * 143.0, -141.0, 141.0)
		var rz: float = clampf(sin(angle) * 143.0, -141.0, 141.0)
		if absf(rx) < 12.0 or absf(rz) < 12.0:
			continue
		var gy: float = get_terrain_height(rx, rz)
		_add_perimeter_pillar(Vector3(rx, gy, rz), Vector3(2.8, 6.2, 2.8), stone_mat, rune_mat, true)

	# Natuerliche Felsen entlang der aeusseren Haenge (139m..155m)
	var rock_count: int = 56 if current_biome == BiomeId.STONE_QUARRY else 40
	for j: int in range(rock_count):
		var bpos: Vector2 = _sample_outer_border_point(j * 3 + 1, rock_count * 3, 139.0, 155.0)
		if current_biome == BiomeId.RIVER_BRIDGE and absf(bpos.x - _get_river_center_x(bpos.y)) < 12.0:
			continue
		var near_gate: bool = false
		for gate: Vector2 in GATE_POSITIONS:
			if bpos.distance_to(gate) < 14.0:
				near_gate = true
				break
		if near_gate:
			continue
		var rock_holder: Node3D = Node3D.new()
		rock_holder.position = Vector3(bpos.x, get_terrain_height(bpos.x, bpos.y) - 0.2, bpos.y)
		rock_holder.rotation_degrees.y = float((j * 53) % 360)
		_generated_root.add_child(rock_holder)
		var rock_scale: float = 1.65 + float((j * 13) % 9) * 0.18
		VisualBuilder.build_rock_cluster(rock_holder, rock_scale)


func _build_fortified_gatehouse(gate_2d: Vector2, is_ns: bool, stone_mat: StandardMaterial3D, oak_mat: StandardMaterial3D, banner_mat: StandardMaterial3D, rune_mat: StandardMaterial3D) -> void:
	var gy: float = get_terrain_height(gate_2d.x, gate_2d.y)
	var root: Node3D = Node3D.new()
	root.position = Vector3(gate_2d.x, gy, gate_2d.y)
	if not is_ns:
		root.rotation_degrees.y = 90.0
	_generated_root.add_child(root)

	for side_x: float in [-7.2, 7.2]:
		var tower: MeshInstance3D = MeshInstance3D.new()
		var tbox: BoxMesh = BoxMesh.new()
		tbox.size = Vector3(4.2, 9.5, 4.2)
		tower.mesh = tbox
		tower.material_override = stone_mat
		tower.position = Vector3(side_x, 4.4, 0.0)
		root.add_child(tower)

		var cap: MeshInstance3D = MeshInstance3D.new()
		var cbox: BoxMesh = BoxMesh.new()
		cbox.size = Vector3(4.8, 1.2, 4.8)
		cap.mesh = cbox
		cap.material_override = stone_mat
		cap.position = Vector3(side_x, 9.4, 0.0)
		root.add_child(cap)

		var pole: MeshInstance3D = MeshInstance3D.new()
		var cyl: CylinderMesh = CylinderMesh.new()
		cyl.top_radius = 0.10
		cyl.bottom_radius = 0.14
		cyl.height = 3.2
		pole.mesh = cyl
		pole.material_override = oak_mat
		pole.position = Vector3(side_x, 11.2, 0.0)
		root.add_child(pole)

		var flag: MeshInstance3D = MeshInstance3D.new()
		var fbox: BoxMesh = BoxMesh.new()
		fbox.size = Vector3(1.4, 1.0, 0.10)
		flag.mesh = fbox
		flag.material_override = banner_mat
		flag.position = Vector3(side_x + 0.75, 12.1, 0.0)
		root.add_child(flag)

		var inward_z: float = -2.8 if gate_2d.y > 0.0 else 2.8
		if not is_ns:
			inward_z = -2.8 if gate_2d.x > 0.0 else 2.8
		var tnode: Node3D = Node3D.new()
		tnode.position = Vector3(side_x * 0.78, 0.0, inward_z)
		root.add_child(tnode)
		VisualBuilder.build_torch_post(tnode, false)

	var arch: MeshInstance3D = MeshInstance3D.new()
	var abox: BoxMesh = BoxMesh.new()
	abox.size = Vector3(14.0, 2.2, 3.2)
	arch.mesh = abox
	arch.material_override = stone_mat
	arch.position = Vector3(0.0, 7.6, 0.0)
	root.add_child(arch)

	var keystone: MeshInstance3D = MeshInstance3D.new()
	var kbox: BoxMesh = BoxMesh.new()
	kbox.size = Vector3(1.5, 1.5, 1.5)
	keystone.mesh = kbox
	keystone.material_override = rune_mat
	keystone.position = Vector3(0.0, 7.6, 0.0)
	keystone.rotation_degrees = Vector3(45.0, 45.0, 0.0)
	root.add_child(keystone)


func _get_biome_banner_material() -> StandardMaterial3D:
	match current_biome:
		BiomeId.RIVER_BRIDGE, BiomeId.MARKET_TOWN:
			return MedievalMaterials.get_material(MedievalMaterials.MatType.BANNER_BLUE)
		BiomeId.WAR_CAMP, BiomeId.BURNING_FIELDS:
			return MedievalMaterials.get_material(MedievalMaterials.MatType.CRIMSON_CLOTH)
		_:
			return MedievalMaterials.get_material(MedievalMaterials.MatType.BANNER_GOLD)


func _sample_outer_border_point(index: int, total: int, min_outer: float, max_outer: float) -> Vector2:
	var side: int = index % 4
	var per_side: int = maxi(total / 4, 1)
	var slot: int = index / 4
	var t: float = (float(slot) + 0.5) / float(per_side)
	var span_pos: float = lerpf(-max_outer + 3.0, max_outer - 3.0, clampf(t, 0.0, 1.0))
	var jitter: float = sin(float(index) * 2.37) * 2.8
	var depth: float = lerpf(min_outer, max_outer, 0.5 + 0.5 * cos(float(index) * 1.91))
	match side:
		0:
			return Vector2(clampf(span_pos + jitter, -max_outer, max_outer), -depth)
		1:
			return Vector2(clampf(span_pos - jitter, -max_outer, max_outer), depth)
		2:
			return Vector2(-depth, clampf(span_pos + jitter, -max_outer, max_outer))
		_:
			return Vector2(depth, clampf(span_pos - jitter, -max_outer, max_outer))


func _add_perimeter_pillar(base_pos: Vector3, size: Vector3, stone_mat: StandardMaterial3D, rune_mat: StandardMaterial3D, with_gem: bool) -> void:
	var pillar: MeshInstance3D = MeshInstance3D.new()
	var pbox: BoxMesh = BoxMesh.new()
	pbox.size = size
	pillar.mesh = pbox
	pillar.material_override = stone_mat
	pillar.position = Vector3(base_pos.x, base_pos.y + size.y * 0.44, base_pos.z)
	_generated_root.add_child(pillar)

	if with_gem:
		var gem: MeshInstance3D = MeshInstance3D.new()
		var gbox: BoxMesh = BoxMesh.new()
		gbox.size = Vector3(1.4, 1.4, 1.4)
		gem.mesh = gbox
		gem.material_override = rune_mat
		gem.position = Vector3(base_pos.x, base_pos.y + size.y + 0.6, base_pos.z)
		gem.rotation_degrees = Vector3(45.0, 45.0, 0.0)
		_generated_root.add_child(gem)


func _build_biome_landmarks() -> void:
	match current_biome:
		BiomeId.RIVER_BRIDGE:
			_build_river_and_crossings()

		BiomeId.STONE_QUARRY:
			var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)
			for d: Dictionary in _districts:
				var dpos: Vector2 = _dict_vec2(d, "pos", Vector2.ZERO)
				var offset_spots: Array[Vector2] = [dpos + Vector2(14.0, -10.0), dpos + Vector2(-13.0, 12.0)]
				for pos: Vector2 in offset_spots:
					if not _is_clear_corridor(pos, CENTER_CLEAR_RADIUS, 2.4):
						continue
					var rock: Node3D = Node3D.new()
					rock.position = Vector3(pos.x, get_terrain_height(pos.x, pos.y), pos.y)
					_generated_root.add_child(rock)
					VisualBuilder.build_rock_cluster(rock, 1.75)
			for angle_i: int in range(8):
				var ang: float = (float(angle_i) / 8.0) * TAU + 0.2
				var mpos: Vector2 = Vector2(cos(ang) * 56.0, sin(ang) * 56.0)
				if _is_clear_corridor(mpos, CENTER_CLEAR_RADIUS, 1.6):
					var monolith: MeshInstance3D = MeshInstance3D.new()
					var mbox: BoxMesh = BoxMesh.new()
					mbox.size = Vector3(2.2, 4.6, 2.2)
					monolith.mesh = mbox
					monolith.material_override = stone_mat
					monolith.position = Vector3(mpos.x, get_terrain_height(mpos.x, mpos.y) + 2.0, mpos.y)
					monolith.rotation_degrees.y = float(angle_i * 37)
					_generated_root.add_child(monolith)

		BiomeId.RUINED_ABBEY:
			var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)
			for d: Dictionary in _districts:
				var dpos: Vector2 = _dict_vec2(d, "pos", Vector2.ZERO)
				for col_idx: int in range(4):
					var ang: float = (float(col_idx) / 4.0) * TAU + 0.5
					var cpos: Vector2 = dpos + Vector2(cos(ang) * 11.5, sin(ang) * 11.5)
					if not _is_clear_corridor(cpos, CENTER_CLEAR_RADIUS, 1.2):
						continue
					var gy: float = get_terrain_height(cpos.x, cpos.y)
					var col_mesh: MeshInstance3D = MeshInstance3D.new()
					var cyl: CylinderMesh = CylinderMesh.new()
					cyl.top_radius = 0.62
					cyl.bottom_radius = 0.74
					cyl.height = 3.2 + float((col_idx * 11) % 3) * 0.9
					col_mesh.mesh = cyl
					col_mesh.material_override = stone_mat
					col_mesh.position = Vector3(cpos.x, gy + cyl.height * 0.5, cpos.y)
					_generated_root.add_child(col_mesh)

		BiomeId.BURNING_FIELDS:
			var wheat_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.GOLDEN_WHEAT)
			for d: Dictionary in _districts:
				var dpos: Vector2 = _dict_vec2(d, "pos", Vector2.ZERO)
				for p_idx: int in range(3):
					var ang: float = float(p_idx) * 2.1 + 0.4
					var fpos: Vector2 = dpos + Vector2(cos(ang) * 18.0, sin(ang) * 18.0)
					if not _is_clear_corridor(fpos, CENTER_CLEAR_RADIUS, 4.5):
						continue
					var patch: MeshInstance3D = MeshInstance3D.new()
					var pbox: BoxMesh = BoxMesh.new()
					pbox.size = Vector3(9.5, 0.72, 9.5)
					patch.mesh = pbox
					patch.material_override = wheat_mat
					patch.position = Vector3(fpos.x, get_terrain_height(fpos.x, fpos.y) + 0.2, fpos.y)
					patch.rotation_degrees.y = float(p_idx * 25)
					_generated_root.add_child(patch)

		BiomeId.CASTLE_BASTION, BiomeId.THRONE_COURT:
			var banner_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.BANNER_GOLD)
			var oak_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
			for d: Dictionary in _districts:
				var dpos: Vector2 = _dict_vec2(d, "pos", Vector2.ZERO)
				for side: float in [-1.0, 1.0]:
					var bpos: Vector2 = dpos + Vector2(side * 10.5, -6.0)
					if not _is_clear_corridor(bpos, CENTER_CLEAR_RADIUS, 0.8):
						continue
					var gy: float = get_terrain_height(bpos.x, bpos.y)
					var pole: MeshInstance3D = MeshInstance3D.new()
					var cyl: CylinderMesh = CylinderMesh.new()
					cyl.top_radius = 0.11
					cyl.bottom_radius = 0.14
					cyl.height = 4.4
					pole.mesh = cyl
					pole.material_override = oak_mat
					pole.position = Vector3(bpos.x, gy + 2.2, bpos.y)
					_generated_root.add_child(pole)

					var flag: MeshInstance3D = MeshInstance3D.new()
					var fbox: BoxMesh = BoxMesh.new()
					fbox.size = Vector3(1.15, 0.8, 0.09)
					flag.mesh = fbox
					flag.material_override = banner_mat
					flag.position = Vector3(bpos.x + 0.58, gy + 3.9, bpos.y)
					_generated_root.add_child(flag)

	# Flackernde Fackeln am Spawn-Hof und an der Boss-Bastion
	var torch_spots: Array[Vector2] = [
		Vector2(-9.0, -9.0), Vector2(9.0, -9.0),
		Vector2(-9.0, 9.0), Vector2(9.0, 9.0)
	]
	for b_ang: int in range(4):
		var ang: float = (float(b_ang) / 4.0) * TAU + 0.785
		torch_spots.append(_boss_bastion_2d + Vector2(cos(ang) * 14.5, sin(ang) * 14.5))
	for spot: Vector2 in torch_spots:
		var tnode: Node3D = Node3D.new()
		tnode.position = Vector3(spot.x, get_terrain_height(spot.x, spot.y), spot.y)
		_generated_root.add_child(tnode)
		VisualBuilder.build_torch_post(tnode, true)


func _build_river_and_crossings() -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var z_segs: int = 96
	var x_segs: int = 4
	var half_river_mesh_w: float = 13.5
	var z_min: float = -159.0
	var z_max: float = 159.0

	for iz: int in range(z_segs):
		var tz0: float = float(iz) / float(z_segs)
		var tz1: float = float(iz + 1) / float(z_segs)
		var z0: float = lerpf(z_min, z_max, tz0)
		var z1: float = lerpf(z_min, z_max, tz1)
		var rx0: float = _get_river_center_x(z0)
		var rx1: float = _get_river_center_x(z1)
		for ix: int in range(x_segs):
			var tx0: float = float(ix) / float(x_segs)
			var tx1: float = float(ix + 1) / float(x_segs)
			var x00: float = rx0 + lerpf(-half_river_mesh_w, half_river_mesh_w, tx0)
			var x10: float = rx0 + lerpf(-half_river_mesh_w, half_river_mesh_w, tx1)
			var x01: float = rx1 + lerpf(-half_river_mesh_w, half_river_mesh_w, tx0)
			var x11: float = rx1 + lerpf(-half_river_mesh_w, half_river_mesh_w, tx1)

			var v00: Vector3 = Vector3(x00, RIVER_WATER_Y, z0)
			var v10: Vector3 = Vector3(x10, RIVER_WATER_Y, z0)
			var v01: Vector3 = Vector3(x01, RIVER_WATER_Y, z1)
			var v11: Vector3 = Vector3(x11, RIVER_WATER_Y, z1)

			st.set_normal(Vector3.UP); st.set_uv(Vector2(tx0, tz0 * 12.0)); st.add_vertex(v00)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(tx1, tz0 * 12.0)); st.add_vertex(v10)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(tx1, tz1 * 12.0)); st.add_vertex(v11)

			st.set_normal(Vector3.UP); st.set_uv(Vector2(tx0, tz0 * 12.0)); st.add_vertex(v00)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(tx1, tz1 * 12.0)); st.add_vertex(v11)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(tx0, tz1 * 12.0)); st.add_vertex(v01)

	var river_mesh: ArrayMesh = st.commit()
	var river_mi: MeshInstance3D = MeshInstance3D.new()
	river_mi.name = "RiverWaterMesh"
	river_mi.mesh = river_mesh
	river_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _water_shader != null:
		var water_mat: ShaderMaterial = ShaderMaterial.new()
		water_mat.shader = _water_shader
		river_mi.material_override = water_mat
	else:
		river_mi.material_override = MedievalMaterials.get_material(MedievalMaterials.MatType.WATER_STREAM)
	_generated_root.add_child(river_mi)

	# 3 breite Steinbruecken
	var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.COBBLESTONE)
	var trim_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)
	for bz: float in RIVER_BRIDGE_Z:
		var rx: float = _get_river_center_x(bz)
		var bridge_root: Node3D = Node3D.new()
		bridge_root.position = Vector3(rx, 0.0, bz)
		_generated_root.add_child(bridge_root)

		var deck: MeshInstance3D = MeshInstance3D.new()
		var dbox: BoxMesh = BoxMesh.new()
		dbox.size = Vector3(17.5, 0.36, 9.6)
		deck.mesh = dbox
		deck.material_override = stone_mat
		deck.position = Vector3(0.0, 0.40, 0.0)
		bridge_root.add_child(deck)

		for pier_x: float in [-5.8, 5.8]:
			var pier: MeshInstance3D = MeshInstance3D.new()
			var pbox: BoxMesh = BoxMesh.new()
			pbox.size = Vector3(2.4, 2.1, 9.8)
			pier.mesh = pbox
			pier.material_override = trim_mat
			pier.position = Vector3(pier_x, -0.75, 0.0)
			bridge_root.add_child(pier)

		for rail_z: float in [-4.95, 4.95]:
			var curb: MeshInstance3D = MeshInstance3D.new()
			var cbox: BoxMesh = BoxMesh.new()
			cbox.size = Vector3(18.0, 0.48, 0.55)
			curb.mesh = cbox
			curb.material_override = trim_mat
			curb.position = Vector3(0.0, 0.72, rail_z)
			bridge_root.add_child(curb)

			for post_x: float in [-8.4, 0.0, 8.4]:
				var bollard: MeshInstance3D = MeshInstance3D.new()
				var bbox: BoxMesh = BoxMesh.new()
				bbox.size = Vector3(0.75, 0.95, 0.75)
				bollard.mesh = bbox
				bollard.material_override = trim_mat
				bollard.position = Vector3(post_x, 1.15, rail_z)
				bridge_root.add_child(bollard)
				if absf(post_x) > 1.0:
					var tnode: Node3D = Node3D.new()
					tnode.position = Vector3(post_x, 1.55, rail_z)
					bridge_root.add_child(tnode)
					VisualBuilder.build_torch_post(tnode, false)

	# 2 flache Kies-Furten mit Ufer-Markierungssteinen
	for fz: float in RIVER_FORD_Z:
		var rx_f: float = _get_river_center_x(fz)
		for side: float in [-11.5, 11.5]:
			var rock_marker: Node3D = Node3D.new()
			rock_marker.position = Vector3(rx_f + side, get_terrain_height(rx_f + side, fz), fz + 4.8)
			_generated_root.add_child(rock_marker)
			VisualBuilder.build_rock_cluster(rock_marker, 1.1)
			var lantern: Node3D = Node3D.new()
			lantern.position = Vector3(rx_f + side, get_terrain_height(rx_f + side, fz - 4.8), fz - 4.8)
			_generated_root.add_child(lantern)
			VisualBuilder.build_torch_post(lantern, false)


func _spawn_village_structures(density: float, camps_container: Node3D) -> void:
	if _camp_scene == null or camps_container == null:
		return
	for child: Node in camps_container.get_children():
		child.queue_free()

	_placed_structures_2d.clear()
	var candidates: Array[Dictionary] = _build_district_structure_candidates()
	var valid_specs: Array[Dictionary] = []

	for spec: Dictionary in candidates:
		var pos2: Vector2 = _dict_vec2(spec, "pos", Vector2.ZERO)
		if not _is_clear_corridor(pos2, CENTER_CLEAR_RADIUS, 2.3):
			continue
		if pos2.distance_to(_boss_bastion_2d) < 15.0:
			continue
		var too_close: bool = false
		for existing: Dictionary in valid_specs:
			var epos: Vector2 = _dict_vec2(existing, "pos", Vector2.ZERO)
			if pos2.distance_to(epos) < 6.5:
				too_close = true
				break
		if too_close:
			continue
		valid_specs.append(spec)

	if valid_specs.is_empty():
		return

	var base_target: int = clampi(int(round(30.0 * clampf(density, 0.75, 1.3))), 24, 38)
	var target_count: int = mini(base_target, valid_specs.size())
	for i: int in range(target_count):
		var spec: Dictionary = valid_specs[i]
		var inst: Node = _camp_scene.instantiate()
		if not is_instance_valid(inst):
			continue
		var camp: DestructibleCamp = inst as DestructibleCamp
		if camp == null:
			inst.queue_free()
			continue
		var pos2: Vector2 = _dict_vec2(spec, "pos", Vector2.ZERO)
		var stype: int = int(spec.get("type", 0))
		var yaw: float = float(spec.get("yaw", 0.0))
		camps_container.add_child(camp)
		var spawn_vec: Vector3 = Vector3(pos2.x, get_terrain_height(pos2.x, pos2.y), pos2.y)
		if camp.is_inside_tree():
			camp.global_position = spawn_vec
		else:
			camp.position = spawn_vec
		camp.rotation_degrees.y = yaw
		camp.configure_structure(stype as DestructibleCamp.StructureType)
		_placed_structures_2d.append(pos2)


func _build_district_structure_candidates() -> Array[Dictionary]:
	_ensure_biome_layout()
	var list: Array[Dictionary] = []
	for d_idx: int in range(_districts.size()):
		var d: Dictionary = _districts[d_idx]
		var center: Vector2 = _dict_vec2(d, "pos", Vector2.ZERO)
		var is_boss: bool = bool(d.get("is_boss", false))
		var styles_var: Variant = d.get("styles", [])
		var styles: Array = styles_var if typeof(styles_var) == TYPE_ARRAY else []
		if styles.is_empty():
			styles = [DestructibleCamp.StructureType.HALF_TIMBER_HOUSE, DestructibleCamp.StructureType.BARRICADE]
		var ring_count: int = 8 if is_boss else 10
		var base_r: float = 20.0 if is_boss else 12.8
		for k: int in range(ring_count):
			var ang: float = (float(k) / float(ring_count)) * TAU + float(d_idx) * 0.45
			var tier: int = k % 3
			var rad: float = base_r + float(tier) * 5.2
			var pos2: Vector2 = center + Vector2(cos(ang) * rad, sin(ang) * rad)
			var stype: int = int(styles[k % styles.size()])
			var yaw_deg: float = rad_to_deg(atan2(center.x - pos2.x, center.y - pos2.y))
			list.append({
				"pos": pos2,
				"type": stype,
				"yaw": yaw_deg
			})
	return list


func _ensure_biome_layout() -> void:
	if _layout_biome == current_biome and not _districts.is_empty():
		return
	_layout_biome = current_biome
	_districts.clear()
	_road_polylines.clear()
	_road_widths.clear()
	_road_aabbs.clear()
	_river_polyline = PackedVector2Array()
	_poi_specs.clear()
	_poi_positions_2d.clear()
	_garrison_anchors.clear()
	_hazard_specs.clear()

	var blueprint: Dictionary = _get_biome_blueprint(current_biome)
	var raw_districts: Array = blueprint["districts"]
	for raw_d: Dictionary in raw_districts:
		var dpos: Vector2 = _dict_vec2(raw_d, "pos", Vector2.ZERO)
		var base_y: float = _compute_raw_hill_height(dpos.x, dpos.y)
		if current_biome == BiomeId.RIVER_BRIDGE:
			base_y = maxf(base_y, 0.45)
		elif current_biome == BiomeId.CASTLE_BASTION or current_biome == BiomeId.THRONE_COURT or current_biome == BiomeId.MARKET_TOWN:
			base_y *= 0.45
		var is_boss: bool = bool(raw_d.get("is_boss", false))
		if is_boss:
			_boss_bastion_2d = dpos
		var entry: Dictionary = raw_d.duplicate(true)
		entry["base_y"] = base_y
		_districts.append(entry)

	_build_roads_for_blueprint()
	if current_biome == BiomeId.RIVER_BRIDGE:
		for rz_i: int in range(65):
			var z: float = lerpf(-156.0, 156.0, float(rz_i) / 64.0)
			_river_polyline.append(Vector2(_get_river_center_x(z), z))

	_build_poi_and_garrison_data(blueprint)


func _build_roads_for_blueprint() -> void:
	if current_biome == BiomeId.RIVER_BRIDGE:
		# Ost-West-Hauptstrasse ueber Zentralbruecke z=0
		var ew_main: PackedVector2Array = _join_curved_path(
			[Vector2(-141.0, 0.0), Vector2(-68.0, 6.0), Vector2(0.0, 0.0), Vector2(_get_river_center_x(0.0), 0.0), Vector2(68.0, -5.0), Vector2(141.0, 0.0)],
			[-8.0, 6.0, 0.0, 7.0, -6.0],
			10
		)
		_add_road_polyline(ew_main, 4.6)

		# Nord-Brueckenstrasse ueber z=-84
		var b_n_x: float = _get_river_center_x(-84.0)
		var north_cross: PackedVector2Array = _join_curved_path(
			[Vector2(-82.0, -62.0), Vector2(-36.0, -80.0), Vector2(b_n_x, -84.0), Vector2(44.0, -52.0), _boss_bastion_2d],
			[6.0, 0.0, -6.0, 5.0],
			10
		)
		_add_road_polyline(north_cross, 4.1)

		# Sued-Brueckenstrasse ueber z=+84
		var b_s_x: float = _get_river_center_x(84.0)
		var south_cross: PackedVector2Array = _join_curved_path(
			[Vector2(-78.0, 66.0), Vector2(-34.0, 82.0), Vector2(b_s_x, 84.0), Vector2(50.0, 28.0)],
			[-6.0, 0.0, 7.0],
			10
		)
		_add_road_polyline(south_cross, 4.0)

		# Westufer-Verbindung & Ostufer-Verbindung zum Nord-/Sued-Tor
		var west_bank: PackedVector2Array = _join_curved_path(
			[Vector2(-52.0, -26.0), Vector2(-64.0, 14.0), Vector2(-48.0, 56.0)],
			[-6.0, 6.0],
			10
		)
		_add_road_polyline(west_bank, 3.8)
		var east_ns: PackedVector2Array = _join_curved_path(
			[Vector2(0.0, -141.0), Vector2(44.0, -52.0), Vector2(50.0, 28.0), Vector2(0.0, 141.0)],
			[10.0, 8.0, -10.0],
			12
		)
		_add_road_polyline(east_ns, 4.2)
		return

	# Alle anderen 9 Biome: 2 kurvige Hauptachsen (W->O, N->S), 1 organischer Distrikt-Ring & 1 Boss-Abzweigung
	var d0: Vector2 = _dict_vec2(_districts[0], "pos", Vector2(-44.0, -32.0))
	var d1: Vector2 = _dict_vec2(_districts[1], "pos", Vector2(46.0, -34.0))
	var d2: Vector2 = _dict_vec2(_districts[2], "pos", Vector2(-46.0, 48.0))
	var d3: Vector2 = _dict_vec2(_districts[3], "pos", Vector2(48.0, 46.0))
	var d4: Vector2 = _dict_vec2(_districts[4], "pos", Vector2(0.0, -72.0))

	var ew_pts: PackedVector2Array = _join_curved_path(
		[Vector2(-141.0, 0.0), Vector2(-72.0, d0.y * 0.35), Vector2(0.0, 0.0), Vector2(72.0, d3.y * 0.35), Vector2(141.0, 0.0)],
		[-9.0, 7.0, -7.0, 9.0],
		12
	)
	_add_road_polyline(ew_pts, 4.6)

	var ns_pts: PackedVector2Array = _join_curved_path(
		[Vector2(0.0, -141.0), Vector2(d4.x * 0.45, -72.0), Vector2(0.0, 0.0), Vector2(d2.x * 0.35, 72.0), Vector2(0.0, 141.0)],
		[8.0, -7.0, 7.0, -8.0],
		12
	)
	_add_road_polyline(ns_pts, 4.6)

	var ring_waypoints: Array[Vector2] = [d0, d4, d1, d3, d2, d0]
	var ring_bends: Array[float] = [8.0, -7.0, 9.0, -8.0, 8.0]
	var ring_pts: PackedVector2Array = _join_curved_path(ring_waypoints, ring_bends, 10)
	_add_road_polyline(ring_pts, 3.8)

	# Direkter geschwungener Belagerungsweg vom naechsten Distrikt zur Boss-Bastion
	var closest_d: Vector2 = d1
	var best_dist: float = 9999.0
	for idx: int in range(_districts.size() - 1):
		var cand: Vector2 = _dict_vec2(_districts[idx], "pos", Vector2.ZERO)
		var cd: float = cand.distance_to(_boss_bastion_2d)
		if cd < best_dist:
			best_dist = cd
			closest_d = cand
	var boss_spur: PackedVector2Array = _join_curved_path(
		[Vector2(0.0, 0.0), closest_d, _boss_bastion_2d],
		[9.0, -8.0],
		10
	)
	_add_road_polyline(boss_spur, 4.2)


func _join_curved_path(waypoints: Array[Vector2], bends: Array[float], samples_per_seg: int) -> PackedVector2Array:
	var result: PackedVector2Array = PackedVector2Array()
	if waypoints.size() < 2:
		return result
	for seg: int in range(waypoints.size() - 1):
		var a: Vector2 = waypoints[seg]
		var b: Vector2 = waypoints[seg + 1]
		var bend: float = bends[seg] if seg < bends.size() else 0.0
		var dir: Vector2 = b - a
		var perp: Vector2 = Vector2(-dir.y, dir.x).normalized() if dir.length_squared() > 0.001 else Vector2.ZERO
		var ctrl: Vector2 = (a + b) * 0.5 + perp * bend
		var start_step: int = 0 if seg == 0 else 1
		for k: int in range(start_step, samples_per_seg + 1):
			var t: float = float(k) / float(samples_per_seg)
			var omt: float = 1.0 - t
			var pt: Vector2 = omt * omt * a + 2.0 * omt * t * ctrl + t * t * b
			result.append(pt)
	return result


func _add_road_polyline(pts: PackedVector2Array, half_width: float) -> void:
	if pts.size() < 2:
		return
	_road_polylines.append(pts)
	_road_widths.append(half_width)
	var min_p: Vector2 = pts[0]
	var max_p: Vector2 = pts[0]
	for p: Vector2 in pts:
		min_p.x = minf(min_p.x, p.x)
		min_p.y = minf(min_p.y, p.y)
		max_p.x = maxf(max_p.x, p.x)
		max_p.y = maxf(max_p.y, p.y)
	var pad: float = half_width + 6.0
	_road_aabbs.append(Rect2(min_p - Vector2(pad, pad), (max_p - min_p) + Vector2(pad * 2.0, pad * 2.0)))


func _build_poi_and_garrison_data(blueprint: Dictionary) -> void:
	# 6 Garnison-Anker (5 Bezirke + Boss-Bastion-Vorposten)
	for d_idx: int in range(_districts.size()):
		var d: Dictionary = _districts[d_idx]
		var dpos: Vector2 = _dict_vec2(d, "pos", Vector2.ZERO)
		var gy: float = get_terrain_height(dpos.x, dpos.y)
		_garrison_anchors.append(Vector3(dpos.x, gy, dpos.y))

	# 8 abwechslungsreiche POIs (inkl. Shrine, Forge Altar, Siege Depot, Moving Convoy, 3 Strongholds, Treasure Cart)
	var d0: Vector2 = _dict_vec2(_districts[0], "pos", Vector2(-44.0, -32.0))
	var d1: Vector2 = _dict_vec2(_districts[1], "pos", Vector2(46.0, -34.0))
	var d2: Vector2 = _dict_vec2(_districts[2], "pos", Vector2(-46.0, 48.0))
	var d3: Vector2 = _dict_vec2(_districts[3], "pos", Vector2(48.0, 46.0))
	var d4: Vector2 = _dict_vec2(_districts[4], "pos", Vector2(0.0, -72.0))

	var titles: Dictionary = blueprint["poi_titles"]
	_append_static_poi(PoiType.SIEGE_DEPOT, str(titles["depot"]), _nudge_poi_clear(d0 + Vector2(-14.0, 12.0)))
	_append_static_poi(PoiType.RUNE_SHRINE, str(titles["shrine"]), _nudge_poi_clear(d1 + Vector2(12.0, -14.0)))
	_append_static_poi(PoiType.FORGE_ALTAR, str(titles["forge"]), _nudge_poi_clear(d2 + Vector2(-12.0, 14.0)))
	_append_static_poi(PoiType.STRONGHOLD, str(titles["strong_a"]), _nudge_poi_clear(d4 + Vector2(-16.0, -12.0)))
	_append_static_poi(PoiType.STRONGHOLD, str(titles["strong_b"]), _nudge_poi_clear(d3 + Vector2(16.0, 12.0)))
	_append_static_poi(PoiType.STRONGHOLD, str(titles["strong_c"]), _nudge_poi_clear(_boss_bastion_2d * 0.72))
	_append_static_poi(PoiType.TREASURE_CART, str(titles["cart"]), _nudge_poi_clear(Vector2(-d3.x * 0.65, d4.y * 0.55)))

	# Beweglicher Nachschub-Konvoi entlang des Strassennetzes
	var convoy_waypoints: Array[Vector3] = []
	var road_src: PackedVector2Array = _road_polylines[2] if _road_polylines.size() > 2 else _road_polylines[0]
	var step_idx: int = maxi(road_src.size() / 10, 1)
	for i: int in range(0, road_src.size(), step_idx):
		var rp: Vector2 = road_src[i]
		convoy_waypoints.append(Vector3(rp.x, get_terrain_height(rp.x, rp.y), rp.y))
	if convoy_waypoints.size() >= 2:
		var start_wp: Vector3 = convoy_waypoints[0]
		_poi_specs.append({
			"poi_type": PoiType.SUPPLY_CONVOY as int,
			"title": str(titles["convoy"]),
			"pos": start_wp,
			"waypoints": convoy_waypoints
		})

	# 9 interaktive Fallen (3 Pulverfaesser, 3 Rollbaum-Stapel, 3 Tor-Barrikaden)
	var hazard_anchors: Array[Vector2] = [
		d0 + Vector2(10.0, -8.0), d1 + Vector2(-11.0, 9.0), d3 + Vector2(-12.0, -10.0),
		d2 + Vector2(12.0, -10.0), d4 + Vector2(14.0, 8.0), Vector2(0.0, -24.0),
		Vector2(-26.0, 4.0), Vector2(28.0, -6.0), _boss_bastion_2d * 0.52
	]
	for h_i: int in range(hazard_anchors.size()):
		var hpos2: Vector2 = _nudge_poi_clear(hazard_anchors[h_i])
		var hpos3: Vector3 = Vector3(hpos2.x, get_terrain_height(hpos2.x, hpos2.y), hpos2.y)
		_hazard_specs.append({
			"hazard_type": h_i % 3,
			"pos": hpos3
		})


func _build_biome_sightline_landmarks() -> void:
	if _generated_root == null:
		return
	var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)
	var oak_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var gold_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.BURNISHED_GOLD)
	var fire_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FIRE_GLOW)
	var iron_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FORGED_IRON)
	var banner_shader: Shader = load("res://shaders/banner_wave.gdshader") as Shader

	# 8 hohe Banner-Pfeiler entlang der Hauptachsen fuer weite Tiefenorientierung
	var banner_spots: Array[Vector2] = [
		Vector2(-32.0, -14.0), Vector2(32.0, 14.0),
		Vector2(-14.0, -34.0), Vector2(14.0, 34.0),
		Vector2(-68.0, 18.0), Vector2(68.0, -18.0),
		Vector2(-24.0, 76.0), Vector2(24.0, -76.0)
	]
	for b_idx: int in range(banner_spots.size()):
		var bpos: Vector2 = _nudge_poi_clear(banner_spots[b_idx])
		var gy: float = get_terrain_height(bpos.x, bpos.y)
		var pole: MeshInstance3D = MeshInstance3D.new()
		var pm: CylinderMesh = CylinderMesh.new()
		pm.top_radius = 0.08
		pm.bottom_radius = 0.12
		pm.height = 6.2
		pm.radial_segments = 6
		pole.mesh = pm
		pole.material_override = oak_mat
		pole.position = Vector3(bpos.x, gy + 3.1, bpos.y)
		_generated_root.add_child(pole)

		var flag: MeshInstance3D = MeshInstance3D.new()
		var fm: PlaneMesh = PlaneMesh.new()
		fm.size = Vector2(1.4, 2.2)
		fm.subdivide_width = 4
		fm.subdivide_depth = 4
		flag.mesh = fm
		if banner_shader != null:
			var smat: ShaderMaterial = ShaderMaterial.new()
			smat.shader = banner_shader
			var is_royal: bool = (current_biome == BiomeId.THRONE_COURT or current_biome == BiomeId.CASTLE_BASTION)
			smat.set_shader_parameter("cloth_color", Vector3(0.16, 0.28, 0.62) if is_royal else Vector3(0.72, 0.16, 0.14))
			smat.set_shader_parameter("trim_color", Vector3(0.92, 0.74, 0.24))
			smat.set_shader_parameter("wave_speed", 2.8)
			smat.set_shader_parameter("wave_amp", 0.14)
			flag.material_override = smat
		else:
			flag.material_override = MedievalMaterials.get_material(MedievalMaterials.MatType.CRIMSON_CLOTH)
		flag.position = Vector3(bpos.x + 0.85, gy + 5.1, bpos.y)
		flag.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		_generated_root.add_child(flag)

	# Ein dominantes Weitsicht-Wahrzeichen pro Biom
	var hero_pos2: Vector2 = _nudge_poi_clear(_boss_bastion_2d * 0.82 + Vector2(-18.0, 14.0))
	var hgy: float = get_terrain_height(hero_pos2.x, hero_pos2.y)
	var landmark: Node3D = Node3D.new()
	landmark.name = "BiomeHeroLandmark"
	landmark.position = Vector3(hero_pos2.x, hgy, hero_pos2.y)
	_generated_root.add_child(landmark)

	var base_tower: MeshInstance3D = MeshInstance3D.new()
	var tmesh: CylinderMesh = CylinderMesh.new()
	tmesh.top_radius = 1.8
	tmesh.bottom_radius = 2.7
	tmesh.height = 14.5
	tmesh.radial_segments = 8
	base_tower.mesh = tmesh
	base_tower.material_override = oak_mat if current_biome == BiomeId.WAR_CAMP or current_biome == BiomeId.MILL_VILLAGE else stone_mat
	base_tower.position = Vector3(0.0, 7.25, 0.0)
	landmark.add_child(base_tower)

	var crown: MeshInstance3D = MeshInstance3D.new()
	var cmesh: CylinderMesh = CylinderMesh.new()
	cmesh.top_radius = 0.2
	cmesh.bottom_radius = 2.4
	cmesh.height = 4.5
	cmesh.radial_segments = 8
	crown.mesh = cmesh
	crown.material_override = gold_mat if current_biome == BiomeId.THRONE_COURT else (fire_mat if current_biome == BiomeId.BURNING_FIELDS else iron_mat)
	crown.position = Vector3(0.0, 16.5, 0.0)
	landmark.add_child(crown)

	var beacon: MeshInstance3D = MeshInstance3D.new()
	var bmesh: SphereMesh = SphereMesh.new()
	bmesh.radius = 0.95
	beacon.mesh = bmesh
	beacon.material_override = fire_mat if (current_biome == BiomeId.BURNING_FIELDS or current_biome == BiomeId.WAR_CAMP) else MedievalMaterials.get_material(MedievalMaterials.MatType.RUNE_GLOW)
	beacon.position = Vector3(0.0, 19.3, 0.0)
	landmark.add_child(beacon)


func _nudge_poi_clear(candidate: Vector2) -> Vector2:
	var clamped: Vector2 = Vector2(
		clampf(candidate.x, -WORLD_PLAYABLE_HALF + 10.0, WORLD_PLAYABLE_HALF - 10.0),
		clampf(candidate.y, -WORLD_PLAYABLE_HALF + 10.0, WORLD_PLAYABLE_HALF - 10.0)
	)
	if current_biome == BiomeId.RIVER_BRIDGE:
		var rx: float = _get_river_center_x(clamped.y)
		if absf(clamped.x - rx) < RIVER_HALF_WIDTH + 6.0:
			clamped.x = rx + (RIVER_HALF_WIDTH + 8.0 if clamped.x >= rx else -(RIVER_HALF_WIDTH + 8.0))
	if clamped.length() < CENTER_CLEAR_RADIUS + 4.0:
		clamped = clamped.normalized() * (CENTER_CLEAR_RADIUS + 6.0)
	return clamped


func _append_static_poi(poi_type: int, title: String, pos2: Vector2) -> void:
	var pos3: Vector3 = Vector3(pos2.x, get_terrain_height(pos2.x, pos2.y), pos2.y)
	_poi_positions_2d.append(pos2)
	_poi_specs.append({
		"poi_type": poi_type,
		"title": title,
		"pos": pos3
	})


func _get_biome_blueprint(biome_id: int) -> Dictionary:
	var s_house: int = DestructibleCamp.StructureType.HALF_TIMBER_HOUSE
	var s_barn: int = DestructibleCamp.StructureType.BARN
	var s_mill: int = DestructibleCamp.StructureType.WINDMILL
	var s_stall: int = DestructibleCamp.StructureType.MARKET_STALL
	var s_fence: int = DestructibleCamp.StructureType.WOOD_FENCE
	var s_tower: int = DestructibleCamp.StructureType.WATCHTOWER
	var s_barricade: int = DestructibleCamp.StructureType.BARRICADE
	var s_cart: int = DestructibleCamp.StructureType.CART
	var s_well: int = DestructibleCamp.StructureType.STONE_WELL
	var s_tent: int = DestructibleCamp.StructureType.TENT_CAMP

	match biome_id:
		BiomeId.MARKET_TOWN:
			return {
				"districts": [
					{"name": "Handwerkerviertel", "pos": Vector2(-46.0, -24.0), "radius": 18.0, "is_boss": false, "styles": [s_house, s_stall, s_cart, s_well]},
					{"name": "Grosser Markt", "pos": Vector2(42.0, -26.0), "radius": 20.0, "is_boss": false, "styles": [s_stall, s_house, s_well, s_cart]},
					{"name": "Rathaus-Viertel", "pos": Vector2(-36.0, 50.0), "radius": 18.0, "is_boss": false, "styles": [s_house, s_well, s_tower, s_stall]},
					{"name": "Suedtor-Gasse", "pos": Vector2(46.0, 48.0), "radius": 18.0, "is_boss": false, "styles": [s_stall, s_house, s_barricade, s_cart]},
					{"name": "Nord-Speicher", "pos": Vector2(8.0, -70.0), "radius": 17.0, "is_boss": false, "styles": [s_barn, s_cart, s_house, s_fence]},
					{"name": "Boss-Bastion: Gildenhof", "pos": Vector2(-68.0, -62.0), "radius": 21.0, "is_boss": true, "styles": [s_tower, s_barricade, s_house, s_well]}
				],
				"poi_titles": {
					"depot": "Zeughaus der Stadtwache", "shrine": "Markt-Runenschrein",
					"forge": "Gildenschmiede", "convoy": "Kaufmanns-Konvoi",
					"strong_a": "Nordtor-Bastion", "strong_b": "Zunft-Wehrhof",
					"strong_c": "Innere Gildenschanze", "cart": "Zollwagen am Markt"
				}
			}
		BiomeId.RIVER_BRIDGE:
			return {
				"districts": [
					{"name": "Westufer-Wacht", "pos": Vector2(-52.0, -26.0), "radius": 18.0, "is_boss": false, "styles": [s_tower, s_house, s_barricade, s_tent]},
					{"name": "Brueckenkopf Nord", "pos": Vector2(44.0, -52.0), "radius": 18.0, "is_boss": false, "styles": [s_tower, s_barricade, s_cart, s_tent]},
					{"name": "Flussmuendung", "pos": Vector2(-48.0, 56.0), "radius": 18.0, "is_boss": false, "styles": [s_house, s_barn, s_fence, s_cart]},
					{"name": "Zollhaus-Ost", "pos": Vector2(50.0, 28.0), "radius": 18.0, "is_boss": false, "styles": [s_house, s_stall, s_well, s_tower]},
					{"name": "Furt-Lager", "pos": Vector2(-64.0, 14.0), "radius": 17.0, "is_boss": false, "styles": [s_tent, s_cart, s_barricade, s_fence]},
					{"name": "Boss-Bastion: Brueckenfestung", "pos": Vector2(76.0, -48.0), "radius": 21.0, "is_boss": true, "styles": [s_tower, s_barricade, s_tent, s_well]}
				],
				"poi_titles": {
					"depot": "Flusswacht-Depot", "shrine": "Ufer-Runenschrein",
					"forge": "Furt-Feldschmiede", "convoy": "Brueckenzoll-Tross",
					"strong_a": "Nordbruecken-Schanze", "strong_b": "Zollhaus-Bollwerk",
					"strong_c": "Felskopf am Graubach", "cart": "Gestrandeter Frachtkarren"
				}
			}
		BiomeId.MISTY_FOREST:
			return {
				"districts": [
					{"name": "Holzfaellerlager", "pos": Vector2(-48.0, -28.0), "radius": 18.0, "is_boss": false, "styles": [s_tent, s_barn, s_fence, s_cart]},
					{"name": "Koehler-Lichtung", "pos": Vector2(44.0, -36.0), "radius": 18.0, "is_boss": false, "styles": [s_tent, s_cart, s_house, s_fence]},
					{"name": "Waldkapelle", "pos": Vector2(-38.0, 52.0), "radius": 18.0, "is_boss": false, "styles": [s_well, s_house, s_tower, s_fence]},
					{"name": "Jaegerposten", "pos": Vector2(54.0, 42.0), "radius": 18.0, "is_boss": false, "styles": [s_tower, s_tent, s_barricade, s_cart]},
					{"name": "Nebelpfad-Wacht", "pos": Vector2(-14.0, -72.0), "radius": 17.0, "is_boss": false, "styles": [s_tower, s_barricade, s_tent, s_well]},
					{"name": "Boss-Bastion: Urwald-Ring", "pos": Vector2(68.0, 66.0), "radius": 21.0, "is_boss": true, "styles": [s_tower, s_barricade, s_tent, s_house]}
				],
				"poi_titles": {
					"depot": "Forst-Waffenlager", "shrine": "Moosbewachsener Schrein",
					"forge": "Koehler-Esse", "convoy": "Holzfuhrwerk-Konvoi",
					"strong_a": "Forstturm Nord", "strong_b": "Jaegerschanze Ost",
					"strong_c": "Altes Waldfort", "cart": "Versteckter Schatzkarren"
				}
			}
		BiomeId.STONE_QUARRY:
			return {
				"districts": [
					{"name": "Unterer Bruch", "pos": Vector2(-42.0, -32.0), "radius": 18.0, "is_boss": false, "styles": [s_cart, s_barricade, s_tent, s_well]},
					{"name": "Kran-Terrasse", "pos": Vector2(48.0, -28.0), "radius": 18.0, "is_boss": false, "styles": [s_tower, s_cart, s_barricade, s_well]},
					{"name": "Schmiede-Plateau", "pos": Vector2(-52.0, 46.0), "radius": 18.0, "is_boss": false, "styles": [s_well, s_house, s_cart, s_tower]},
					{"name": "Spreng-Grube", "pos": Vector2(46.0, 52.0), "radius": 18.0, "is_boss": false, "styles": [s_barricade, s_tent, s_cart, s_tower]},
					{"name": "Felsrampe Nord", "pos": Vector2(0.0, -68.0), "radius": 17.0, "is_boss": false, "styles": [s_tower, s_barricade, s_well, s_cart]},
					{"name": "Boss-Bastion: Gipfelbruch", "pos": Vector2(74.0, -54.0), "radius": 21.0, "is_boss": true, "styles": [s_tower, s_barricade, s_well, s_tent]}
				],
				"poi_titles": {
					"depot": "Pulver- & Steindepot", "shrine": "Quarz-Runenschrein",
					"forge": "Steinmetz-Schmiede", "convoy": "Marmor-Transport",
					"strong_a": "Terrassen-Wacht", "strong_b": "Gruben-Bollwerk",
					"strong_c": "Fels-Bastion", "cart": "Erzkarren am Hang"
				}
			}
		BiomeId.RUINED_ABBEY:
			return {
				"districts": [
					{"name": "Kreuzgang", "pos": Vector2(-36.0, -34.0), "radius": 18.0, "is_boss": false, "styles": [s_well, s_house, s_barricade, s_tower]},
					{"name": "Verfallenes Schiff", "pos": Vector2(44.0, -26.0), "radius": 18.0, "is_boss": false, "styles": [s_tower, s_well, s_tent, s_barricade]},
					{"name": "Glockenturm-Hof", "pos": Vector2(-48.0, 48.0), "radius": 18.0, "is_boss": false, "styles": [s_tower, s_house, s_well, s_cart]},
					{"name": "Kraeutergarten", "pos": Vector2(46.0, 44.0), "radius": 18.0, "is_boss": false, "styles": [s_fence, s_barn, s_well, s_house]},
					{"name": "Krypta-Vorplatz", "pos": Vector2(18.0, -74.0), "radius": 17.0, "is_boss": false, "styles": [s_well, s_tower, s_barricade, s_tent]},
					{"name": "Boss-Bastion: Abtei-Chor", "pos": Vector2(-68.0, 64.0), "radius": 21.0, "is_boss": true, "styles": [s_tower, s_well, s_barricade, s_house]}
				],
				"poi_titles": {
					"depot": "Reliquien-Ruestkammer", "shrine": "Geweihter Runenaltar",
					"forge": "Glockengiesser-Esse", "convoy": "Pilger-Wagenzug",
					"strong_a": "Krypta-Wache", "strong_b": "Klostertor-Schanze",
					"strong_c": "Suedchor-Zitadelle", "cart": "Abtei-Schatzkarren"
				}
			}
		BiomeId.WAR_CAMP:
			return {
				"districts": [
					{"name": "Vorhut-Zelte", "pos": Vector2(-44.0, -36.0), "radius": 18.0, "is_boss": false, "styles": [s_tent, s_barricade, s_tower, s_cart]},
					{"name": "Rammbock-Park", "pos": Vector2(48.0, -32.0), "radius": 18.0, "is_boss": false, "styles": [s_cart, s_barricade, s_tent, s_tower]},
					{"name": "Schildwall-West", "pos": Vector2(-56.0, 36.0), "radius": 18.0, "is_boss": false, "styles": [s_barricade, s_tower, s_tent, s_fence]},
					{"name": "Versorgungstross", "pos": Vector2(44.0, 52.0), "radius": 18.0, "is_boss": false, "styles": [s_tent, s_cart, s_barn, s_well]},
					{"name": "Belagerungswerk", "pos": Vector2(-16.0, -72.0), "radius": 17.0, "is_boss": false, "styles": [s_tower, s_cart, s_barricade, s_tent]},
					{"name": "Boss-Bastion: Feldherrnzelt", "pos": Vector2(72.0, 58.0), "radius": 21.0, "is_boss": true, "styles": [s_tower, s_barricade, s_tent, s_well]}
				],
				"poi_titles": {
					"depot": "Eiserne Belagerungsdepot", "shrine": "Kriegs-Runenstein",
					"forge": "Regiments-Feldschmiede", "convoy": "Munitions-Kolonne",
					"strong_a": "Nordwall-Palisade", "strong_b": "Nachschub-Kastell",
					"strong_c": "Sturm-Bastion", "cart": "Kriegskassen-Wagen"
				}
			}
		BiomeId.BURNING_FIELDS:
			return {
				"districts": [
					{"name": "Westliches Kornfeld", "pos": Vector2(-50.0, -28.0), "radius": 18.0, "is_boss": false, "styles": [s_barn, s_fence, s_cart, s_mill]},
					{"name": "Brennende Scheunen", "pos": Vector2(46.0, -40.0), "radius": 18.0, "is_boss": false, "styles": [s_barn, s_house, s_cart, s_fence]},
					{"name": "Erntepfad", "pos": Vector2(-44.0, 48.0), "radius": 18.0, "is_boss": false, "styles": [s_mill, s_fence, s_cart, s_house]},
					{"name": "Muehlenacker", "pos": Vector2(54.0, 42.0), "radius": 18.0, "is_boss": false, "styles": [s_mill, s_barn, s_well, s_cart]},
					{"name": "Aschensenke", "pos": Vector2(12.0, -74.0), "radius": 17.0, "is_boss": false, "styles": [s_barricade, s_tent, s_cart, s_tower]},
					{"name": "Boss-Bastion: Brandwall", "pos": Vector2(-74.0, -52.0), "radius": 21.0, "is_boss": true, "styles": [s_tower, s_barricade, s_barn, s_tent]}
				],
				"poi_titles": {
					"depot": "Brandpfeil-Depot", "shrine": "Feuer-Runenschrein",
					"forge": "Glut-Schmiede", "convoy": "Brennender Erntetross",
					"strong_a": "Aschen-Wachturm", "strong_b": "Kornkammer-Wehr",
					"strong_c": "Flammen-Redoute", "cart": "Geretteter Kornschatz"
				}
			}
		BiomeId.CASTLE_BASTION:
			return {
				"districts": [
					{"name": "Untere Barbakane", "pos": Vector2(-46.0, -34.0), "radius": 18.0, "is_boss": false, "styles": [s_tower, s_barricade, s_well, s_house]},
					{"name": "Waffenplatz", "pos": Vector2(48.0, -30.0), "radius": 18.0, "is_boss": false, "styles": [s_tower, s_tent, s_barricade, s_cart]},
					{"name": "Wachkaserne", "pos": Vector2(-46.0, 50.0), "radius": 18.0, "is_boss": false, "styles": [s_house, s_tower, s_well, s_barricade]},
					{"name": "Ost-Bollwerk", "pos": Vector2(56.0, 40.0), "radius": 18.0, "is_boss": false, "styles": [s_tower, s_barricade, s_cart, s_well]},
					{"name": "Nord-Zwinger", "pos": Vector2(-12.0, -74.0), "radius": 17.0, "is_boss": false, "styles": [s_tower, s_barricade, s_tent, s_well]},
					{"name": "Boss-Bastion: Zitadelle", "pos": Vector2(64.0, -68.0), "radius": 21.0, "is_boss": true, "styles": [s_tower, s_barricade, s_well, s_house]}
				],
				"poi_titles": {
					"depot": "Festungs-Zeughaus", "shrine": "Bastions-Runenstein",
					"forge": "Burgschmiede", "convoy": "Gepanzerter Proviantzug",
					"strong_a": "Zwinger-Kastell", "strong_b": "Ostbollwerk",
					"strong_c": "Bergfried-Vorwerk", "cart": "Schatztruhen-Karren"
				}
			}
		BiomeId.THRONE_COURT:
			return {
				"districts": [
					{"name": "Ehrenhof", "pos": Vector2(-44.0, -38.0), "radius": 18.0, "is_boss": false, "styles": [s_tower, s_well, s_barricade, s_house]},
					{"name": "Koenigliche Galerie", "pos": Vector2(46.0, -38.0), "radius": 18.0, "is_boss": false, "styles": [s_tower, s_well, s_house, s_barricade]},
					{"name": "Sieges-Terrasse", "pos": Vector2(-52.0, 46.0), "radius": 18.0, "is_boss": false, "styles": [s_tower, s_barricade, s_tent, s_cart]},
					{"name": "Gardisten-Platz", "pos": Vector2(50.0, 46.0), "radius": 18.0, "is_boss": false, "styles": [s_tower, s_barricade, s_well, s_tent]},
					{"name": "Runen-Allee", "pos": Vector2(0.0, 74.0), "radius": 17.0, "is_boss": false, "styles": [s_tower, s_well, s_barricade, s_stall]},
					{"name": "Boss-Bastion: Thronsaal", "pos": Vector2(0.0, -88.0), "radius": 22.0, "is_boss": true, "styles": [s_tower, s_barricade, s_well, s_house]}
				],
				"poi_titles": {
					"depot": "Koenigliche Waffenkammer", "shrine": "Kron-Runenobelisk",
					"forge": "Kronschmiede", "convoy": "Gardekonvoi des Koenigs",
					"strong_a": "Westliche Thronwacht", "strong_b": "Oestliche Gardeschanze",
					"strong_c": "Vorhof-Zitadelle", "cart": "Kronschatz-Wagen"
				}
			}
		_:
			return {
				"districts": [
					{"name": "Bauerngut West", "pos": Vector2(-50.0, -28.0), "radius": 18.0, "is_boss": false, "styles": [s_house, s_barn, s_fence, s_cart]},
					{"name": "Muehlenhuegel", "pos": Vector2(46.0, -36.0), "radius": 18.0, "is_boss": false, "styles": [s_mill, s_barn, s_fence, s_cart]},
					{"name": "Alte Schmiede", "pos": Vector2(-40.0, 50.0), "radius": 18.0, "is_boss": false, "styles": [s_house, s_well, s_cart, s_fence]},
					{"name": "Suedscheunen", "pos": Vector2(42.0, 48.0), "radius": 18.0, "is_boss": false, "styles": [s_barn, s_mill, s_fence, s_house]},
					{"name": "Kornkammer", "pos": Vector2(-8.0, -72.0), "radius": 17.0, "is_boss": false, "styles": [s_mill, s_barn, s_cart, s_well]},
					{"name": "Boss-Bastion: Gutshof", "pos": Vector2(72.0, -56.0), "radius": 21.0, "is_boss": true, "styles": [s_tower, s_mill, s_barricade, s_barn]}
				],
				"poi_titles": {
					"depot": "Muehlen-Waffenlager", "shrine": "Dorf-Runenschrein",
					"forge": "Dorfschmiede", "convoy": "Kornmühlen-Fuhrwerk",
					"strong_a": "Nordhuegel-Wacht", "strong_b": "Suedscheunen-Wehr",
					"strong_c": "Vogt-Vorwerk", "cart": "Steuerwagen des Vogts"
				}
			}

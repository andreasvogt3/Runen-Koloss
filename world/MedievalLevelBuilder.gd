class_name MedievalLevelBuilder
extends Node3D

## Prozeduraler Terrain- und Mittelalter-Dorf-Generator fuer abwechslungsreiche Schlachtfelder.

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

const TERRAIN_SIZE: float = 74.0
const GRID_SUBDIVISIONS: int = 56
const ARENA_WALL_HALF: float = 30.8
const BORDER_MIN_OUTER: float = 30.4
const BORDER_MAX_OUTER: float = 35.6
const CENTER_CLEAR_RADIUS: float = 9.0
const ROAD_CLEAR_HALF_WIDTH: float = 2.4
const SPAWN_MARKER_CLEAR_RADIUS: float = 3.8
const CAMP_SCENE_PATH: String = "res://world/DestructibleCamp.tscn"

const SPAWN_MARKER_COORDS: Array[Vector2] = [
	Vector2(26.5, 0.0),
	Vector2(23.0, 13.2),
	Vector2(13.2, 23.0),
	Vector2(0.0, 26.5),
	Vector2(-13.2, 23.0),
	Vector2(-23.0, 13.2),
	Vector2(-26.5, 0.0),
	Vector2(-23.0, -13.2),
	Vector2(-13.2, -23.0),
	Vector2(0.0, -26.5),
	Vector2(13.2, -23.0),
	Vector2(23.0, -13.2)
]

var current_biome: int = BiomeId.MILL_VILLAGE
var _generated_root: Node3D = null
var _camp_scene: PackedScene = null


func _ready() -> void:
	add_to_group("level_builder")
	_camp_scene = load(CAMP_SCENE_PATH) as PackedScene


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


func _is_clear_corridor(pos: Vector2, min_center_dist: float = CENTER_CLEAR_RADIUS, object_radius: float = 0.0) -> bool:
	if pos.length() < (min_center_dist + object_radius):
		return false
	if absf(pos.x) < (ROAD_CLEAR_HALF_WIDTH + object_radius):
		return false
	if absf(pos.y) < (ROAD_CLEAR_HALF_WIDTH + object_radius):
		return false
	if current_biome == BiomeId.RIVER_BRIDGE and absf(pos.x) < (6.0 + object_radius):
		return false
	for sp: Vector2 in SPAWN_MARKER_COORDS:
		if pos.distance_to(sp) < (SPAWN_MARKER_CLEAR_RADIUS + object_radius):
			return false
	return true


func get_terrain_height(x: float, z: float) -> float:
	var dist_center: float = sqrt(x * x + z * z)
	var plaza_blend: float = _smoothstep(6.0, 14.0, dist_center)
	var border_flatten: float = 1.0 - _smoothstep(24.0, 31.0, maxf(absf(x), absf(z))) * 0.45
	var road_dist: float = minf(absf(x), absf(z))
	var road_smooth: float = lerpf(0.45, 1.0, _smoothstep(1.5, 5.0, road_dist))
	var hill_wave: float = sin(x * 0.11) * cos(z * 0.10) * 0.72 + cos((x + z) * 0.075) * 0.38
	var base_hill: float = hill_wave * plaza_blend * border_flatten * road_smooth

	match current_biome:
		BiomeId.RIVER_BRIDGE:
			var abs_x: float = absf(x)
			var river_depth: float = -0.56 * (1.0 - _smoothstep(2.4, 7.6, abs_x))
			var bridge_n: float = 1.0 - _smoothstep(3.8, 7.4, absf(z + 12.0))
			var bridge_s: float = 1.0 - _smoothstep(3.8, 7.4, absf(z - 12.0))
			var bridge_z_blend: float = maxf(bridge_n, bridge_s)
			var bridge_h: float = 0.34 * (1.0 - _smoothstep(1.5, 9.5, abs_x))
			var center_z_blend: float = 1.0 - _smoothstep(3.4, 6.8, absf(z))
			var channel_h: float = lerpf(river_depth, 0.0, center_z_blend)
			var crossed_h: float = lerpf(channel_h, bridge_h, bridge_z_blend)
			var bank_hill: float = base_hill * 0.50 * _smoothstep(6.5, 12.5, abs_x)
			return crossed_h + bank_hill

		BiomeId.STONE_QUARRY:
			var ramp1: float = _smoothstep(9.5, 18.5, dist_center) * 0.95
			var ramp2: float = _smoothstep(20.5, 28.0, dist_center) * 0.65
			return base_hill * 0.25 + ramp1 + ramp2

		BiomeId.CASTLE_BASTION, BiomeId.THRONE_COURT, BiomeId.MARKET_TOWN:
			return base_hill * 0.32

		_:
			return base_hill * 0.85


func build_level(biome_id: int, village_density: float, camps_container: Node3D) -> void:
	current_biome = biome_id
	if _camp_scene == null:
		_camp_scene = load(CAMP_SCENE_PATH) as PackedScene

	if _generated_root != null and is_instance_valid(_generated_root):
		_generated_root.queue_free()

	_generated_root = Node3D.new()
	_generated_root.name = "GeneratedLevel"
	add_child(_generated_root)

	_build_terrain_mesh()
	_build_perimeter_walls_and_forest()
	_build_biome_landmarks()
	_spawn_village_structures(village_density, camps_container)


func _build_terrain_mesh() -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half: float = TERRAIN_SIZE * 0.5
	var step: float = TERRAIN_SIZE / float(GRID_SUBDIVISIONS)

	for gz: int in range(GRID_SUBDIVISIONS):
		for gx: int in range(GRID_SUBDIVISIONS):
			var x0: float = -half + float(gx) * step
			var x1: float = x0 + step
			var z0: float = -half + float(gz) * step
			var z1: float = z0 + step

			var v00: Vector3 = Vector3(x0, get_terrain_height(x0, z0), z0)
			var v10: Vector3 = Vector3(x1, get_terrain_height(x1, z0), z0)
			var v01: Vector3 = Vector3(x0, get_terrain_height(x0, z1), z1)
			var v11: Vector3 = Vector3(x1, get_terrain_height(x1, z1), z1)

			var uv00: Vector2 = Vector2(float(gx) / float(GRID_SUBDIVISIONS), float(gz) / float(GRID_SUBDIVISIONS))
			var uv10: Vector2 = Vector2(float(gx + 1) / float(GRID_SUBDIVISIONS), float(gz) / float(GRID_SUBDIVISIONS))
			var uv01: Vector2 = Vector2(float(gx) / float(GRID_SUBDIVISIONS), float(gz + 1) / float(GRID_SUBDIVISIONS))
			var uv11: Vector2 = Vector2(float(gx + 1) / float(GRID_SUBDIVISIONS), float(gz + 1) / float(GRID_SUBDIVISIONS))

			st.set_uv(uv00); st.add_vertex(v00)
			st.set_uv(uv10); st.add_vertex(v10)
			st.set_uv(uv11); st.add_vertex(v11)

			st.set_uv(uv00); st.add_vertex(v00)
			st.set_uv(uv11); st.add_vertex(v11)
			st.set_uv(uv01); st.add_vertex(v01)

	st.generate_normals()
	var terrain_mesh: ArrayMesh = st.commit()

	var body: StaticBody3D = StaticBody3D.new()
	body.name = "TerrainBody"
	body.collision_layer = 1
	body.collision_mask = 0
	_generated_root.add_child(body)

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = terrain_mesh
	mi.material_override = _get_biome_ground_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mi)

	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = terrain_mesh.create_trimesh_shape()
	body.add_child(col)


func _get_biome_ground_material() -> StandardMaterial3D:
	match current_biome:
		BiomeId.MARKET_TOWN, BiomeId.CASTLE_BASTION, BiomeId.THRONE_COURT:
			return MedievalMaterials.get_material(MedievalMaterials.MatType.COBBLESTONE)
		BiomeId.STONE_QUARRY:
			return MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)
		BiomeId.BURNING_FIELDS:
			return MedievalMaterials.make_tinted_pbr(MedievalMaterials.MatType.GOLDEN_WHEAT, Color(0.84, 0.72, 0.36, 1.0))
		BiomeId.MISTY_FOREST:
			return MedievalMaterials.make_tinted_pbr(MedievalMaterials.MatType.MOSS_GROUND, Color(0.55, 0.65, 0.55, 1.0))
		BiomeId.RUINED_ABBEY:
			return MedievalMaterials.make_tinted_pbr(MedievalMaterials.MatType.MOSS_GROUND, Color(0.72, 0.74, 0.68, 1.0))
		_:
			return MedievalMaterials.get_material(MedievalMaterials.MatType.MOSS_GROUND)


func _build_perimeter_walls_and_forest() -> void:
	var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)
	var rune_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.RUNE_GLOW)
	var oak_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var banner_mat: StandardMaterial3D = _get_biome_banner_material()

	# Segmentierte Aussenmauern folgen dem Terrain-Relief
	var wall_seg_count: int = 6
	var wall_span: float = ARENA_WALL_HALF * 2.0
	var seg_len: float = wall_span / float(wall_seg_count)
	for side_idx: int in range(4):
		var is_z_wall: bool = side_idx < 2
		var sign_val: float = -1.0 if (side_idx % 2 == 0) else 1.0
		for seg_i: int in range(wall_seg_count):
			var along: float = -ARENA_WALL_HALF + (float(seg_i) + 0.5) * seg_len
			var wx: float = along if is_z_wall else sign_val * ARENA_WALL_HALF
			var wz: float = sign_val * ARENA_WALL_HALF if is_z_wall else along
			var gy: float = maxf(get_terrain_height(wx, wz), -0.1)
			var wall: MeshInstance3D = MeshInstance3D.new()
			var box: BoxMesh = BoxMesh.new()
			box.size = Vector3(seg_len + 0.35, 2.8, 1.8) if is_z_wall else Vector3(1.8, 2.8, seg_len + 0.35)
			wall.mesh = box
			wall.material_override = stone_mat
			wall.position = Vector3(wx, gy + 0.55, wz)
			_generated_root.add_child(wall)

	# Eckpfeiler mit Runen-Kristallen
	for cx: float in [-ARENA_WALL_HALF, ARENA_WALL_HALF]:
		for cz: float in [-ARENA_WALL_HALF, ARENA_WALL_HALF]:
			var gy: float = get_terrain_height(cx, cz)
			_add_perimeter_pillar(Vector3(cx, gy, cz), Vector3(3.0, 4.4, 3.0), stone_mat, rune_mat, true)

	# Mauerpfeiler, Tor-Flanken & Banner entlang der 4 Waelle (ausserhalb ARENA_BOUND)
	var pier_offsets: Array[float] = [-20.5, -10.25, -3.6, 3.6, 10.25, 20.5]
	for p_idx: int in range(pier_offsets.size()):
		var off: float = pier_offsets[p_idx]
		var is_gate_pier: bool = absf(off) < 4.0
		for wall_sign: float in [-1.0, 1.0]:
			var pos_ns: Vector3 = Vector3(off, get_terrain_height(off, wall_sign * ARENA_WALL_HALF), wall_sign * ARENA_WALL_HALF)
			_add_perimeter_pier_with_banner(pos_ns, stone_mat, oak_mat, banner_mat, is_gate_pier, Vector3(0.0, 0.0, -wall_sign * 0.52))
			var pos_ew: Vector3 = Vector3(wall_sign * ARENA_WALL_HALF, get_terrain_height(wall_sign * ARENA_WALL_HALF, off), off)
			_add_perimeter_pier_with_banner(pos_ew, stone_mat, oak_mat, banner_mat, is_gate_pier, Vector3(-wall_sign * 0.52, 0.0, 0.0))

	# Dichter Aussenwald & Felsen strikt ausserhalb des spielbaren ARENA_BOUND-Bereichs
	var tree_count: int = 64 if current_biome == BiomeId.MISTY_FOREST else (24 if current_biome == BiomeId.STONE_QUARRY else 44)
	for i: int in range(tree_count):
		var tpos: Vector2 = _sample_outer_border_point(i, tree_count, 32.1, 35.4)
		if current_biome == BiomeId.RIVER_BRIDGE and absf(tpos.x) < 4.8:
			continue
		if absf(tpos.x) <= BORDER_MIN_OUTER and absf(tpos.y) <= BORDER_MIN_OUTER:
			continue
		var holder: Node3D = Node3D.new()
		holder.position = Vector3(tpos.x, get_terrain_height(tpos.x, tpos.y) - 0.12, tpos.y)
		_generated_root.add_child(holder)
		var tree_scale: float = 0.95 + float((i * 17) % 10) * 0.045
		if current_biome == BiomeId.MISTY_FOREST or (i % 2 == 0):
			VisualBuilder.build_pine_tree(holder, tree_scale)
		else:
			VisualBuilder.build_oak_tree(holder, tree_scale * 0.96)

	var boulder_count: int = 36 if current_biome == BiomeId.STONE_QUARRY else 24
	for j: int in range(boulder_count):
		var bpos: Vector2 = _sample_outer_border_point(j * 3 + 1, boulder_count * 3, 31.6, 35.0)
		if current_biome == BiomeId.RIVER_BRIDGE and absf(bpos.x) < 5.0:
			continue
		if absf(bpos.x) <= BORDER_MIN_OUTER and absf(bpos.y) <= BORDER_MIN_OUTER:
			continue
		var rock_holder: Node3D = Node3D.new()
		rock_holder.position = Vector3(bpos.x, get_terrain_height(bpos.x, bpos.y) - 0.08, bpos.y)
		rock_holder.rotation_degrees.y = float((j * 53) % 360)
		_generated_root.add_child(rock_holder)
		var rock_scale: float = 0.95 + float((j * 13) % 9) * 0.075
		VisualBuilder.build_rock_cluster(rock_holder, rock_scale)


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
	var span_pos: float = lerpf(-BORDER_MAX_OUTER + 1.0, BORDER_MAX_OUTER - 1.0, clampf(t, 0.0, 1.0))
	var jitter: float = sin(float(index) * 2.37) * 0.85
	var depth: float = lerpf(min_outer, max_outer, 0.5 + 0.5 * cos(float(index) * 1.91))
	match side:
		0:
			return Vector2(clampf(span_pos + jitter, -BORDER_MAX_OUTER, BORDER_MAX_OUTER), -depth)
		1:
			return Vector2(clampf(span_pos - jitter, -BORDER_MAX_OUTER, BORDER_MAX_OUTER), depth)
		2:
			return Vector2(-depth, clampf(span_pos + jitter, -BORDER_MAX_OUTER, BORDER_MAX_OUTER))
		_:
			return Vector2(depth, clampf(span_pos - jitter, -BORDER_MAX_OUTER, BORDER_MAX_OUTER))


func _add_perimeter_pillar(base_pos: Vector3, size: Vector3, stone_mat: StandardMaterial3D, rune_mat: StandardMaterial3D, with_gem: bool) -> void:
	var pillar: MeshInstance3D = MeshInstance3D.new()
	var pbox: BoxMesh = BoxMesh.new()
	pbox.size = size
	pillar.mesh = pbox
	pillar.material_override = stone_mat
	pillar.position = Vector3(base_pos.x, base_pos.y + size.y * 0.45, base_pos.z)
	_generated_root.add_child(pillar)

	if with_gem:
		var gem: MeshInstance3D = MeshInstance3D.new()
		var gbox: BoxMesh = BoxMesh.new()
		gbox.size = Vector3(0.95, 0.95, 0.95)
		gem.mesh = gbox
		gem.material_override = rune_mat
		gem.position = Vector3(base_pos.x, base_pos.y + size.y + 0.3, base_pos.z)
		gem.rotation_degrees = Vector3(45.0, 45.0, 0.0)
		_generated_root.add_child(gem)


func _add_perimeter_pier_with_banner(base_pos: Vector3, stone_mat: StandardMaterial3D, oak_mat: StandardMaterial3D, banner_mat: StandardMaterial3D, is_gate_pier: bool, inward_offset: Vector3) -> void:
	var pier_h: float = 3.4 if is_gate_pier else 2.9
	var pier: MeshInstance3D = MeshInstance3D.new()
	var pbox: BoxMesh = BoxMesh.new()
	pbox.size = Vector3(2.2, pier_h, 2.2)
	pier.mesh = pbox
	pier.material_override = stone_mat
	pier.position = Vector3(base_pos.x, base_pos.y + pier_h * 0.42, base_pos.z)
	_generated_root.add_child(pier)

	var pole: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.08
	cyl.bottom_radius = 0.10
	cyl.height = 2.6
	pole.mesh = cyl
	pole.material_override = oak_mat
	pole.position = Vector3(base_pos.x, base_pos.y + pier_h + 0.9, base_pos.z)
	_generated_root.add_child(pole)

	var flag: MeshInstance3D = MeshInstance3D.new()
	var fbox: BoxMesh = BoxMesh.new()
	var is_x_inward: bool = absf(inward_offset.x) > absf(inward_offset.z)
	fbox.size = Vector3(0.95, 0.72, 0.08) if is_x_inward else Vector3(0.08, 0.72, 0.95)
	flag.mesh = fbox
	flag.material_override = banner_mat
	flag.position = Vector3(base_pos.x + inward_offset.x, base_pos.y + pier_h + 1.65, base_pos.z + inward_offset.z)
	_generated_root.add_child(flag)

	if is_gate_pier:
		var torch_node: Node3D = Node3D.new()
		torch_node.position = Vector3(base_pos.x + inward_offset.x * 2.1, get_terrain_height(base_pos.x + inward_offset.x * 2.1, base_pos.z + inward_offset.z * 2.1), base_pos.z + inward_offset.z * 2.1)
		_generated_root.add_child(torch_node)
		VisualBuilder.build_torch_post(torch_node, false)


func _build_biome_landmarks() -> void:
	var road_mat: StandardMaterial3D = MedievalMaterials.get_material(
		MedievalMaterials.MatType.COBBLESTONE if (current_biome == BiomeId.MARKET_TOWN or current_biome == BiomeId.CASTLE_BASTION or current_biome == BiomeId.THRONE_COURT)
		else MedievalMaterials.MatType.MUD_ROAD
	)

	# Dorf-Kreuzstrasse in Segmenten, damit sie der Terrain-Hoehe folgt
	for seg: int in range(-5, 6):
		var offset: float = float(seg) * 5.2
		_place_road_tile(Vector3(offset, 0.0, 0.0), Vector3(5.3, 0.14, 3.8), road_mat)
		if current_biome != BiomeId.RIVER_BRIDGE:
			_place_road_tile(Vector3(0.0, 0.0, offset), Vector3(3.8, 0.14, 5.3), road_mat)

	match current_biome:
		BiomeId.RIVER_BRIDGE:
			var water_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WATER_STREAM)
			var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.COBBLESTONE)
			var trim_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)
			var river: MeshInstance3D = MeshInstance3D.new()
			var rbox: BoxMesh = BoxMesh.new()
			rbox.size = Vector3(10.0, 0.16, 72.0)
			river.mesh = rbox
			river.material_override = water_mat
			river.position = Vector3(0.0, -0.36, 0.0)
			_generated_root.add_child(river)

			# Zentraler trockener Steinuebergang fuer Spawn & Ost-West-Strasse
			var center_deck: MeshInstance3D = MeshInstance3D.new()
			var cbox: BoxMesh = BoxMesh.new()
			cbox.size = Vector3(12.2, 0.38, 6.8)
			center_deck.mesh = cbox
			center_deck.material_override = stone_mat
			center_deck.position = Vector3(0.0, -0.17, 0.0)
			_generated_root.add_child(center_deck)
			for c_curb_z: float in [-3.35, 3.35]:
				var c_curb: MeshInstance3D = MeshInstance3D.new()
				var ccbox: BoxMesh = BoxMesh.new()
				ccbox.size = Vector3(12.2, 0.14, 0.28)
				c_curb.mesh = ccbox
				c_curb.material_override = trim_mat
				c_curb.position = Vector3(0.0, 0.07, c_curb_z)
				_generated_root.add_child(c_curb)

			# Breite Nord- & Sued-Steinbruecken mit flachen Uferrampen & niedrigen Randsteinen
			for bz: float in [-12.0, 12.0]:
				var deck: MeshInstance3D = MeshInstance3D.new()
				var dbox: BoxMesh = BoxMesh.new()
				dbox.size = Vector3(8.6, 0.36, 8.4)
				deck.mesh = dbox
				deck.material_override = stone_mat
				deck.position = Vector3(0.0, 0.18, bz)
				_generated_root.add_child(deck)

				for side: float in [-1.0, 1.0]:
					var ramp: MeshInstance3D = MeshInstance3D.new()
					var ramp_box: BoxMesh = BoxMesh.new()
					ramp_box.size = Vector3(5.6, 0.24, 8.4)
					ramp.mesh = ramp_box
					ramp.material_override = stone_mat
					ramp.position = Vector3(side * 6.8, 0.07, bz)
					ramp.rotation_degrees.z = -side * 3.8
					_generated_root.add_child(ramp)

					for rail_z: float in [bz - 4.06, bz + 4.06]:
						var ramp_curb: MeshInstance3D = MeshInstance3D.new()
						var rcbox: BoxMesh = BoxMesh.new()
						rcbox.size = Vector3(5.4, 0.16, 0.28)
						ramp_curb.mesh = rcbox
						ramp_curb.material_override = trim_mat
						ramp_curb.position = Vector3(side * 6.8, 0.21, rail_z)
						ramp_curb.rotation_degrees.z = -side * 3.8
						_generated_root.add_child(ramp_curb)

				for rail_z: float in [bz - 4.06, bz + 4.06]:
					var curb: MeshInstance3D = MeshInstance3D.new()
					var rmesh: BoxMesh = BoxMesh.new()
					rmesh.size = Vector3(8.6, 0.18, 0.30)
					curb.mesh = rmesh
					curb.material_override = trim_mat
					curb.position = Vector3(0.0, 0.41, rail_z)
					_generated_root.add_child(curb)
					for post_x: float in [-4.3, 4.3]:
						var bollard: MeshInstance3D = MeshInstance3D.new()
						var bbox: BoxMesh = BoxMesh.new()
						bbox.size = Vector3(0.45, 0.44, 0.45)
						bollard.mesh = bbox
						bollard.material_override = trim_mat
						bollard.position = Vector3(post_x, 0.50, rail_z)
						_generated_root.add_child(bollard)

		BiomeId.STONE_QUARRY:
			var quarry_rocks: Array[Vector2] = [
				Vector2(-16.0, -15.0), Vector2(16.0, -15.0),
				Vector2(-16.0, 15.0), Vector2(16.0, 15.0),
				Vector2(20.0, 8.0), Vector2(-20.0, -8.0)
			]
			for pos: Vector2 in quarry_rocks:
				if not _is_clear_corridor(pos, CENTER_CLEAR_RADIUS, 1.8):
					continue
				var rock: Node3D = Node3D.new()
				rock.position = Vector3(pos.x, get_terrain_height(pos.x, pos.y), pos.y)
				_generated_root.add_child(rock)
				VisualBuilder.build_rock_cluster(rock, 1.35)

			var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)
			for flank_sign: float in [-1.0, 1.0]:
				for ramp_dist: float in [-14.0, 14.0]:
					var marker_ns: Vector2 = Vector2(flank_sign * 3.1, ramp_dist)
					if _is_clear_corridor(marker_ns, CENTER_CLEAR_RADIUS, 0.4):
						var block_ns: MeshInstance3D = MeshInstance3D.new()
						var bmesh_ns: BoxMesh = BoxMesh.new()
						bmesh_ns.size = Vector3(0.75, 0.35, 3.4)
						block_ns.mesh = bmesh_ns
						block_ns.material_override = stone_mat
						block_ns.position = Vector3(marker_ns.x, get_terrain_height(marker_ns.x, marker_ns.y) + 0.12, marker_ns.y)
						_generated_root.add_child(block_ns)
					var marker_ew: Vector2 = Vector2(ramp_dist, flank_sign * 3.1)
					if _is_clear_corridor(marker_ew, CENTER_CLEAR_RADIUS, 0.4):
						var block_ew: MeshInstance3D = MeshInstance3D.new()
						var bmesh_ew: BoxMesh = BoxMesh.new()
						bmesh_ew.size = Vector3(3.4, 0.35, 0.75)
						block_ew.mesh = bmesh_ew
						block_ew.material_override = stone_mat
						block_ew.position = Vector3(marker_ew.x, get_terrain_height(marker_ew.x, marker_ew.y) + 0.12, marker_ew.y)
						_generated_root.add_child(block_ew)

		BiomeId.RUINED_ABBEY:
			var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)
			for cx: float in [-10.0, 10.0]:
				for cz: float in [-12.0, -4.5, 4.5, 12.0]:
					if not _is_clear_corridor(Vector2(cx, cz), CENTER_CLEAR_RADIUS, 1.0):
						continue
					var gy: float = get_terrain_height(cx, cz)
					var col_mesh: MeshInstance3D = MeshInstance3D.new()
					var cyl: CylinderMesh = CylinderMesh.new()
					cyl.top_radius = 0.55
					cyl.bottom_radius = 0.65
					cyl.height = randf_range(2.4, 4.2)
					col_mesh.mesh = cyl
					col_mesh.material_override = stone_mat
					col_mesh.position = Vector3(cx, gy + cyl.height * 0.5, cz)
					_generated_root.add_child(col_mesh)

		BiomeId.BURNING_FIELDS:
			var wheat_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.GOLDEN_WHEAT)
			for fx: float in [-14.0, 14.0]:
				for fz: float in [-14.0, 14.0]:
					if not _is_clear_corridor(Vector2(fx, fz), CENTER_CLEAR_RADIUS, 2.0):
						continue
					var patch: MeshInstance3D = MeshInstance3D.new()
					var pbox: BoxMesh = BoxMesh.new()
					pbox.size = Vector3(8.5, 0.55, 8.5)
					patch.mesh = pbox
					patch.material_override = wheat_mat
					patch.position = Vector3(fx, get_terrain_height(fx, fz) + 0.15, fz)
					_generated_root.add_child(patch)

		BiomeId.CASTLE_BASTION, BiomeId.THRONE_COURT:
			var banner_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.BANNER_GOLD)
			var oak_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
			for bx: float in [-8.0, 8.0]:
				for bz: float in [-8.0, 8.0]:
					if not _is_clear_corridor(Vector2(bx, bz), CENTER_CLEAR_RADIUS, 0.6):
						continue
					var gy: float = get_terrain_height(bx, bz)
					var pole: MeshInstance3D = MeshInstance3D.new()
					var cyl: CylinderMesh = CylinderMesh.new()
					cyl.top_radius = 0.1
					cyl.bottom_radius = 0.12
					cyl.height = 3.8
					pole.mesh = cyl
					pole.material_override = oak_mat
					pole.position = Vector3(bx, gy + 1.9, bz)
					_generated_root.add_child(pole)
					var flag: MeshInstance3D = MeshInstance3D.new()
					var fbox: BoxMesh = BoxMesh.new()
					fbox.size = Vector3(0.95, 0.65, 0.08)
					flag.mesh = fbox
					flag.material_override = banner_mat
					flag.position = Vector3(bx + 0.48, gy + 3.4, bz)
					_generated_root.add_child(flag)

	# Flackernde Fackeln
	var torch_spots: Array[Vector2] = [Vector2(-7.5, -7.5), Vector2(7.5, -7.5), Vector2(-7.5, 7.5), Vector2(7.5, 7.5)]
	if current_biome == BiomeId.THRONE_COURT:
		torch_spots.append_array([Vector2(-15.0, -7.5), Vector2(15.0, -7.5), Vector2(-15.0, 7.5), Vector2(15.0, 7.5)])
	for spot: Vector2 in torch_spots:
		if not _is_clear_corridor(spot, CENTER_CLEAR_RADIUS, 0.4):
			continue
		var tnode: Node3D = Node3D.new()
		tnode.position = Vector3(spot.x, get_terrain_height(spot.x, spot.y), spot.y)
		_generated_root.add_child(tnode)
		VisualBuilder.build_torch_post(tnode, true)


func _place_road_tile(pos: Vector3, size: Vector3, mat: StandardMaterial3D) -> void:
	var tile: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	tile.mesh = box
	tile.material_override = mat
	tile.position = Vector3(pos.x, get_terrain_height(pos.x, pos.z) + 0.04, pos.z)
	tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_generated_root.add_child(tile)


func _spawn_village_structures(density: float, camps_container: Node3D) -> void:
	if _camp_scene == null or camps_container == null:
		return
	for child: Node in camps_container.get_children():
		child.queue_free()

	var layout: Array[Dictionary] = _get_biome_structure_layout()
	var valid_specs: Array[Dictionary] = []
	for spec: Dictionary in layout:
		var pos2: Vector2 = spec["pos"] as Vector2
		if _is_clear_corridor(pos2, CENTER_CLEAR_RADIUS, 2.0):
			valid_specs.append(spec)

	if valid_specs.is_empty():
		return

	var min_count: int = mini(4, valid_specs.size())
	var target_count: int = clampi(int(round(float(valid_specs.size()) * clampf(density, 0.4, 1.3))), min_count, valid_specs.size())
	for i: int in range(target_count):
		var spec: Dictionary = valid_specs[i]
		var inst: Node = _camp_scene.instantiate()
		if not is_instance_valid(inst):
			continue
		var camp: DestructibleCamp = inst as DestructibleCamp
		if camp == null:
			inst.queue_free()
			continue
		var pos2: Vector2 = spec["pos"] as Vector2
		var stype: int = spec["type"] as int
		var yaw: float = spec.get("yaw", 0.0) as float
		camps_container.add_child(camp)
		camp.global_position = Vector3(pos2.x, get_terrain_height(pos2.x, pos2.y), pos2.y)
		camp.rotation_degrees.y = yaw
		camp.configure_structure(stype as DestructibleCamp.StructureType)


func _get_biome_structure_layout() -> Array[Dictionary]:
	match current_biome:
		BiomeId.MILL_VILLAGE:
			return [
				{"pos": Vector2(-13.5, -10.5), "type": DestructibleCamp.StructureType.WINDMILL, "yaw": 20.0},
				{"pos": Vector2(13.5, -11.5), "type": DestructibleCamp.StructureType.HALF_TIMBER_HOUSE, "yaw": -30.0},
				{"pos": Vector2(-14.5, 11.5), "type": DestructibleCamp.StructureType.BARN, "yaw": 15.0},
				{"pos": Vector2(14.0, 12.0), "type": DestructibleCamp.StructureType.HALF_TIMBER_HOUSE, "yaw": 150.0},
				{"pos": Vector2(-9.5, -17.5), "type": DestructibleCamp.StructureType.WOOD_FENCE, "yaw": 0.0},
				{"pos": Vector2(9.5, 17.5), "type": DestructibleCamp.StructureType.CART, "yaw": 40.0},
				{"pos": Vector2(18.5, -6.5), "type": DestructibleCamp.StructureType.WINDMILL, "yaw": -45.0},
				{"pos": Vector2(-18.5, 6.5), "type": DestructibleCamp.StructureType.WOOD_FENCE, "yaw": 90.0}
			]
		BiomeId.MARKET_TOWN:
			return [
				{"pos": Vector2(-11.0, -9.5), "type": DestructibleCamp.StructureType.MARKET_STALL, "yaw": 10.0},
				{"pos": Vector2(11.0, -9.5), "type": DestructibleCamp.StructureType.MARKET_STALL, "yaw": -10.0},
				{"pos": Vector2(-11.5, 10.0), "type": DestructibleCamp.StructureType.HALF_TIMBER_HOUSE, "yaw": 45.0},
				{"pos": Vector2(11.5, 10.0), "type": DestructibleCamp.StructureType.HALF_TIMBER_HOUSE, "yaw": -45.0},
				{"pos": Vector2(-6.5, -15.5), "type": DestructibleCamp.StructureType.STONE_WELL, "yaw": 0.0},
				{"pos": Vector2(17.0, 6.5), "type": DestructibleCamp.StructureType.MARKET_STALL, "yaw": 90.0},
				{"pos": Vector2(-17.0, -6.5), "type": DestructibleCamp.StructureType.CART, "yaw": 25.0},
				{"pos": Vector2(6.5, 16.5), "type": DestructibleCamp.StructureType.HALF_TIMBER_HOUSE, "yaw": 180.0}
			]
		BiomeId.RIVER_BRIDGE:
			return [
				{"pos": Vector2(-12.5, -16.8), "type": DestructibleCamp.StructureType.WATCHTOWER, "yaw": 90.0},
				{"pos": Vector2(12.5, 16.8), "type": DestructibleCamp.StructureType.WATCHTOWER, "yaw": -90.0},
				{"pos": Vector2(-14.5, 7.0), "type": DestructibleCamp.StructureType.TENT_CAMP, "yaw": 20.0},
				{"pos": Vector2(14.5, -7.0), "type": DestructibleCamp.StructureType.BARRICADE, "yaw": -90.0},
				{"pos": Vector2(-18.5, -6.5), "type": DestructibleCamp.StructureType.HALF_TIMBER_HOUSE, "yaw": 90.0},
				{"pos": Vector2(18.5, 6.5), "type": DestructibleCamp.StructureType.CART, "yaw": -45.0}
			]
		BiomeId.STONE_QUARRY:
			return [
				{"pos": Vector2(-12.5, -12.5), "type": DestructibleCamp.StructureType.WATCHTOWER, "yaw": 35.0},
				{"pos": Vector2(12.5, 12.5), "type": DestructibleCamp.StructureType.STONE_WELL, "yaw": 0.0},
				{"pos": Vector2(-16.0, 9.0), "type": DestructibleCamp.StructureType.BARRICADE, "yaw": 20.0},
				{"pos": Vector2(16.0, -9.0), "type": DestructibleCamp.StructureType.CART, "yaw": -60.0},
				{"pos": Vector2(-6.8, -17.0), "type": DestructibleCamp.StructureType.WATCHTOWER, "yaw": 0.0},
				{"pos": Vector2(6.8, 17.0), "type": DestructibleCamp.StructureType.TENT_CAMP, "yaw": 180.0}
			]
		BiomeId.WAR_CAMP, BiomeId.CASTLE_BASTION, BiomeId.THRONE_COURT:
			return [
				{"pos": Vector2(-12.0, -11.0), "type": DestructibleCamp.StructureType.WATCHTOWER, "yaw": 45.0},
				{"pos": Vector2(12.0, -11.0), "type": DestructibleCamp.StructureType.WATCHTOWER, "yaw": -45.0},
				{"pos": Vector2(-12.0, 11.0), "type": DestructibleCamp.StructureType.BARRICADE, "yaw": 135.0},
				{"pos": Vector2(12.0, 11.0), "type": DestructibleCamp.StructureType.BARRICADE, "yaw": -135.0},
				{"pos": Vector2(-17.5, 6.5), "type": DestructibleCamp.StructureType.TENT_CAMP, "yaw": 90.0},
				{"pos": Vector2(17.5, -6.5), "type": DestructibleCamp.StructureType.TENT_CAMP, "yaw": -90.0},
				{"pos": Vector2(-6.5, -18.0), "type": DestructibleCamp.StructureType.STONE_WELL, "yaw": 0.0},
				{"pos": Vector2(6.5, 18.0), "type": DestructibleCamp.StructureType.CART, "yaw": 0.0}
			]
		_:
			return [
				{"pos": Vector2(-13.0, -11.0), "type": DestructibleCamp.StructureType.HALF_TIMBER_HOUSE, "yaw": 25.0},
				{"pos": Vector2(13.0, -11.0), "type": DestructibleCamp.StructureType.TENT_CAMP, "yaw": -30.0},
				{"pos": Vector2(-13.0, 12.0), "type": DestructibleCamp.StructureType.BARN, "yaw": 15.0},
				{"pos": Vector2(13.0, 12.0), "type": DestructibleCamp.StructureType.MARKET_STALL, "yaw": -20.0},
				{"pos": Vector2(-17.5, 6.5), "type": DestructibleCamp.StructureType.CART, "yaw": 80.0},
				{"pos": Vector2(17.5, -6.5), "type": DestructibleCamp.StructureType.BARRICADE, "yaw": -90.0},
				{"pos": Vector2(6.5, 17.5), "type": DestructibleCamp.StructureType.STONE_WELL, "yaw": 0.0}
			]

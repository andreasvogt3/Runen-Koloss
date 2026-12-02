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
const GRID_SUBDIVISIONS: int = 38
const ARENA_WALL_HALF: float = 30.8
const CAMP_SCENE_PATH: String = "res://world/DestructibleCamp.tscn"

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
	var builder: MedievalLevelBuilder = builders[0] as MedievalLevelBuilder
	if builder == null or not is_instance_valid(builder):
		return 0.0
	return builder.get_terrain_height(x, z)


func get_terrain_height(x: float, z: float) -> float:
	var dist_center: float = sqrt(x * x + z * z)
	var plaza_blend: float = clampf((dist_center - 5.5) / 5.5, 0.0, 1.0)
	var base_hill: float = (sin(x * 0.14) * cos(z * 0.13) * 0.85 + cos((x + z) * 0.09) * 0.45) * plaza_blend

	match current_biome:
		BiomeId.RIVER_BRIDGE:
			var abs_x: float = absf(x)
			if abs_x < 4.5:
				var on_bridge_n: bool = absf(z + 11.0) < 3.2
				var on_bridge_s: bool = absf(z - 11.0) < 3.2
				if on_bridge_n or on_bridge_s:
					return 0.35 + (1.0 - abs_x / 4.5) * 0.25
				var trench: float = (1.0 - clampf((abs_x - 2.2) / 2.3, 0.0, 1.0)) * -1.05
				return trench
			return base_hill * 0.65

		BiomeId.STONE_QUARRY:
			var terrace: float = 0.0
			if dist_center > 13.0:
				terrace = clampf((dist_center - 13.0) / 5.0, 0.0, 1.0) * 1.25
			return base_hill * 0.55 + terrace

		BiomeId.CASTLE_BASTION, BiomeId.THRONE_COURT, BiomeId.MARKET_TOWN:
			return base_hill * 0.35

		_:
			return base_hill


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

	var wall_specs: Array[Dictionary] = [
		{"pos": Vector3(0.0, 0.8, -ARENA_WALL_HALF), "size": Vector3(64.0, 2.2, 1.8)},
		{"pos": Vector3(0.0, 0.8, ARENA_WALL_HALF), "size": Vector3(64.0, 2.2, 1.8)},
		{"pos": Vector3(-ARENA_WALL_HALF, 0.8, 0.0), "size": Vector3(1.8, 2.2, 64.0)},
		{"pos": Vector3(ARENA_WALL_HALF, 0.8, 0.0), "size": Vector3(1.8, 2.2, 64.0)}
	]
	for spec: Dictionary in wall_specs:
		var wall: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.size = spec["size"] as Vector3
		wall.mesh = box
		wall.material_override = stone_mat
		wall.position = spec["pos"] as Vector3
		_generated_root.add_child(wall)

	for cx: float in [-ARENA_WALL_HALF, ARENA_WALL_HALF]:
		for cz: float in [-ARENA_WALL_HALF, ARENA_WALL_HALF]:
			var gy: float = get_terrain_height(cx, cz)
			var pillar: MeshInstance3D = MeshInstance3D.new()
			var pbox: BoxMesh = BoxMesh.new()
			pbox.size = Vector3(3.0, 4.2, 3.0)
			pillar.mesh = pbox
			pillar.material_override = stone_mat
			pillar.position = Vector3(cx, gy + 2.0, cz)
			_generated_root.add_child(pillar)

			var gem: MeshInstance3D = MeshInstance3D.new()
			var gbox: BoxMesh = BoxMesh.new()
			gbox.size = Vector3(0.95, 0.95, 0.95)
			gem.mesh = gbox
			gem.material_override = rune_mat
			gem.position = Vector3(cx, gy + 4.5, cz)
			gem.rotation_degrees = Vector3(45.0, 45.0, 0.0)
			_generated_root.add_child(gem)

	var tree_count: int = 28 if current_biome == BiomeId.MISTY_FOREST else 16
	for i: int in range(tree_count):
		var angle: float = (float(i) / float(tree_count)) * TAU + float(i % 3) * 0.1
		var rad: float = 28.4 if (i % 2 == 0) else 26.8
		var tx: float = clampf(cos(angle) * rad, -28.8, 28.8)
		var tz: float = clampf(sin(angle) * rad, -28.8, 28.8)
		var holder: Node3D = Node3D.new()
		holder.position = Vector3(tx, get_terrain_height(tx, tz) - 0.1, tz)
		_generated_root.add_child(holder)
		if current_biome == BiomeId.MISTY_FOREST or (i % 2 == 0):
			VisualBuilder.build_pine_tree(holder, randf_range(0.85, 1.2))
		else:
			VisualBuilder.build_oak_tree(holder, randf_range(0.85, 1.15))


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
			var river: MeshInstance3D = MeshInstance3D.new()
			var rbox: BoxMesh = BoxMesh.new()
			rbox.size = Vector3(6.8, 0.25, 62.0)
			river.mesh = rbox
			river.material_override = water_mat
			river.position = Vector3(0.0, -0.42, 0.0)
			_generated_root.add_child(river)

			for bz: float in [-11.0, 11.0]:
				var deck: MeshInstance3D = MeshInstance3D.new()
				var dbox: BoxMesh = BoxMesh.new()
				dbox.size = Vector3(9.4, 0.45, 6.4)
				deck.mesh = dbox
				deck.material_override = stone_mat
				deck.position = Vector3(0.0, 0.35, bz)
				_generated_root.add_child(deck)
				for rail_z: float in [bz - 3.0, bz + 3.0]:
					var rail: MeshInstance3D = MeshInstance3D.new()
					var rmesh: BoxMesh = BoxMesh.new()
					rmesh.size = Vector3(9.4, 0.75, 0.45)
					rail.mesh = rmesh
					rail.material_override = stone_mat
					rail.position = Vector3(0.0, 0.9, rail_z)
					_generated_root.add_child(rail)

		BiomeId.STONE_QUARRY:
			for pos: Vector2 in [Vector2(-15, -15), Vector2(15, -15), Vector2(-15, 15), Vector2(15, 15), Vector2(20, 0), Vector2(-20, 0)]:
				var rock: Node3D = Node3D.new()
				rock.position = Vector3(pos.x, get_terrain_height(pos.x, pos.y), pos.y)
				_generated_root.add_child(rock)
				VisualBuilder.build_rock_cluster(rock, 1.35)

		BiomeId.RUINED_ABBEY:
			var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)
			for cx: float in [-10.0, 10.0]:
				for cz: float in [-12.0, -4.0, 4.0, 12.0]:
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
					var gy: float = get_terrain_height(bx, bz)
					var pole: MeshInstance3D = MeshInstance3D.new()
					var cyl: CylinderMesh = CylinderMesh.new()
					cyl.top_radius = 0.1; cyl.bottom_radius = 0.12; cyl.height = 3.8
					pole.mesh = cyl; pole.material_override = oak_mat
					pole.position = Vector3(bx, gy + 1.9, bz)
					_generated_root.add_child(pole)
					var flag: MeshInstance3D = MeshInstance3D.new()
					var fbox: BoxMesh = BoxMesh.new()
					fbox.size = Vector3(0.95, 0.65, 0.08)
					flag.mesh = fbox; flag.material_override = banner_mat
					flag.position = Vector3(bx + 0.48, gy + 3.4, bz)
					_generated_root.add_child(flag)

	# Flackernde Fackeln
	var torch_spots: Array[Vector2] = [Vector2(-7.5, -7.5), Vector2(7.5, -7.5), Vector2(-7.5, 7.5), Vector2(7.5, 7.5)]
	if current_biome == BiomeId.THRONE_COURT:
		torch_spots.append_array([Vector2(-15.0, -7.5), Vector2(15.0, -7.5), Vector2(-15.0, 7.5), Vector2(15.0, 7.5)])
	for spot: Vector2 in torch_spots:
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
	var target_count: int = clampi(int(round(float(layout.size()) * clampf(density, 0.4, 1.3))), 4, layout.size())
	for i: int in range(target_count):
		var spec: Dictionary = layout[i]
		var camp: DestructibleCamp = _camp_scene.instantiate() as DestructibleCamp
		if camp == null:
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
				{"pos": Vector2(19.0, -5.5), "type": DestructibleCamp.StructureType.WINDMILL, "yaw": -45.0},
				{"pos": Vector2(-19.5, 5.0), "type": DestructibleCamp.StructureType.WOOD_FENCE, "yaw": 90.0}
			]
		BiomeId.MARKET_TOWN:
			return [
				{"pos": Vector2(-11.0, -9.5), "type": DestructibleCamp.StructureType.MARKET_STALL, "yaw": 10.0},
				{"pos": Vector2(11.0, -9.5), "type": DestructibleCamp.StructureType.MARKET_STALL, "yaw": -10.0},
				{"pos": Vector2(-11.5, 10.0), "type": DestructibleCamp.StructureType.HALF_TIMBER_HOUSE, "yaw": 45.0},
				{"pos": Vector2(11.5, 10.0), "type": DestructibleCamp.StructureType.HALF_TIMBER_HOUSE, "yaw": -45.0},
				{"pos": Vector2(0.0, -15.5), "type": DestructibleCamp.StructureType.STONE_WELL, "yaw": 0.0},
				{"pos": Vector2(17.5, 0.0), "type": DestructibleCamp.StructureType.MARKET_STALL, "yaw": 90.0},
				{"pos": Vector2(-17.5, 0.0), "type": DestructibleCamp.StructureType.CART, "yaw": 25.0},
				{"pos": Vector2(0.0, 16.5), "type": DestructibleCamp.StructureType.HALF_TIMBER_HOUSE, "yaw": 180.0}
			]
		BiomeId.RIVER_BRIDGE:
			return [
				{"pos": Vector2(-12.5, -11.0), "type": DestructibleCamp.StructureType.WATCHTOWER, "yaw": 90.0},
				{"pos": Vector2(12.5, 11.0), "type": DestructibleCamp.StructureType.WATCHTOWER, "yaw": -90.0},
				{"pos": Vector2(-14.0, 12.0), "type": DestructibleCamp.StructureType.TENT_CAMP, "yaw": 20.0},
				{"pos": Vector2(14.0, -12.0), "type": DestructibleCamp.StructureType.BARRICADE, "yaw": -90.0},
				{"pos": Vector2(-19.0, 0.0), "type": DestructibleCamp.StructureType.HALF_TIMBER_HOUSE, "yaw": 90.0},
				{"pos": Vector2(19.0, 0.0), "type": DestructibleCamp.StructureType.CART, "yaw": -45.0}
			]
		BiomeId.STONE_QUARRY:
			return [
				{"pos": Vector2(-12.0, -12.0), "type": DestructibleCamp.StructureType.WATCHTOWER, "yaw": 35.0},
				{"pos": Vector2(12.0, 12.0), "type": DestructibleCamp.StructureType.STONE_WELL, "yaw": 0.0},
				{"pos": Vector2(-16.0, 9.0), "type": DestructibleCamp.StructureType.BARRICADE, "yaw": 20.0},
				{"pos": Vector2(16.0, -9.0), "type": DestructibleCamp.StructureType.CART, "yaw": -60.0},
				{"pos": Vector2(0.0, -17.0), "type": DestructibleCamp.StructureType.WATCHTOWER, "yaw": 0.0},
				{"pos": Vector2(0.0, 17.0), "type": DestructibleCamp.StructureType.TENT_CAMP, "yaw": 180.0}
			]
		BiomeId.WAR_CAMP, BiomeId.CASTLE_BASTION, BiomeId.THRONE_COURT:
			return [
				{"pos": Vector2(-12.0, -11.0), "type": DestructibleCamp.StructureType.WATCHTOWER, "yaw": 45.0},
				{"pos": Vector2(12.0, -11.0), "type": DestructibleCamp.StructureType.WATCHTOWER, "yaw": -45.0},
				{"pos": Vector2(-12.0, 11.0), "type": DestructibleCamp.StructureType.BARRICADE, "yaw": 135.0},
				{"pos": Vector2(12.0, 11.0), "type": DestructibleCamp.StructureType.BARRICADE, "yaw": -135.0},
				{"pos": Vector2(-18.5, 0.0), "type": DestructibleCamp.StructureType.TENT_CAMP, "yaw": 90.0},
				{"pos": Vector2(18.5, 0.0), "type": DestructibleCamp.StructureType.TENT_CAMP, "yaw": -90.0},
				{"pos": Vector2(0.0, -18.5), "type": DestructibleCamp.StructureType.STONE_WELL, "yaw": 0.0},
				{"pos": Vector2(0.0, 18.5), "type": DestructibleCamp.StructureType.CART, "yaw": 0.0}
			]
		_:
			return [
				{"pos": Vector2(-13.0, -11.0), "type": DestructibleCamp.StructureType.HALF_TIMBER_HOUSE, "yaw": 25.0},
				{"pos": Vector2(13.0, -11.0), "type": DestructibleCamp.StructureType.TENT_CAMP, "yaw": -30.0},
				{"pos": Vector2(-13.0, 12.0), "type": DestructibleCamp.StructureType.BARN, "yaw": 15.0},
				{"pos": Vector2(13.0, 12.0), "type": DestructibleCamp.StructureType.MARKET_STALL, "yaw": -20.0},
				{"pos": Vector2(-18.5, 0.0), "type": DestructibleCamp.StructureType.CART, "yaw": 80.0},
				{"pos": Vector2(18.5, 0.0), "type": DestructibleCamp.StructureType.BARRICADE, "yaw": -90.0},
				{"pos": Vector2(0.0, 17.5), "type": DestructibleCamp.StructureType.STONE_WELL, "yaw": 0.0}
			]

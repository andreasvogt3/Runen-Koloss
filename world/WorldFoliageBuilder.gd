class_name WorldFoliageBuilder
extends Node3D

## Prozeduraler MultiMesh-Vegetations- und Fels-Generator fuer die 320m-x-320m-Welt.
## Erzeugt Grashalme, Wildblumen/Buesche, stilisierte Kiefern-/Eichenwaelder und Felsen
## ueber wenige gecachte ArrayMeshes und MultiMeshInstance3D-Draw-Calls.

const WORLD_MIN_GRASS: int = 2800
const WORLD_MAX_GRASS: int = 3800
const WORLD_MIN_SHRUBS: int = 420
const WORLD_MAX_SHRUBS: int = 580
const WORLD_MIN_TREES: int = 360
const WORLD_MAX_TREES: int = 520
const WORLD_MIN_ROCKS: int = 320
const WORLD_MAX_ROCKS: int = 420

const GRASS_SCATTER_EXTENT: float = 148.0
const SHRUB_SCATTER_EXTENT: float = 146.0
const OUTER_FOREST_MIN: float = 136.0
const OUTER_FOREST_MAX: float = 158.0
const ROCK_SCATTER_EXTENT: float = 155.0
const GRASS_SHADER_PATH: String = "res://shaders/stylized_grass.gdshader"

static var _grass_clump_mesh: ArrayMesh = null
static var _shrub_tuft_mesh: ArrayMesh = null
static var _pine_trunk_mesh: ArrayMesh = null
static var _pine_canopy_mesh: ArrayMesh = null
static var _oak_trunk_mesh: ArrayMesh = null
static var _oak_canopy_mesh: ArrayMesh = null
static var _rock_prism_mesh: PrismMesh = null
static var _rock_sphere_mesh: SphereMesh = null

static var _grass_shader: Shader = null
static var _grass_materials: Dictionary = {}
static var _shrub_materials: Dictionary = {}
static var _tree_canopy_materials: Dictionary = {}
static var _rock_material: StandardMaterial3D = null
static var _last_player_pos: Vector3 = Vector3.ZERO

var _foliage_root: Node3D = null
var _total_instance_count: int = 0


func populate_world(
	parent: Node3D,
	biome_id: int,
	height_fn: Callable,
	splat_fn: Callable,
	playable_half: float,
	clear_fn: Callable
) -> void:
	if parent == null or not is_instance_valid(parent):
		return

	if _foliage_root != null and is_instance_valid(_foliage_root):
		_foliage_root.queue_free()

	_foliage_root = Node3D.new()
	_foliage_root.name = "WorldFoliage"
	parent.add_child(_foliage_root)
	_total_instance_count = 0

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 0x524B464F + biome_id * 1009

	_build_grass_layer(biome_id, height_fn, splat_fn, rng)
	_build_shrub_layer(biome_id, height_fn, splat_fn, rng)
	_build_forest_layer(biome_id, height_fn, splat_fn, playable_half, clear_fn, rng)
	_build_rock_layer(biome_id, height_fn, splat_fn, playable_half, clear_fn, rng)


func update_player_pos(pos: Vector3) -> void:
	_last_player_pos = pos
	for raw_mat: Variant in _grass_materials.values():
		if is_instance_valid(raw_mat):
			var mat: ShaderMaterial = raw_mat as ShaderMaterial
			if mat != null:
				mat.set_shader_parameter("player_pos", pos)
	for raw_mat: Variant in _shrub_materials.values():
		if is_instance_valid(raw_mat):
			var mat: ShaderMaterial = raw_mat as ShaderMaterial
			if mat != null:
				mat.set_shader_parameter("player_pos", pos)


func get_total_instance_count() -> int:
	return _total_instance_count


static func clear_cache() -> void:
	_grass_clump_mesh = null
	_shrub_tuft_mesh = null
	_pine_trunk_mesh = null
	_pine_canopy_mesh = null
	_oak_trunk_mesh = null
	_oak_canopy_mesh = null
	_rock_prism_mesh = null
	_rock_sphere_mesh = null
	_grass_shader = null
	_grass_materials.clear()
	_shrub_materials.clear()
	_tree_canopy_materials.clear()
	_rock_material = null
	_last_player_pos = Vector3.ZERO


func _build_grass_layer(
	biome_id: int,
	height_fn: Callable,
	splat_fn: Callable,
	rng: RandomNumberGenerator
) -> void:
	var target_count: int = _get_grass_target_count(biome_id)
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	transforms.resize(target_count)
	colors.resize(target_count)

	var placed: int = 0
	var attempts: int = 0
	var max_attempts: int = target_count * 8
	var is_wheat: bool = (biome_id == 7)

	while placed < target_count and attempts < max_attempts:
		attempts += 1
		var x: float = rng.randf_range(-GRASS_SCATTER_EXTENT, GRASS_SCATTER_EXTENT)
		var z: float = rng.randf_range(-GRASS_SCATTER_EXTENT, GRASS_SCATTER_EXTENT)

		if Vector2(x, z).length() < 7.5:
			continue

		var splat: Color = _sample_splat(splat_fn, x, z)
		var road_w: float = splat.r
		var rock_w: float = splat.g
		var mud_w: float = splat.b

		if road_w > 0.28 or rock_w > 0.45:
			continue

		var gy: float = _sample_height(height_fn, x, z)
		if biome_id == 2 and (mud_w > 0.42 or gy < -0.14):
			continue
		if mud_w > 0.78:
			continue

		var yaw: float = rng.randf_range(0.0, TAU)
		var tilt_x: float = rng.randf_range(-0.08, 0.08)
		var tilt_z: float = rng.randf_range(-0.08, 0.08)
		var scale_xz: float = rng.randf_range(0.84, 1.28)
		var scale_y: float = rng.randf_range(1.02, 1.44) if is_wheat else rng.randf_range(0.76, 1.24)

		var basis: Basis = Basis.from_euler(Vector3(tilt_x, yaw, tilt_z)).scaled(Vector3(scale_xz, scale_y, scale_xz))
		transforms[placed] = Transform3D(basis, Vector3(x, gy - 0.03, z))

		var shade: float = rng.randf_range(0.82, 1.14)
		var warmth: float = rng.randf_range(-0.05, 0.06)
		colors[placed] = Color(
			clampf(shade + warmth, 0.55, 1.22),
			clampf(shade, 0.55, 1.20),
			clampf(shade - warmth * 0.6, 0.50, 1.18),
			1.0
		)
		placed += 1

	if placed <= 0:
		return

	transforms.resize(placed)
	colors.resize(placed)

	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _get_grass_clump_mesh()
	mm.instance_count = placed
	for i: int in range(placed):
		mm.set_instance_transform(i, transforms[i])
		mm.set_instance_color(i, colors[i])

	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "GrassMultiMesh"
	mmi.multimesh = mm
	mmi.material_override = _get_grass_material(biome_id)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_foliage_root.add_child(mmi)
	_total_instance_count += placed


func _build_shrub_layer(
	biome_id: int,
	height_fn: Callable,
	splat_fn: Callable,
	rng: RandomNumberGenerator
) -> void:
	var target_count: int = _get_shrub_target_count(biome_id)
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	transforms.resize(target_count)
	colors.resize(target_count)

	var placed: int = 0
	var attempts: int = 0
	var max_attempts: int = target_count * 9

	while placed < target_count and attempts < max_attempts:
		attempts += 1
		var x: float = rng.randf_range(-SHRUB_SCATTER_EXTENT, SHRUB_SCATTER_EXTENT)
		var z: float = rng.randf_range(-SHRUB_SCATTER_EXTENT, SHRUB_SCATTER_EXTENT)

		if Vector2(x, z).length() < 8.5:
			continue

		var splat: Color = _sample_splat(splat_fn, x, z)
		var road_w: float = splat.r
		var rock_w: float = splat.g
		var mud_w: float = splat.b

		if road_w > 0.24 or rock_w > 0.40:
			continue

		var gy: float = _sample_height(height_fn, x, z)
		if biome_id == 2 and (mud_w > 0.38 or gy < -0.12):
			continue
		if mud_w > 0.72:
			continue

		var yaw: float = rng.randf_range(0.0, TAU)
		var scale_xz: float = rng.randf_range(0.75, 1.35)
		var scale_y: float = rng.randf_range(0.70, 1.25)
		var basis: Basis = Basis(Vector3.UP, yaw).scaled(Vector3(scale_xz, scale_y, scale_xz))
		transforms[placed] = Transform3D(basis, Vector3(x, gy - 0.02, z))
		colors[placed] = _pick_shrub_tint(biome_id, rng)
		placed += 1

	if placed <= 0:
		return

	transforms.resize(placed)
	colors.resize(placed)

	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _get_shrub_tuft_mesh()
	mm.instance_count = placed
	for i: int in range(placed):
		mm.set_instance_transform(i, transforms[i])
		mm.set_instance_color(i, colors[i])

	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "ShrubWildflowerMultiMesh"
	mmi.multimesh = mm
	mmi.material_override = _get_shrub_material(biome_id)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_foliage_root.add_child(mmi)
	_total_instance_count += placed


func _build_forest_layer(
	biome_id: int,
	height_fn: Callable,
	splat_fn: Callable,
	playable_half: float,
	clear_fn: Callable,
	rng: RandomNumberGenerator
) -> void:
	var target_total: int = _get_tree_target_count(biome_id)
	var inner_target: int = _get_inner_tree_target(biome_id)
	var pine_ratio: float = _get_pine_ratio(biome_id)

	var pine_transforms: Array[Transform3D] = []
	var pine_colors: Array[Color] = []
	var oak_transforms: Array[Transform3D] = []
	var oak_colors: Array[Color] = []
	var spatial_grid: Dictionary = {}

	var inner_limit: float = maxf(playable_half, 10.0)
	var outer_min: float = maxf(playable_half + 2.0, OUTER_FOREST_MIN)
	var outer_max: float = maxf(outer_min + 12.0, OUTER_FOREST_MAX)

	# 1. Innere Waldtaschen (nur abseits von Strassen und wo clear_fn es erlaubt)
	var inner_placed: int = 0
	var grove_attempts: int = 0
	var max_grove_attempts: int = 96

	while inner_placed < inner_target and grove_attempts < max_grove_attempts:
		grove_attempts += 1
		var cx: float = rng.randf_range(-(inner_limit - 8.0), inner_limit - 8.0)
		var cz: float = rng.randf_range(-(inner_limit - 8.0), inner_limit - 8.0)
		var center_splat: Color = _sample_splat(splat_fn, cx, cz)
		if center_splat.r >= 0.08 or center_splat.g > 0.34:
			continue
		if not _is_clear_pos(clear_fn, Vector2(cx, cz), 22.0, 2.2):
			continue

		var pocket_size: int = rng.randi_range(3, 7)
		var pocket_tries: int = 0
		var pocket_added: int = 0
		while pocket_added < pocket_size and pocket_tries < pocket_size * 5 and inner_placed < inner_target:
			pocket_tries += 1
			var angle: float = rng.randf_range(0.0, TAU)
			var rad: float = rng.randf_range(0.0, 10.5)
			var tx: float = cx + cos(angle) * rad
			var tz: float = cz + sin(angle) * rad
			if maxf(absf(tx), absf(tz)) >= inner_limit:
				continue

			var splat: Color = _sample_splat(splat_fn, tx, tz)
			if splat.r >= 0.08 or splat.g > 0.36:
				continue

			var gy: float = _sample_height(height_fn, tx, tz)
			if biome_id == 2 and (splat.b > 0.36 or gy < -0.10):
				continue
			if not _is_clear_pos(clear_fn, Vector2(tx, tz), 22.0, 2.2):
				continue
			if not _check_and_register_spacing(spatial_grid, Vector2(tx, tz), 3.6):
				continue

			var tree_scale: float = rng.randf_range(0.86, 1.24)
			var t_xform: Transform3D = _make_tree_transform(tx, gy, tz, tree_scale, rng)
			var c_tint: Color = _make_canopy_tint(rng)
			if rng.randf() < pine_ratio:
				pine_transforms.append(t_xform)
				pine_colors.append(c_tint)
			else:
				oak_transforms.append(t_xform)
				oak_colors.append(c_tint)

			inner_placed += 1
			pocket_added += 1

	# 2. Dichter, organisch geschwungener Aussenwald-Guertel (ca. 136..158m)
	var outer_target: int = maxi(target_total - inner_placed, 0)
	var outer_placed: int = 0
	var outer_attempts: int = 0
	var max_outer_attempts: int = outer_target * 14

	while outer_placed < outer_target and outer_attempts < max_outer_attempts:
		outer_attempts += 1
		var side: int = rng.randi_range(0, 3)
		var along: float = rng.randf_range(-outer_max, outer_max)
		var wave_angle: float = along * 0.065
		var organic_min: float = maxf(
			inner_limit + 1.5,
			outer_min + sin(wave_angle * 2.1) * 1.8 + cos(wave_angle * 3.7) * 1.1
		)
		var depth_t: float = pow(rng.randf(), 0.85)
		var depth: float = lerpf(organic_min, outer_max, depth_t)

		var tx: float = along
		var tz: float = -depth
		match side:
			0:
				tx = along
				tz = -depth
			1:
				tx = along
				tz = depth
			2:
				tx = -depth
				tz = along
			_:
				tx = depth
				tz = along

		if maxf(absf(tx), absf(tz)) < inner_limit + 1.2:
			continue

		var splat: Color = _sample_splat(splat_fn, tx, tz)
		if splat.r > 0.30 or splat.g > 0.56:
			continue

		var gy: float = _sample_height(height_fn, tx, tz)
		if biome_id == 2 and (splat.b > 0.44 or gy < -0.12):
			continue
		if not _check_and_register_spacing(spatial_grid, Vector2(tx, tz), 3.3):
			continue

		var depth_scale: float = lerpf(0.92, 1.38, depth_t)
		var tree_scale: float = depth_scale * rng.randf_range(0.90, 1.15)
		var t_xform: Transform3D = _make_tree_transform(tx, gy, tz, tree_scale, rng)
		var c_tint: Color = _make_canopy_tint(rng)
		if rng.randf() < pine_ratio:
			pine_transforms.append(t_xform)
			pine_colors.append(c_tint)
		else:
			oak_transforms.append(t_xform)
			oak_colors.append(c_tint)
		outer_placed += 1

	var trunk_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)

	if not pine_transforms.is_empty():
		var pine_canopy_mat: StandardMaterial3D = _get_tree_canopy_material(biome_id, true)
		_spawn_tree_style_multimeshes(
			"Pine",
			_get_pine_trunk_mesh(),
			_get_pine_canopy_mesh(),
			trunk_mat,
			pine_canopy_mat,
			pine_transforms,
			pine_colors
		)

	if not oak_transforms.is_empty():
		var oak_canopy_mat: StandardMaterial3D = _get_tree_canopy_material(biome_id, false)
		_spawn_tree_style_multimeshes(
			"Oak",
			_get_oak_trunk_mesh(),
			_get_oak_canopy_mesh(),
			trunk_mat,
			oak_canopy_mat,
			oak_transforms,
			oak_colors
		)


func _spawn_tree_style_multimeshes(
	style_name: String,
	trunk_mesh: ArrayMesh,
	canopy_mesh: ArrayMesh,
	trunk_mat: Material,
	canopy_mat: Material,
	transforms: Array[Transform3D],
	colors: Array[Color]
) -> void:
	var count: int = transforms.size()
	if count <= 0:
		return

	var trunk_mm: MultiMesh = MultiMesh.new()
	trunk_mm.transform_format = MultiMesh.TRANSFORM_3D
	trunk_mm.use_colors = false
	trunk_mm.mesh = trunk_mesh
	trunk_mm.instance_count = count

	var canopy_mm: MultiMesh = MultiMesh.new()
	canopy_mm.transform_format = MultiMesh.TRANSFORM_3D
	canopy_mm.use_colors = true
	canopy_mm.mesh = canopy_mesh
	canopy_mm.instance_count = count

	for i: int in range(count):
		trunk_mm.set_instance_transform(i, transforms[i])
		canopy_mm.set_instance_transform(i, transforms[i])
		canopy_mm.set_instance_color(i, colors[i])

	var trunk_mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	trunk_mmi.name = "%sTrunksMultiMesh" % style_name
	trunk_mmi.multimesh = trunk_mm
	trunk_mmi.material_override = trunk_mat
	trunk_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_foliage_root.add_child(trunk_mmi)

	var canopy_mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	canopy_mmi.name = "%sCanopiesMultiMesh" % style_name
	canopy_mmi.multimesh = canopy_mm
	canopy_mmi.material_override = canopy_mat
	canopy_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_foliage_root.add_child(canopy_mmi)

	_total_instance_count += count * 2


func _build_rock_layer(
	biome_id: int,
	height_fn: Callable,
	splat_fn: Callable,
	playable_half: float,
	clear_fn: Callable,
	rng: RandomNumberGenerator
) -> void:
	var target_count: int = _get_rock_target_count(biome_id)
	var prism_transforms: Array[Transform3D] = []
	var prism_colors: Array[Color] = []
	var sphere_transforms: Array[Transform3D] = []
	var sphere_colors: Array[Color] = []

	var placed: int = 0
	var attempts: int = 0
	var max_attempts: int = target_count * 16
	var inner_limit: float = maxf(playable_half, 10.0)

	while placed < target_count and attempts < max_attempts:
		attempts += 1
		var x: float = rng.randf_range(-ROCK_SCATTER_EXTENT, ROCK_SCATTER_EXTENT)
		var z: float = rng.randf_range(-ROCK_SCATTER_EXTENT, ROCK_SCATTER_EXTENT)
		var dist_center: float = Vector2(x, z).length()
		if dist_center < 9.5:
			continue

		var splat: Color = _sample_splat(splat_fn, x, z)
		var road_w: float = splat.r
		var rock_w: float = splat.g
		var mud_w: float = splat.b

		if road_w > 0.16:
			continue

		var max_coord: float = maxf(absf(x), absf(z))
		var is_foothill: bool = max_coord >= (inner_limit - 5.0)
		var is_slope: bool = rock_w > 0.20
		var is_riverbank: bool = (biome_id == 2) and (mud_w > 0.10 and mud_w < 0.48)
		var relax_phase: bool = attempts > (target_count * 8)

		if not is_foothill and not is_slope and not is_riverbank:
			if not relax_phase or rng.randf() > 0.22:
				continue

		var gy: float = _sample_height(height_fn, x, z)
		if biome_id == 2 and gy < -0.22:
			continue

		var is_boulder: bool = rng.randf() < (0.48 if (is_foothill or is_slope) else 0.28)
		var base_scale: float = rng.randf_range(0.85, 1.85) if is_boulder else rng.randf_range(0.32, 0.72)

		if max_coord < inner_limit:
			if is_boulder and not _is_clear_pos(clear_fn, Vector2(x, z), 14.0, 1.4):
				continue
			if not is_boulder and not _is_clear_pos(clear_fn, Vector2(x, z), 10.0, 0.7):
				continue

		var euler: Vector3 = Vector3(
			rng.randf_range(-0.45, 0.45),
			rng.randf_range(0.0, TAU),
			rng.randf_range(-0.45, 0.45)
		)
		var squash: Vector3 = Vector3(
			base_scale * rng.randf_range(0.85, 1.28),
			base_scale * rng.randf_range(0.62, 1.05),
			base_scale * rng.randf_range(0.85, 1.28)
		)
		var sink_y: float = gy - (0.14 * squash.y)
		var xform: Transform3D = Transform3D(Basis.from_euler(euler).scaled(squash), Vector3(x, sink_y, z))

		var stone_val: float = rng.randf_range(0.72, 1.08)
		var tint: Color = Color(
			stone_val * rng.randf_range(0.95, 1.04),
			stone_val * rng.randf_range(0.95, 1.02),
			stone_val * rng.randf_range(0.94, 1.06),
			1.0
		)
		if is_boulder:
			prism_transforms.append(xform)
			prism_colors.append(tint)
		else:
			sphere_transforms.append(xform)
			sphere_colors.append(tint)
		placed += 1

	var rock_mat: StandardMaterial3D = _get_rock_material()

	if not prism_transforms.is_empty():
		var prism_mm: MultiMesh = MultiMesh.new()
		prism_mm.transform_format = MultiMesh.TRANSFORM_3D
		prism_mm.use_colors = true
		prism_mm.mesh = _get_rock_prism_mesh()
		prism_mm.instance_count = prism_transforms.size()
		for i: int in range(prism_transforms.size()):
			prism_mm.set_instance_transform(i, prism_transforms[i])
			prism_mm.set_instance_color(i, prism_colors[i])

		var prism_mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		prism_mmi.name = "RockBouldersMultiMesh"
		prism_mmi.multimesh = prism_mm
		prism_mmi.material_override = rock_mat
		prism_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_foliage_root.add_child(prism_mmi)
		_total_instance_count += prism_transforms.size()

	if not sphere_transforms.is_empty():
		var sphere_mm: MultiMesh = MultiMesh.new()
		sphere_mm.transform_format = MultiMesh.TRANSFORM_3D
		sphere_mm.use_colors = true
		sphere_mm.mesh = _get_rock_sphere_mesh()
		sphere_mm.instance_count = sphere_transforms.size()
		for i: int in range(sphere_transforms.size()):
			sphere_mm.set_instance_transform(i, sphere_transforms[i])
			sphere_mm.set_instance_color(i, sphere_colors[i])

		var sphere_mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		sphere_mmi.name = "RockPebblesMultiMesh"
		sphere_mmi.multimesh = sphere_mm
		sphere_mmi.material_override = rock_mat
		sphere_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_foliage_root.add_child(sphere_mmi)
		_total_instance_count += sphere_transforms.size()


static func _sample_height(height_fn: Callable, x: float, z: float) -> float:
	if not height_fn.is_valid():
		return 0.0
	var raw_h: Variant = height_fn.call(x, z)
	if raw_h is float or raw_h is int:
		return float(raw_h)
	return 0.0


static func _sample_splat(splat_fn: Callable, x: float, z: float) -> Color:
	if not splat_fn.is_valid():
		return Color(0.0, 0.0, 0.0, 1.0)
	var raw_c: Variant = splat_fn.call(x, z)
	if raw_c is Color:
		return raw_c as Color
	return Color(0.0, 0.0, 0.0, 1.0)


static func _is_clear_pos(clear_fn: Callable, pos: Vector2, min_center_dist: float, obj_radius: float) -> bool:
	if not clear_fn.is_valid():
		return true
	var raw_res: Variant = clear_fn.call(pos, min_center_dist, obj_radius)
	if raw_res is bool:
		return raw_res as bool
	return true


static func _check_and_register_spacing(grid: Dictionary, pos: Vector2, min_dist: float) -> bool:
	var cell_size: float = maxf(min_dist, 1.0)
	var cx: int = int(floorf(pos.x / cell_size))
	var cz: int = int(floorf(pos.y / cell_size))
	var min_dist_sq: float = min_dist * min_dist

	for dx: int in range(-1, 2):
		for dz: int in range(-1, 2):
			var key: Vector2i = Vector2i(cx + dx, cz + dz)
			if not grid.has(key):
				continue
			var raw_list: Variant = grid[key]
			if raw_list is Array:
				var bucket: Array = raw_list as Array
				for raw_pt: Variant in bucket:
					if raw_pt is Vector2:
						var existing: Vector2 = raw_pt as Vector2
						if pos.distance_squared_to(existing) < min_dist_sq:
							return false

	var self_key: Vector2i = Vector2i(cx, cz)
	if not grid.has(self_key):
		var new_bucket: Array[Vector2] = []
		grid[self_key] = new_bucket
	var target_bucket: Variant = grid[self_key]
	if target_bucket is Array:
		var typed_bucket: Array = target_bucket as Array
		typed_bucket.append(pos)
	return true


static func _make_tree_transform(x: float, gy: float, z: float, scale_factor: float, rng: RandomNumberGenerator) -> Transform3D:
	var yaw: float = rng.randf_range(0.0, TAU)
	var tilt_x: float = rng.randf_range(-0.04, 0.04)
	var tilt_z: float = rng.randf_range(-0.04, 0.04)
	var height_var: float = scale_factor * rng.randf_range(0.92, 1.12)
	var basis: Basis = Basis.from_euler(Vector3(tilt_x, yaw, tilt_z)).scaled(Vector3(scale_factor, height_var, scale_factor))
	return Transform3D(basis, Vector3(x, gy - 0.14, z))


static func _make_canopy_tint(rng: RandomNumberGenerator) -> Color:
	var shade: float = rng.randf_range(0.84, 1.14)
	var warm: float = rng.randf_range(-0.04, 0.05)
	return Color(
		clampf(shade + warm, 0.65, 1.20),
		clampf(shade, 0.65, 1.20),
		clampf(shade - warm * 0.5, 0.60, 1.16),
		1.0
	)


static func _pick_shrub_tint(biome_id: int, rng: RandomNumberGenerator) -> Color:
	var brightness: float = rng.randf_range(0.84, 1.16)
	match biome_id:
		0, 1:
			if rng.randf() < 0.45:
				return Color(1.08 * brightness, 0.96 * brightness, 0.52 * brightness, 1.0)
			return Color(0.86 * brightness, 1.02 * brightness, 0.78 * brightness, 1.0)
		2:
			if rng.randf() < 0.35:
				return Color(0.82 * brightness, 0.96 * brightness, 1.14 * brightness, 1.0)
			return Color(0.84 * brightness, 1.04 * brightness, 0.86 * brightness, 1.0)
		3, 5:
			return Color(0.76 * brightness, 0.98 * brightness, 0.80 * brightness, 1.0)
		7:
			if rng.randf() < 0.40:
				return Color(1.05 * brightness, 0.62 * brightness, 0.35 * brightness, 1.0)
			return Color(0.92 * brightness, 0.78 * brightness, 0.46 * brightness, 1.0)
		4, 9:
			return Color(0.94 * brightness, 0.86 * brightness, 0.74 * brightness, 1.0)
		_:
			return Color(0.88 * brightness, 0.96 * brightness, 0.76 * brightness, 1.0)


static func _get_grass_target_count(biome_id: int) -> int:
	var count: int = 3300
	match biome_id:
		7:
			count = 3750
		3:
			count = 3600
		0, 1, 2:
			count = 3500
		5, 6, 8:
			count = 3200
		4, 9:
			count = 2900
		_:
			count = 3300
	return clampi(count, WORLD_MIN_GRASS, WORLD_MAX_GRASS)


static func _get_shrub_target_count(biome_id: int) -> int:
	var count: int = 490
	match biome_id:
		0, 2, 3:
			count = 545
		1, 5, 8:
			count = 495
		6, 7:
			count = 460
		4, 9:
			count = 435
		_:
			count = 490
	return clampi(count, WORLD_MIN_SHRUBS, WORLD_MAX_SHRUBS)


static func _get_tree_target_count(biome_id: int) -> int:
	var count: int = 420
	match biome_id:
		3:
			count = 505
		0, 2, 5:
			count = 445
		1, 6, 8:
			count = 405
		4, 7, 9:
			count = 375
		_:
			count = 420
	return clampi(count, WORLD_MIN_TREES, WORLD_MAX_TREES)


static func _get_inner_tree_target(biome_id: int) -> int:
	match biome_id:
		3:
			return 125
		0, 2, 5:
			return 78
		1, 6, 8:
			return 54
		4, 7, 9:
			return 38
		_:
			return 64


static func _get_pine_ratio(biome_id: int) -> float:
	match biome_id:
		3:
			return 0.78
		4, 8, 9:
			return 0.62
		6, 7:
			return 0.56
		_:
			return 0.48


static func _get_rock_target_count(biome_id: int) -> int:
	var count: int = 350
	match biome_id:
		4:
			count = 410
		2, 5, 8:
			count = 375
		_:
			count = 340
	return clampi(count, WORLD_MIN_ROCKS, WORLD_MAX_ROCKS)


static func _get_grass_shader() -> Shader:
	if _grass_shader != null and is_instance_valid(_grass_shader):
		return _grass_shader
	var loaded: Resource = load(GRASS_SHADER_PATH)
	if is_instance_valid(loaded):
		var sh: Shader = loaded as Shader
		if sh != null:
			_grass_shader = sh
	return _grass_shader


static func _get_grass_material(biome_id: int) -> ShaderMaterial:
	if _grass_materials.has(biome_id):
		var raw_cached: Variant = _grass_materials[biome_id]
		if is_instance_valid(raw_cached):
			var cached: ShaderMaterial = raw_cached as ShaderMaterial
			if cached != null:
				return cached

	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = _get_grass_shader()
	var base_c: Color = Color(0.18, 0.34, 0.13, 1.0)
	var tip_c: Color = Color(0.48, 0.64, 0.24, 1.0)
	var wind_str: float = 0.24
	var wind_spd: float = 1.85

	match biome_id:
		0, 1:
			base_c = Color(0.18, 0.34, 0.13, 1.0)
			tip_c = Color(0.48, 0.64, 0.24, 1.0)
			wind_str = 0.24
			wind_spd = 1.85
		2:
			base_c = Color(0.15, 0.32, 0.15, 1.0)
			tip_c = Color(0.40, 0.59, 0.27, 1.0)
			wind_str = 0.26
			wind_spd = 1.95
		3:
			base_c = Color(0.10, 0.23, 0.14, 1.0)
			tip_c = Color(0.28, 0.45, 0.26, 1.0)
			wind_str = 0.19
			wind_spd = 1.45
		4:
			base_c = Color(0.25, 0.25, 0.16, 1.0)
			tip_c = Color(0.47, 0.44, 0.28, 1.0)
			wind_str = 0.20
			wind_spd = 1.70
		5:
			base_c = Color(0.16, 0.28, 0.16, 1.0)
			tip_c = Color(0.38, 0.50, 0.29, 1.0)
			wind_str = 0.21
			wind_spd = 1.65
		6:
			base_c = Color(0.21, 0.29, 0.14, 1.0)
			tip_c = Color(0.45, 0.52, 0.24, 1.0)
			wind_str = 0.24
			wind_spd = 1.90
		7:
			base_c = Color(0.42, 0.30, 0.09, 1.0)
			tip_c = Color(0.84, 0.68, 0.22, 1.0)
			wind_str = 0.32
			wind_spd = 2.25
		8:
			base_c = Color(0.16, 0.30, 0.14, 1.0)
			tip_c = Color(0.38, 0.54, 0.24, 1.0)
			wind_str = 0.23
			wind_spd = 1.85
		9:
			base_c = Color(0.23, 0.24, 0.17, 1.0)
			tip_c = Color(0.45, 0.42, 0.29, 1.0)
			wind_str = 0.18
			wind_spd = 1.60

	mat.set_shader_parameter("base_color", base_c)
	mat.set_shader_parameter("tip_color", tip_c)
	mat.set_shader_parameter("wind_strength", wind_str)
	mat.set_shader_parameter("wind_speed", wind_spd)
	mat.set_shader_parameter("push_radius", 2.8)
	mat.set_shader_parameter("player_pos", _last_player_pos)

	_grass_materials[biome_id] = mat
	return mat


static func _get_shrub_material(biome_id: int) -> ShaderMaterial:
	if _shrub_materials.has(biome_id):
		var raw_cached: Variant = _shrub_materials[biome_id]
		if is_instance_valid(raw_cached):
			var cached: ShaderMaterial = raw_cached as ShaderMaterial
			if cached != null:
				return cached

	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = _get_grass_shader()
	var base_c: Color = Color(0.16, 0.30, 0.13, 1.0)
	var tip_c: Color = Color(0.56, 0.64, 0.26, 1.0)
	var wind_str: float = 0.11

	match biome_id:
		0, 1:
			base_c = Color(0.17, 0.31, 0.13, 1.0)
			tip_c = Color(0.68, 0.64, 0.24, 1.0)
			wind_str = 0.11
		2:
			base_c = Color(0.14, 0.29, 0.15, 1.0)
			tip_c = Color(0.42, 0.60, 0.36, 1.0)
			wind_str = 0.12
		3, 5:
			base_c = Color(0.11, 0.22, 0.14, 1.0)
			tip_c = Color(0.28, 0.46, 0.27, 1.0)
			wind_str = 0.09
		7:
			base_c = Color(0.26, 0.18, 0.10, 1.0)
			tip_c = Color(0.64, 0.36, 0.14, 1.0)
			wind_str = 0.13
		4, 9:
			base_c = Color(0.22, 0.21, 0.15, 1.0)
			tip_c = Color(0.50, 0.42, 0.30, 1.0)
			wind_str = 0.10
		_:
			base_c = Color(0.18, 0.28, 0.14, 1.0)
			tip_c = Color(0.48, 0.54, 0.26, 1.0)
			wind_str = 0.11

	mat.set_shader_parameter("base_color", base_c)
	mat.set_shader_parameter("tip_color", tip_c)
	mat.set_shader_parameter("wind_strength", wind_str)
	mat.set_shader_parameter("wind_speed", 1.55)
	mat.set_shader_parameter("push_radius", 2.4)
	mat.set_shader_parameter("player_pos", _last_player_pos)

	_shrub_materials[biome_id] = mat
	return mat


static func _get_tree_canopy_material(biome_id: int, is_pine: bool) -> StandardMaterial3D:
	var key: String = "%d_%s" % [biome_id, "pine" if is_pine else "oak"]
	if _tree_canopy_materials.has(key):
		var raw_cached: Variant = _tree_canopy_materials[key]
		if is_instance_valid(raw_cached):
			var cached: StandardMaterial3D = raw_cached as StandardMaterial3D
			if cached != null:
				return cached

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.roughness = 0.90
	mat.metallic = 0.0
	mat.vertex_color_use_as_albedo = true

	var col: Color = Color(0.18, 0.34, 0.17, 1.0) if is_pine else Color(0.28, 0.43, 0.20, 1.0)
	match biome_id:
		3:
			col = Color(0.13, 0.26, 0.17, 1.0) if is_pine else Color(0.19, 0.33, 0.20, 1.0)
		4, 9:
			col = Color(0.20, 0.29, 0.18, 1.0) if is_pine else Color(0.32, 0.36, 0.22, 1.0)
		7:
			col = Color(0.24, 0.28, 0.14, 1.0) if is_pine else Color(0.42, 0.34, 0.15, 1.0)
		5:
			col = Color(0.16, 0.30, 0.18, 1.0) if is_pine else Color(0.24, 0.38, 0.22, 1.0)
		2:
			col = Color(0.16, 0.33, 0.19, 1.0) if is_pine else Color(0.26, 0.44, 0.23, 1.0)

	mat.albedo_color = col
	_tree_canopy_materials[key] = mat
	return mat


static func _get_rock_material() -> StandardMaterial3D:
	if _rock_material != null and is_instance_valid(_rock_material):
		return _rock_material
	var base: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)
	var dup_res: Resource = base.duplicate()
	if is_instance_valid(dup_res):
		var dup_mat: StandardMaterial3D = dup_res as StandardMaterial3D
		if dup_mat != null:
			dup_mat.vertex_color_use_as_albedo = true
			_rock_material = dup_mat
			return _rock_material
	var fallback: StandardMaterial3D = StandardMaterial3D.new()
	fallback.albedo_color = Color(0.52, 0.54, 0.56, 1.0)
	fallback.roughness = 0.94
	fallback.vertex_color_use_as_albedo = true
	_rock_material = fallback
	return _rock_material


static func _get_grass_clump_mesh() -> ArrayMesh:
	if _grass_clump_mesh != null and is_instance_valid(_grass_clump_mesh):
		return _grass_clump_mesh

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var blade_angles: Array[float] = [0.0, TAU / 3.0, (2.0 * TAU) / 3.0]
	var blade_heights: Array[float] = [0.86, 0.78, 0.82]

	for b_idx: int in range(3):
		var ang: float = blade_angles[b_idx]
		var h_tip: float = blade_heights[b_idx]
		var rot: Basis = Basis(Vector3.UP, ang)
		var off: Vector3 = rot * Vector3(0.0, 0.0, 0.045)

		var p_bl: Vector3 = rot * Vector3(-0.095, 0.0, 0.0) + off
		var p_br: Vector3 = rot * Vector3(0.095, 0.0, 0.0) + off
		var p_ml: Vector3 = rot * Vector3(-0.062, h_tip * 0.48, 0.045) + off
		var p_mr: Vector3 = rot * Vector3(0.062, h_tip * 0.48, 0.045) + off
		var p_tip: Vector3 = rot * Vector3(0.0, h_tip, 0.125) + off

		_add_double_tri_face(st, p_bl, p_br, p_mr, Vector3.UP)
		_add_double_tri_face(st, p_bl, p_mr, p_ml, Vector3.UP)
		_add_double_tri_face(st, p_ml, p_mr, p_tip, Vector3.UP)

	_grass_clump_mesh = st.commit()
	return _grass_clump_mesh


static func _get_shrub_tuft_mesh() -> ArrayMesh:
	if _shrub_tuft_mesh != null and is_instance_valid(_shrub_tuft_mesh):
		return _shrub_tuft_mesh

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var frond_count: int = 5
	for i: int in range(frond_count):
		var ang: float = float(i) * (TAU / float(frond_count))
		var rot: Basis = Basis(Vector3.UP, ang)
		var p_bl: Vector3 = rot * Vector3(-0.08, 0.0, 0.04)
		var p_br: Vector3 = rot * Vector3(0.08, 0.0, 0.04)
		var p_ml: Vector3 = rot * Vector3(-0.15, 0.28, 0.22)
		var p_mr: Vector3 = rot * Vector3(0.15, 0.28, 0.22)
		var p_tip: Vector3 = rot * Vector3(0.0, 0.54, 0.38)

		_add_double_tri_face(st, p_bl, p_br, p_mr, Vector3.UP)
		_add_double_tri_face(st, p_bl, p_mr, p_ml, Vector3.UP)
		_add_double_tri_face(st, p_ml, p_mr, p_tip, Vector3.UP)

	for j: int in range(2):
		var ang2: float = float(j) * PI * 0.5 + 0.35
		var rot2: Basis = Basis(Vector3.UP, ang2)
		var s_bl: Vector3 = rot2 * Vector3(-0.06, 0.0, 0.0)
		var s_br: Vector3 = rot2 * Vector3(0.06, 0.0, 0.0)
		var s_ml: Vector3 = rot2 * Vector3(-0.11, 0.36, 0.03)
		var s_mr: Vector3 = rot2 * Vector3(0.11, 0.36, 0.03)
		var s_tip: Vector3 = rot2 * Vector3(0.0, 0.62, 0.07)
		_add_double_tri_face(st, s_bl, s_br, s_mr, Vector3.UP)
		_add_double_tri_face(st, s_bl, s_mr, s_ml, Vector3.UP)
		_add_double_tri_face(st, s_ml, s_mr, s_tip, Vector3.UP)

	_shrub_tuft_mesh = st.commit()
	return _shrub_tuft_mesh


static func _get_pine_trunk_mesh() -> ArrayMesh:
	if _pine_trunk_mesh != null and is_instance_valid(_pine_trunk_mesh):
		return _pine_trunk_mesh

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_cone_frustum(st, Vector3.ZERO, 0.16, 0.32, 2.35, 7)
	_pine_trunk_mesh = st.commit()
	return _pine_trunk_mesh


static func _get_pine_canopy_mesh() -> ArrayMesh:
	if _pine_canopy_mesh != null and is_instance_valid(_pine_canopy_mesh):
		return _pine_canopy_mesh

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_cone_frustum(st, Vector3(0.0, 1.55, 0.0), 0.18, 1.68, 2.45, 7)
	_append_cone_frustum(st, Vector3(0.0, 3.05, 0.0), 0.14, 1.32, 2.15, 7)
	_append_cone_frustum(st, Vector3(0.0, 4.35, 0.0), 0.04, 0.92, 1.85, 7)
	_pine_canopy_mesh = st.commit()
	return _pine_canopy_mesh


static func _get_oak_trunk_mesh() -> ArrayMesh:
	if _oak_trunk_mesh != null and is_instance_valid(_oak_trunk_mesh):
		return _oak_trunk_mesh

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_cone_frustum(st, Vector3.ZERO, 0.24, 0.42, 2.45, 8)
	_oak_trunk_mesh = st.commit()
	return _oak_trunk_mesh


static func _get_oak_canopy_mesh() -> ArrayMesh:
	if _oak_canopy_mesh != null and is_instance_valid(_oak_canopy_mesh):
		return _oak_canopy_mesh

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_icosphere(st, Vector3(0.0, 3.30, 0.0), Vector3(1.52, 1.28, 1.52))
	_append_icosphere(st, Vector3(0.88, 2.90, 0.46), Vector3(1.06, 0.92, 1.06))
	_append_icosphere(st, Vector3(-0.84, 2.98, -0.42), Vector3(1.02, 0.88, 1.02))
	_oak_canopy_mesh = st.commit()
	return _oak_canopy_mesh


static func _get_rock_prism_mesh() -> PrismMesh:
	if _rock_prism_mesh != null and is_instance_valid(_rock_prism_mesh):
		return _rock_prism_mesh
	var pm: PrismMesh = PrismMesh.new()
	pm.left_to_right = 0.36
	pm.size = Vector3(1.18, 0.88, 1.04)
	pm.subdivide_width = 0
	pm.subdivide_height = 0
	pm.subdivide_depth = 0
	_rock_prism_mesh = pm
	return _rock_prism_mesh


static func _get_rock_sphere_mesh() -> SphereMesh:
	if _rock_sphere_mesh != null and is_instance_valid(_rock_sphere_mesh):
		return _rock_sphere_mesh
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.56
	sm.height = 0.82
	sm.radial_segments = 6
	sm.rings = 3
	_rock_sphere_mesh = sm
	return _rock_sphere_mesh


static func _add_double_tri_face(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	normal: Vector3
) -> void:
	st.set_normal(normal)
	st.set_uv(Vector2(0.0, clampf(a.y, 0.0, 1.0)))
	st.add_vertex(a)
	st.set_normal(normal)
	st.set_uv(Vector2(1.0, clampf(b.y, 0.0, 1.0)))
	st.add_vertex(b)
	st.set_normal(normal)
	st.set_uv(Vector2(0.5, clampf(c.y, 0.0, 1.0)))
	st.add_vertex(c)


static func _add_outward_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ref_center: Vector3) -> void:
	var tri_center: Vector3 = (a + b + c) / 3.0
	var out_dir: Vector3 = (tri_center - ref_center).normalized()
	var cross_n: Vector3 = (b - a).cross(c - a)
	var face_n: Vector3 = cross_n.normalized()
	if face_n.dot(out_dir) < 0.0:
		face_n = -face_n

	# Godot Front-Face ist im Uhrzeigersinn von aussen betrachtet (cross zeigt nach innen)
	if cross_n.dot(face_n) > 0.0:
		var tmp: Vector3 = b
		b = c
		c = tmp

	st.set_normal(face_n)
	st.add_vertex(a)
	st.set_normal(face_n)
	st.add_vertex(b)
	st.set_normal(face_n)
	st.add_vertex(c)


static func _append_cone_frustum(
	st: SurfaceTool,
	base_offset: Vector3,
	top_r: float,
	bot_r: float,
	height: float,
	sides: int
) -> void:
	var mid_center: Vector3 = base_offset + Vector3(0.0, height * 0.45, 0.0)
	var bot_center: Vector3 = base_offset
	var top_center: Vector3 = base_offset + Vector3(0.0, height, 0.0)

	for i: int in range(sides):
		var a0: float = float(i) * (TAU / float(sides))
		var a1: float = float(i + 1) * (TAU / float(sides))
		var c0: float = cos(a0)
		var s0: float = sin(a0)
		var c1: float = cos(a1)
		var s1: float = sin(a1)

		var b0: Vector3 = base_offset + Vector3(c0 * bot_r, 0.0, s0 * bot_r)
		var b1: Vector3 = base_offset + Vector3(c1 * bot_r, 0.0, s1 * bot_r)
		var t0: Vector3 = base_offset + Vector3(c0 * top_r, height, s0 * top_r)
		var t1: Vector3 = base_offset + Vector3(c1 * top_r, height, s1 * top_r)

		_add_outward_tri(st, b0, b1, t1, mid_center)
		_add_outward_tri(st, b0, t1, t0, mid_center)
		_add_outward_tri(st, bot_center, b1, b0, mid_center)
		_add_outward_tri(st, top_center, t0, t1, mid_center)


static func _append_icosphere(st: SurfaceTool, center: Vector3, radii: Vector3) -> void:
	var t: float = (1.0 + sqrt(5.0)) * 0.5
	var raw_verts: Array[Vector3] = [
		Vector3(-1.0, t, 0.0).normalized(),
		Vector3(1.0, t, 0.0).normalized(),
		Vector3(-1.0, -t, 0.0).normalized(),
		Vector3(1.0, -t, 0.0).normalized(),
		Vector3(0.0, -1.0, t).normalized(),
		Vector3(0.0, 1.0, t).normalized(),
		Vector3(0.0, -1.0, -t).normalized(),
		Vector3(0.0, 1.0, -t).normalized(),
		Vector3(t, 0.0, -1.0).normalized(),
		Vector3(t, 0.0, 1.0).normalized(),
		Vector3(-t, 0.0, -1.0).normalized(),
		Vector3(-t, 0.0, 1.0).normalized()
	]

	var faces: Array[Vector3i] = [
		Vector3i(0, 11, 5), Vector3i(0, 5, 1), Vector3i(0, 1, 7), Vector3i(0, 7, 10), Vector3i(0, 10, 11),
		Vector3i(1, 5, 9), Vector3i(5, 11, 4), Vector3i(11, 10, 2), Vector3i(10, 7, 6), Vector3i(7, 1, 8),
		Vector3i(3, 9, 4), Vector3i(3, 4, 2), Vector3i(3, 2, 6), Vector3i(3, 6, 8), Vector3i(3, 8, 9),
		Vector3i(4, 9, 5), Vector3i(2, 4, 11), Vector3i(6, 2, 10), Vector3i(8, 6, 7), Vector3i(9, 8, 1)
	]

	for f: Vector3i in faces:
		var v0: Vector3 = raw_verts[f.x]
		var v1: Vector3 = raw_verts[f.y]
		var v2: Vector3 = raw_verts[f.z]
		var m01: Vector3 = ((v0 + v1) * 0.5).normalized()
		var m12: Vector3 = ((v1 + v2) * 0.5).normalized()
		var m20: Vector3 = ((v2 + v0) * 0.5).normalized()

		var sub_tris: Array[Array] = [
			[v0, m01, m20],
			[v1, m12, m01],
			[v2, m20, m12],
			[m01, m12, m20]
		]
		for tri: Array in sub_tris:
			var p0: Vector3 = center + (tri[0] as Vector3) * radii
			var p1: Vector3 = center + (tri[1] as Vector3) * radii
			var p2: Vector3 = center + (tri[2] as Vector3) * radii
			_add_outward_tri(st, p0, p1, p2, center)

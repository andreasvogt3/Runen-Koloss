class_name VisualBuilder
extends RefCounted

## Prozeduraler PBR-Generator fuer Runen-Kern, Bauteile, Gegner, mittelalterliche Gebaeude, Natur und VFX.

enum LightingPreset {
	GOLDEN_HOUR,
	SUNNY_MEADOW,
	OVERCAST_MIST,
	DUSK_RUINS,
	HARVEST_SUNSET,
	NIGHT_TORCHLIGHT
}

const COL_MOSS: Color = Color(0.329, 0.451, 0.278, 1.0)
const COL_OAK: Color = Color(0.486, 0.325, 0.2, 1.0)
const COL_OAK_DARK: Color = Color(0.353, 0.231, 0.133, 1.0)
const COL_GRANITE: Color = Color(0.482, 0.506, 0.533, 1.0)
const COL_GRANITE_DARK: Color = Color(0.349, 0.373, 0.4, 1.0)
const COL_GOLD: Color = Color(0.878, 0.682, 0.235, 1.0)
const COL_RUNE_BLUE: Color = Color(0.22, 0.714, 1.0, 1.0)
const COL_FIRE_ORANGE: Color = Color(1.0, 0.42, 0.169, 1.0)
const COL_IRON: Color = Color(0.263, 0.286, 0.322, 1.0)
const COL_CRIMSON: Color = Color(0.722, 0.231, 0.231, 1.0)
const COL_TENT_CREAM: Color = Color(0.85, 0.8, 0.69, 1.0)

static var _flash_mat: StandardMaterial3D = null
static var _warm_window_mat: StandardMaterial3D = null
static var _core_beacon_mat: StandardMaterial3D = null
static var _steel_edge_mat: StandardMaterial3D = null

static var _debris_wood_mesh: BoxMesh = null
static var _debris_stone_mesh: PrismMesh = null
static var _debris_metal_mesh: BoxMesh = null
static var _debris_generic_mesh: BoxMesh = null
static var _debris_scale_curve: Curve = null

static var _burst_spark_mesh: BoxMesh = null
static var _burst_ember_mesh: SphereMesh = null
static var _burst_dust_mesh: BoxMesh = null
static var _burst_spark_scale_curve: Curve = null
static var _burst_ember_scale_curve: Curve = null
static var _burst_dust_scale_curve: Curve = null
static var _burst_spark_mat: StandardMaterial3D = null
static var _burst_dust_mat: StandardMaterial3D = null
static var _burst_gradient_cache: Dictionary = {}

static var _shockwave_outer_mesh: TorusMesh = null
static var _shockwave_inner_mesh: TorusMesh = null


static func make_material(
	color: Color,
	emission_strength: float = 0.0,
	metallic: float = 0.0,
	roughness: float = 0.78,
	alpha: float = 1.0
) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	mat.metallic = metallic
	mat.roughness = roughness
	if emission_strength > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emission_strength
	if alpha < 0.99:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat


static func get_flash_material() -> StandardMaterial3D:
	if _flash_mat == null:
		_flash_mat = StandardMaterial3D.new()
		_flash_mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
		_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_mat.emission_enabled = true
		_flash_mat.emission = Color(1.0, 1.0, 1.0, 1.0)
		_flash_mat.emission_energy_multiplier = 1.6
	return _flash_mat


static func _get_warm_window_mat() -> StandardMaterial3D:
	if _warm_window_mat == null:
		_warm_window_mat = make_material(Color(1.0, 0.76, 0.34, 1.0), 1.25, 0.0, 0.28)
	return _warm_window_mat


static func _get_core_beacon_mat() -> StandardMaterial3D:
	if _core_beacon_mat == null:
		_core_beacon_mat = make_material(Color(0.54, 0.92, 1.0, 1.0), 2.8, 0.1, 0.14)
	return _core_beacon_mat


static func _get_steel_edge_mat() -> StandardMaterial3D:
	if _steel_edge_mat == null:
		_steel_edge_mat = make_material(Color(0.76, 0.80, 0.86, 1.0), 0.04, 0.88, 0.24)
	return _steel_edge_mat


static func apply_lighting_preset(world_env: WorldEnvironment, sun: DirectionalLight3D, preset: int) -> void:
	if world_env == null or sun == null:
		return
	var env: Environment = world_env.environment
	if env == null:
		env = Environment.new()
		world_env.environment = env

	var sky: Sky = env.sky
	var sky_mat: ProceduralSkyMaterial = null
	if sky != null and is_instance_valid(sky) and is_instance_valid(sky.sky_material):
		sky_mat = sky.sky_material as ProceduralSkyMaterial
	if sky_mat == null:
		sky_mat = ProceduralSkyMaterial.new()
		sky = Sky.new()
		sky.sky_material = sky_mat
		env.sky = sky

	sky_mat.sky_curve = 0.16
	sky_mat.ground_curve = 0.08
	sky_mat.sun_angle_max = 28.0

	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.72
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.02

	# Glow so abgestimmt, dass nur Runen, Feuer, Laternen und Einschlaege leicht strahlen
	env.glow_enabled = true
	env.glow_normalized = true
	env.glow_hdr_threshold = 1.05
	env.glow_intensity = 0.48
	env.glow_bloom = 0.14

	# Dezentes SSAO & Biome Color-Grading fuer plastische Tiefe auf 320m Welten
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 1.15
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.10

	# Ferner Depth-Nebel fuer 320m Schlachtfelder: zentrale Aktion bleibt gestochen scharf
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_sky_affect = 0.20
	env.fog_depth_curve = 1.12

	sun.shadow_enabled = true
	sun.shadow_blur = 1.25
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.1

	match preset:
		LightingPreset.SUNNY_MEADOW:
			sky_mat.sky_top_color = Color(0.21, 0.45, 0.76, 1.0)
			sky_mat.sky_horizon_color = Color(0.78, 0.87, 0.92, 1.0)
			sky_mat.ground_horizon_color = Color(0.42, 0.54, 0.36, 1.0)
			sun.light_color = Color(1.0, 0.96, 0.87, 1.0)
			sun.light_energy = 1.62
			sun.rotation_degrees = Vector3(-52.0, 35.0, 0.0)
			env.ambient_light_color = Color(0.62, 0.78, 0.96, 1.0)
			env.ambient_light_energy = 0.56
			env.glow_intensity = 0.42
			env.fog_light_color = Color(0.76, 0.84, 0.88, 1.0)
			env.fog_depth_begin = 92.0
			env.fog_depth_end = 275.0
			env.fog_density = 0.34

		LightingPreset.OVERCAST_MIST:
			sky_mat.sky_top_color = Color(0.30, 0.36, 0.43, 1.0)
			sky_mat.sky_horizon_color = Color(0.58, 0.63, 0.66, 1.0)
			sky_mat.ground_horizon_color = Color(0.28, 0.35, 0.31, 1.0)
			sun.light_color = Color(0.86, 0.91, 0.97, 1.0)
			sun.light_energy = 1.12
			sun.rotation_degrees = Vector3(-48.0, 22.0, 0.0)
			env.ambient_light_color = Color(0.54, 0.62, 0.70, 1.0)
			env.ambient_light_energy = 0.56
			env.glow_intensity = 0.52
			env.adjustment_saturation = 0.96
			env.fog_light_color = Color(0.54, 0.60, 0.64, 1.0)
			env.fog_depth_begin = 72.0
			env.fog_depth_end = 225.0
			env.fog_density = 0.48

		LightingPreset.DUSK_RUINS:
			sky_mat.sky_top_color = Color(0.21, 0.18, 0.36, 1.0)
			sky_mat.sky_horizon_color = Color(0.80, 0.44, 0.35, 1.0)
			sky_mat.ground_horizon_color = Color(0.30, 0.23, 0.25, 1.0)
			sun.light_color = Color(1.0, 0.62, 0.42, 1.0)
			sun.light_energy = 1.35
			sun.rotation_degrees = Vector3(-34.0, -45.0, 0.0)
			env.ambient_light_color = Color(0.44, 0.38, 0.60, 1.0)
			env.ambient_light_energy = 0.48
			env.glow_intensity = 0.58
			env.glow_bloom = 0.16
			env.fog_light_color = Color(0.56, 0.38, 0.42, 1.0)
			env.fog_depth_begin = 80.0
			env.fog_depth_end = 248.0
			env.fog_density = 0.42

		LightingPreset.HARVEST_SUNSET:
			sky_mat.sky_top_color = Color(0.30, 0.28, 0.50, 1.0)
			sky_mat.sky_horizon_color = Color(0.96, 0.58, 0.26, 1.0)
			sky_mat.ground_horizon_color = Color(0.54, 0.39, 0.20, 1.0)
			sun.light_color = Color(1.0, 0.72, 0.35, 1.0)
			sun.light_energy = 1.56
			sun.rotation_degrees = Vector3(-30.0, 58.0, 0.0)
			env.ambient_light_color = Color(0.62, 0.46, 0.52, 1.0)
			env.ambient_light_energy = 0.52
			env.glow_intensity = 0.52
			env.adjustment_saturation = 1.14
			env.fog_light_color = Color(0.84, 0.54, 0.28, 1.0)
			env.fog_depth_begin = 84.0
			env.fog_depth_end = 258.0
			env.fog_density = 0.38

		LightingPreset.NIGHT_TORCHLIGHT:
			sky_mat.sky_top_color = Color(0.04, 0.06, 0.13, 1.0)
			sky_mat.sky_horizon_color = Color(0.14, 0.19, 0.31, 1.0)
			sky_mat.ground_horizon_color = Color(0.08, 0.10, 0.16, 1.0)
			sun.light_color = Color(0.56, 0.68, 0.96, 1.0)
			sun.light_energy = 0.82
			sun.rotation_degrees = Vector3(-56.0, -30.0, 0.0)
			env.ambient_light_color = Color(0.22, 0.30, 0.48, 1.0)
			env.ambient_light_energy = 0.38
			env.glow_intensity = 0.68
			env.glow_bloom = 0.18
			env.fog_light_color = Color(0.10, 0.14, 0.23, 1.0)
			env.fog_depth_begin = 76.0
			env.fog_depth_end = 236.0
			env.fog_density = 0.46

		_:
			# GOLDEN_HOUR default
			sky_mat.sky_top_color = Color(0.24, 0.42, 0.64, 1.0)
			sky_mat.sky_horizon_color = Color(0.88, 0.77, 0.60, 1.0)
			sky_mat.ground_horizon_color = Color(0.45, 0.47, 0.33, 1.0)
			sun.light_color = Color(1.0, 0.89, 0.69, 1.0)
			sun.light_energy = 1.58
			sun.rotation_degrees = Vector3(-44.0, 40.0, 0.0)
			env.ambient_light_color = Color(0.58, 0.68, 0.86, 1.0)
			env.ambient_light_energy = 0.54
			env.glow_intensity = 0.48
			env.fog_light_color = Color(0.79, 0.73, 0.61, 1.0)
			env.fog_depth_begin = 88.0
			env.fog_depth_end = 265.0
			env.fog_density = 0.36


static func _add_mesh(
	parent: Node3D,
	mesh: Mesh,
	mat: Material,
	pos: Vector3 = Vector3.ZERO,
	rot_deg: Vector3 = Vector3.ZERO,
	scale_vec: Vector3 = Vector3.ONE,
	node_name: String = "",
	cast_shadows: bool = true
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	if not node_name.is_empty():
		mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scale_vec
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _box(size: Vector3) -> BoxMesh:
	var m: BoxMesh = BoxMesh.new()
	m.size = size
	return m


static func _cyl(top_r: float, bottom_r: float, height: float, radial_segs: int = 10) -> CylinderMesh:
	var m: CylinderMesh = CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bottom_r
	m.height = height
	m.radial_segments = radial_segs
	return m


static func _sphere(radius: float, radial_segs: int = 14, rings: int = 8) -> SphereMesh:
	var m: SphereMesh = SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = radial_segs
	m.rings = rings
	return m


static func _prism(size: Vector3) -> PrismMesh:
	var m: PrismMesh = PrismMesh.new()
	m.size = size
	return m


static func _add_shuttered_window(
	parent: Node3D,
	pos: Vector3,
	rot_y: float = 0.0,
	scale_xy: Vector2 = Vector2.ONE
) -> void:
	var oak_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var glass_mat: StandardMaterial3D = _get_warm_window_mat()
	var holder: Node3D = Node3D.new()
	holder.position = pos
	holder.rotation_degrees = Vector3(0.0, rot_y, 0.0)
	holder.scale = Vector3(scale_xy.x, scale_xy.y, 1.0)
	parent.add_child(holder)

	_add_mesh(holder, _box(Vector3(0.44, 0.50, 0.08)), oak_mat, Vector3.ZERO)
	_add_mesh(holder, _box(Vector3(0.32, 0.36, 0.09)), glass_mat, Vector3(0.0, 0.0, 0.01), Vector3.ZERO, Vector3.ONE, "", false)
	_add_mesh(holder, _box(Vector3(0.05, 0.38, 0.11)), oak_mat, Vector3.ZERO)
	_add_mesh(holder, _box(Vector3(0.38, 0.05, 0.11)), oak_mat, Vector3.ZERO)
	# Geoeffnete Holzlaeden links und rechts
	_add_mesh(holder, _box(Vector3(0.14, 0.42, 0.07)), oak_mat, Vector3(-0.27, 0.0, 0.02), Vector3(0.0, -18.0, 0.0))
	_add_mesh(holder, _box(Vector3(0.14, 0.42, 0.07)), oak_mat, Vector3(0.27, 0.0, 0.02), Vector3(0.0, 18.0, 0.0))


static func _add_wall_lantern(parent: Node3D, pos: Vector3, bracket_offset: Vector3) -> void:
	var iron_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FORGED_IRON)
	var glow_mat: StandardMaterial3D = _get_warm_window_mat()
	_add_mesh(parent, _box(Vector3(absf(bracket_offset.x) + 0.14, 0.06, absf(bracket_offset.z) + 0.14)), iron_mat, pos - bracket_offset * 0.45)
	_add_mesh(parent, _box(Vector3(0.16, 0.22, 0.16)), glow_mat, pos, Vector3.ZERO, Vector3.ONE, "", false)
	_add_mesh(parent, _prism(Vector3(0.22, 0.10, 0.22)), iron_mat, pos + Vector3(0.0, 0.15, 0.0))


static func _add_pennant_flag(
	parent: Node3D,
	pole_base: Vector3,
	pole_height: float,
	banner_mat: Material,
	dir_sign: float = 1.0
) -> void:
	var oak_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var gold_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.BURNISHED_GOLD)
	var cloth_col: Color = COL_CRIMSON
	if is_instance_valid(banner_mat) and banner_mat is StandardMaterial3D:
		cloth_col = (banner_mat as StandardMaterial3D).albedo_color
	var wave_mat: ShaderMaterial = MedievalMaterials.get_banner_shader_material(cloth_col, COL_GOLD)
	_add_mesh(parent, _cyl(0.055, 0.075, pole_height, 6), oak_mat, pole_base + Vector3(0.0, pole_height * 0.5, 0.0))
	_add_mesh(parent, _sphere(0.10, 8, 6), gold_mat, pole_base + Vector3(0.0, pole_height + 0.06, 0.0))
	_add_mesh(parent, _box(Vector3(0.68, 0.38, 0.05)), wave_mat, pole_base + Vector3(0.35 * dir_sign, pole_height - 0.24, 0.0))
	_add_mesh(parent, _prism(Vector3(0.32, 0.34, 0.05)), wave_mat, pole_base + Vector3(0.80 * dir_sign, pole_height - 0.24, 0.0), Vector3(0.0, 0.0, -90.0 * dir_sign))


static func _add_iron_corner_brackets(
	parent: Node3D,
	half_x: float,
	half_z: float,
	y_levels: Array[float],
	iron_mat: StandardMaterial3D
) -> void:
	for y_val: float in y_levels:
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				_add_mesh(parent, _box(Vector3(0.24, 0.22, 0.24)), iron_mat, Vector3(sx * half_x, y_val, sz * half_z))


static func build_core_visual(parent: Node3D) -> void:
	var iron_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FORGED_IRON)
	var gold_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.BURNISHED_GOLD)
	var rune_mat: ShaderMaterial = MedievalMaterials.get_rune_shader_material(COL_RUNE_BLUE, Color(0.64, 0.96, 1.0, 1.0), 2.8)
	var beacon_mat: StandardMaterial3D = _get_core_beacon_mat()

	var evo_mat: ShaderMaterial = ShaderMaterial.new()
	var evo_sh: Resource = load("res://shaders/core_evolution.gdshader")
	if is_instance_valid(evo_sh) and evo_sh is Shader:
		evo_mat.shader = evo_sh as Shader
	var body_mat: Material = evo_mat if evo_mat.shader != null else MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)
	_add_mesh(parent, _sphere(0.78, 16, 10), body_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, "CoreBody")

	# Basis-Eisenbaender
	for rot_vec: Vector3 in [Vector3.ZERO, Vector3(90.0, 0.0, 0.0), Vector3(0.0, 0.0, 90.0)]:
		_add_mesh(parent, _cyl(0.82, 0.82, 0.24, 16), iron_mat, Vector3.ZERO, rot_vec)
		_add_mesh(parent, _cyl(0.845, 0.845, 0.11, 16), gold_mat, Vector3.ZERO, rot_vec)

	# Stufe 1: Erwachte Runen-Adern & Studs
	var stage1: Node3D = Node3D.new()
	stage1.name = "Stage1Veins"
	stage1.visible = false
	parent.add_child(stage1)
	for rot_vec: Vector3 in [Vector3.ZERO, Vector3(90.0, 0.0, 0.0), Vector3(0.0, 0.0, 90.0)]:
		_add_mesh(stage1, _cyl(0.86, 0.86, 0.05, 16), rune_mat, Vector3.ZERO, rot_vec, Vector3.ONE, "", false)
	var stud_offsets: Array[Vector3] = [
		Vector3(0.0, -0.79, 0.0),
		Vector3(0.80, 0.0, 0.0),
		Vector3(-0.80, 0.0, 0.0),
		Vector3(0.0, 0.0, 0.80),
		Vector3(0.0, 0.0, -0.80)
	]
	for offset: Vector3 in stud_offsets:
		_add_mesh(stage1, _box(Vector3(0.24, 0.24, 0.24)), rune_mat, offset, Vector3(45.0, 45.0, 0.0), Vector3.ONE, "", false)

	# Stufe 2: Schwebende innere Runen-Fragmente
	var stage2: Node3D = Node3D.new()
	stage2.name = "Stage2OrbitPivot"
	stage2.visible = false
	parent.add_child(stage2)
	for i: int in range(4):
		var a: float = (float(i) / 4.0) * TAU
		_add_mesh(stage2, _prism(Vector3(0.20, 0.34, 0.20)), rune_mat, Vector3(cos(a) * 1.18, 0.28, sin(a) * 1.18), Vector3(18.0, rad_to_deg(a), 22.0), Vector3.ONE, "", false)

	# Stufe 3: Maechtige Runen-Krone + Aura-Ring
	var stage3: Node3D = Node3D.new()
	stage3.name = "Stage3CrownPivot"
	stage3.visible = false
	parent.add_child(stage3)
	for crown_ang: float in [0.0, 60.0, 120.0, 180.0, 240.0, 300.0]:
		var rad: float = deg_to_rad(crown_ang)
		var cx: float = cos(rad) * 0.50
		var cz: float = sin(rad) * 0.50
		_add_mesh(stage3, _prism(Vector3(0.16, 0.38, 0.16)), rune_mat, Vector3(cx, 1.05, cz), Vector3(0.0, -crown_ang, -20.0), Vector3.ONE, "", false)
	var stage3_ring_mat: StandardMaterial3D = make_material(COL_GOLD, 1.6, 0.2, 0.25, 0.36)
	_add_mesh(stage3, _cyl(1.42, 1.42, 0.04, 24), stage3_ring_mat, Vector3(0.0, -0.43, 0.0), Vector3.ZERO, Vector3.ONE, "Stage3Aura", false)

	# Stufe 4: Ueberladungs-Funkenflug
	var overload_fx: CPUParticles3D = CPUParticles3D.new()
	overload_fx.name = "Stage4OverloadSparks"
	overload_fx.amount = 18
	overload_fx.lifetime = 0.52
	overload_fx.emitting = false
	overload_fx.direction = Vector3.UP
	overload_fx.spread = 80.0
	overload_fx.initial_velocity_min = 3.2
	overload_fx.initial_velocity_max = 6.8
	overload_fx.gravity = Vector3(0.0, -4.0, 0.0)
	overload_fx.scale_amount_min = 0.08
	overload_fx.scale_amount_max = 0.16
	overload_fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var spk_mesh: BoxMesh = BoxMesh.new()
	spk_mesh.size = Vector3.ONE
	spk_mesh.material = make_material(Color(1.0, 0.34, 0.12, 1.0), 2.8, 0.0, 0.3)
	overload_fx.mesh = spk_mesh
	parent.add_child(overload_fx)

	# Speed-Boost Partikel-Schweif
	var boost_fx: CPUParticles3D = CPUParticles3D.new()
	boost_fx.name = "BoostTrailFX"
	boost_fx.amount = 20
	boost_fx.lifetime = 0.38
	boost_fx.emitting = false
	boost_fx.direction = Vector3(0.0, 0.4, 0.0)
	boost_fx.spread = 45.0
	boost_fx.initial_velocity_min = 2.0
	boost_fx.initial_velocity_max = 4.6
	boost_fx.gravity = Vector3.ZERO
	boost_fx.scale_amount_min = 0.12
	boost_fx.scale_amount_max = 0.24
	boost_fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bst_mesh: BoxMesh = BoxMesh.new()
	bst_mesh.size = Vector3.ONE
	bst_mesh.material = make_material(COL_RUNE_BLUE, 2.8, 0.0, 0.25)
	boost_fx.mesh = bst_mesh
	parent.add_child(boost_fx)

	# Erhoehte Runen-Krone + leuchtendes Kern-Auge auf der Oberseite
	_add_mesh(parent, _cyl(0.42, 0.50, 0.14, 8), gold_mat, Vector3(0.0, 0.78, 0.0))
	_add_mesh(parent, _cyl(0.32, 0.38, 0.10, 8), iron_mat, Vector3(0.0, 0.85, 0.0))
	_add_mesh(parent, _sphere(0.27, 12, 8), beacon_mat, Vector3(0.0, 0.94, 0.0), Vector3.ZERO, Vector3.ONE, "CoreEye", false)

	var foot_mat: StandardMaterial3D = make_material(COL_RUNE_BLUE, 1.5, 0.0, 0.35, 0.30)
	_add_mesh(parent, _cyl(0.95, 0.95, 0.03, 24), foot_mat, Vector3(0.0, -0.44, 0.0), Vector3.ZERO, Vector3.ONE, "CoreFootBeacon", false)

	var core_light: OmniLight3D = OmniLight3D.new()
	core_light.name = "CoreLight"
	core_light.light_color = COL_RUNE_BLUE
	core_light.light_energy = 1.65
	core_light.omni_range = 7.2
	core_light.position = Vector3(0.0, 0.85, 0.0)
	parent.add_child(core_light)


static func get_dominant_theme(parts: Array) -> Dictionary:
	var fire_score: int = 0
	var stone_score: int = 0
	var iron_score: int = 0
	var arcane_score: int = 0
	for raw_part: Variant in parts:
		if not is_instance_valid(raw_part):
			continue
		var part_node: Node = raw_part as Node
		if part_node == null or not ("part_data" in part_node):
			continue
		var pdata: PartData = part_node.get("part_data") as PartData
		if pdata == null:
			continue
		if pdata.causes_burn or pdata.explodes_on_destroy or pdata.category == PartData.PartCategory.WOOD:
			fire_score += 2 if (pdata.causes_burn or pdata.explodes_on_destroy) else 1
		elif pdata.category == PartData.PartCategory.STONE:
			stone_score += 2
		elif pdata.mesh_type == PartData.MeshType.IRON_RAM or pdata.mesh_type == PartData.MeshType.SPEAR_BARRICADE or pdata.category == PartData.PartCategory.MELEE:
			iron_score += 2
		elif pdata.category == PartData.PartCategory.RANGED or pdata.category == PartData.PartCategory.UTILITY:
			arcane_score += 2

	var best: int = maxi(maxi(fire_score, stone_score), maxi(iron_score, arcane_score))
	if best <= 0:
		return {"name": "Runen", "color": COL_RUNE_BLUE, "rim": Color(0.64, 0.96, 1.0, 1.0)}
	if fire_score == best:
		return {"name": "Feuer", "color": Color(1.0, 0.45, 0.14, 1.0), "rim": Color(1.0, 0.86, 0.35, 1.0)}
	if stone_score == best:
		return {"name": "Fels", "color": Color(0.32, 0.86, 0.56, 1.0), "rim": Color(0.92, 0.82, 0.32, 1.0)}
	if iron_score == best:
		return {"name": "Stahl", "color": Color(0.38, 0.76, 1.0, 1.0), "rim": Color(0.84, 0.94, 1.0, 1.0)}
	return {"name": "Arkan", "color": Color(0.66, 0.38, 1.0, 1.0), "rim": Color(0.88, 0.68, 1.0, 1.0)}


static func build_magnet_aura(parent: Node3D) -> MeshInstance3D:
	var aura_mat: StandardMaterial3D = make_material(COL_RUNE_BLUE, 1.6, 0.0, 0.45, 0.24)
	var mesh: CylinderMesh = _cyl(1.0, 1.0, 0.05, 32)
	var mi: MeshInstance3D = _add_mesh(parent, mesh, aura_mat, Vector3(0.0, -0.45, 0.0), Vector3.ZERO, Vector3.ONE, "AuraDisc", false)
	return mi


static func build_part_visual(parent: Node3D, data: PartData) -> Node3D:
	var oak_mat: StandardMaterial3D = MedievalMaterials.make_tinted_pbr(MedievalMaterials.MatType.LIGHT_TIMBER, data.color)
	var dark_wood: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var stone_mat: StandardMaterial3D = MedievalMaterials.make_tinted_pbr(MedievalMaterials.MatType.WEATHERED_STONE, data.color)
	var iron_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FORGED_IRON)
	var gold_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.BURNISHED_GOLD)
	var rune_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.RUNE_GLOW)
	var fire_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FIRE_GLOW)
	var cloth_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.PLASTER_HALF_TIMBER)
	var steel_mat: StandardMaterial3D = _get_steel_edge_mat()
	var beacon_mat: StandardMaterial3D = _get_core_beacon_mat()

	match data.mesh_type:
		PartData.MeshType.PALISADE:
			var log_offsets: Array[float] = [-0.30, 0.0, 0.30]
			var log_tilts: Array[float] = [7.0, 0.0, -7.0]
			for i: int in range(3):
				var x_off: float = log_offsets[i]
				var tilt: float = log_tilts[i]
				_add_mesh(parent, _cyl(0.11, 0.135, 0.86, 8), oak_mat, Vector3(x_off, -0.02, 0.0), Vector3(0.0, 0.0, tilt))
				_add_mesh(parent, _prism(Vector3(0.24, 0.34, 0.24)), oak_mat, Vector3(x_off * 1.08, 0.54, 0.0), Vector3(0.0, 0.0, tilt))
				_add_mesh(parent, _prism(Vector3(0.13, 0.16, 0.13)), steel_mat, Vector3(x_off * 1.11, 0.68, 0.0), Vector3(0.0, 0.0, tilt))
			_add_mesh(parent, _box(Vector3(0.96, 0.14, 0.17)), dark_wood, Vector3(0.0, 0.17, 0.07))
			_add_mesh(parent, _box(Vector3(0.94, 0.14, 0.17)), dark_wood, Vector3(0.0, -0.20, 0.07))
			_add_mesh(parent, _box(Vector3(1.00, 0.07, 0.20)), iron_mat, Vector3(0.0, 0.17, 0.08))
			for stud_x: float in [-0.30, 0.0, 0.30]:
				_add_mesh(parent, _sphere(0.055, 6, 4), gold_mat, Vector3(stud_x, 0.17, 0.17))
			return parent

		PartData.MeshType.WOOD_SHIELD:
			# Gewölbte Pavise-Silhouette durch angeschraegte Seitenfluegel
			_add_mesh(parent, _box(Vector3(0.60, 0.98, 0.15)), oak_mat, Vector3(0.0, 0.04, 0.02))
			_add_mesh(parent, _box(Vector3(0.28, 0.94, 0.14)), oak_mat, Vector3(-0.37, 0.04, -0.04), Vector3(0.0, 22.0, 0.0))
			_add_mesh(parent, _box(Vector3(0.28, 0.94, 0.14)), oak_mat, Vector3(0.37, 0.04, -0.04), Vector3(0.0, -22.0, 0.0))
			_add_mesh(parent, _box(Vector3(1.02, 0.11, 0.20)), iron_mat, Vector3(0.0, 0.49, 0.0))
			_add_mesh(parent, _box(Vector3(1.02, 0.11, 0.20)), iron_mat, Vector3(0.0, -0.40, 0.0))
			_add_mesh(parent, _box(Vector3(0.13, 0.98, 0.18)), iron_mat, Vector3(0.0, 0.04, 0.04))
			_add_mesh(parent, _cyl(0.22, 0.22, 0.08, 10), iron_mat, Vector3(0.0, 0.04, 0.10), Vector3(90.0, 0.0, 0.0))
			_add_mesh(parent, _sphere(0.17, 10, 6), gold_mat, Vector3(0.0, 0.04, 0.14))
			return parent

		PartData.MeshType.CASTLE_MERLON:
			_add_mesh(parent, _box(Vector3(1.06, 0.20, 0.78)), iron_mat, Vector3(0.0, -0.34, 0.0))
			_add_mesh(parent, _box(Vector3(0.96, 0.64, 0.68)), stone_mat, Vector3(0.0, -0.04, 0.0))
			for mx: float in [-0.32, 0.32]:
				_add_mesh(parent, _box(Vector3(0.33, 0.36, 0.70)), stone_mat, Vector3(mx, 0.45, 0.0))
				_add_mesh(parent, _box(Vector3(0.39, 0.10, 0.76)), iron_mat, Vector3(mx, 0.64, 0.0))
			_add_mesh(parent, _box(Vector3(0.24, 0.24, 0.72)), rune_mat, Vector3(0.0, 0.02, 0.0), Vector3(0.0, 0.0, 45.0), Vector3.ONE, "", false)
			_add_mesh(parent, _box(Vector3(0.32, 0.09, 0.74)), gold_mat, Vector3(0.0, 0.26, 0.0))
			return parent

		PartData.MeshType.MILLSTONE:
			_add_mesh(parent, _cyl(0.57, 0.57, 0.34, 16), stone_mat, Vector3.ZERO, Vector3(90.0, 0.0, 0.0))
			_add_mesh(parent, _cyl(0.62, 0.62, 0.16, 16), iron_mat, Vector3.ZERO, Vector3(90.0, 0.0, 0.0))
			_add_mesh(parent, _box(Vector3(0.96, 0.11, 0.38)), iron_mat, Vector3.ZERO)
			_add_mesh(parent, _box(Vector3(0.11, 0.96, 0.38)), iron_mat, Vector3.ZERO)
			_add_mesh(parent, _cyl(0.20, 0.20, 0.42, 8), dark_wood, Vector3.ZERO, Vector3(90.0, 0.0, 0.0))
			_add_mesh(parent, _cyl(0.10, 0.10, 0.48, 8), gold_mat, Vector3.ZERO, Vector3(90.0, 0.0, 0.0))
			return parent

		PartData.MeshType.BALLISTA:
			_add_mesh(parent, _cyl(0.46, 0.56, 0.22, 10), dark_wood, Vector3(0.0, -0.28, 0.0))
			_add_mesh(parent, _cyl(0.50, 0.50, 0.08, 10), gold_mat, Vector3(0.0, -0.17, 0.0))
			var pivot: Node3D = Node3D.new()
			pivot.name = "TurretPivot"
			pivot.position = Vector3(0.0, 0.04, 0.0)
			parent.add_child(pivot)
			_add_mesh(pivot, _box(Vector3(0.22, 0.18, 1.06)), oak_mat, Vector3(0.0, 0.0, 0.10))
			# Gepfeilte Torsions-Wurfarme & Torsions-Trommeln links/rechts
			_add_mesh(pivot, _box(Vector3(0.56, 0.10, 0.14)), dark_wood, Vector3(-0.30, 0.05, 0.42), Vector3(0.0, 22.0, 0.0))
			_add_mesh(pivot, _box(Vector3(0.56, 0.10, 0.14)), dark_wood, Vector3(0.30, 0.05, 0.42), Vector3(0.0, -22.0, 0.0))
			_add_mesh(pivot, _cyl(0.11, 0.11, 0.22, 8), iron_mat, Vector3(-0.24, 0.06, 0.46))
			_add_mesh(pivot, _cyl(0.11, 0.11, 0.22, 8), iron_mat, Vector3(0.24, 0.06, 0.46))
			# Gespannte V-Sehne + geladener Bolzen mit Gold-Spitze
			_add_mesh(pivot, _box(Vector3(0.58, 0.03, 0.03)), cloth_mat, Vector3(-0.27, 0.09, 0.18), Vector3(0.0, -28.0, 0.0))
			_add_mesh(pivot, _box(Vector3(0.58, 0.03, 0.03)), cloth_mat, Vector3(0.27, 0.09, 0.18), Vector3(0.0, 28.0, 0.0))
			_add_mesh(pivot, _box(Vector3(0.08, 0.08, 0.98)), steel_mat, Vector3(0.0, 0.12, 0.28))
			_add_mesh(pivot, _prism(Vector3(0.18, 0.26, 0.18)), gold_mat, Vector3(0.0, 0.12, 0.84), Vector3(90.0, 0.0, 0.0))
			return pivot

		PartData.MeshType.CATAPULT:
			_add_mesh(parent, _box(Vector3(0.92, 0.20, 0.96)), dark_wood, Vector3(0.0, -0.26, 0.0))
			_add_mesh(parent, _box(Vector3(0.98, 0.10, 0.22)), iron_mat, Vector3(0.0, -0.24, 0.36))
			_add_mesh(parent, _box(Vector3(0.98, 0.10, 0.22)), iron_mat, Vector3(0.0, -0.24, -0.36))
			var pivot_cat: Node3D = Node3D.new()
			pivot_cat.name = "TurretPivot"
			parent.add_child(pivot_cat)
			_add_mesh(pivot_cat, _box(Vector3(0.13, 0.58, 0.16)), oak_mat, Vector3(-0.32, 0.08, 0.04))
			_add_mesh(pivot_cat, _box(Vector3(0.13, 0.58, 0.16)), oak_mat, Vector3(0.32, 0.08, 0.04))
			_add_mesh(pivot_cat, _box(Vector3(0.76, 0.13, 0.14)), dark_wood, Vector3(0.0, 0.42, 0.08))
			_add_mesh(pivot_cat, _cyl(0.08, 0.08, 0.76, 8), iron_mat, Vector3(0.0, 0.12, 0.0), Vector3(0.0, 0.0, 90.0))
			_add_mesh(pivot_cat, _box(Vector3(0.14, 0.12, 0.96)), oak_mat, Vector3(0.0, 0.22, -0.16), Vector3(34.0, 0.0, 0.0))
			_add_mesh(pivot_cat, _cyl(0.25, 0.16, 0.20, 10), iron_mat, Vector3(0.0, 0.46, -0.48))
			_add_mesh(pivot_cat, _sphere(0.19, 8, 6), stone_mat, Vector3(0.0, 0.58, -0.48))
			_add_mesh(pivot_cat, _cyl(0.21, 0.21, 0.06, 8), gold_mat, Vector3(0.0, 0.58, -0.48))
			return pivot_cat

		PartData.MeshType.SPEAR_BARRICADE:
			_add_mesh(parent, _box(Vector3(0.92, 0.30, 0.44)), dark_wood, Vector3(0.0, -0.20, -0.10))
			_add_mesh(parent, _box(Vector3(0.96, 0.10, 0.48)), iron_mat, Vector3(0.0, -0.03, -0.10))
			_add_mesh(parent, _box(Vector3(0.14, 0.32, 0.42)), dark_wood, Vector3(-0.34, -0.20, -0.28), Vector3(-28.0, 0.0, 0.0))
			_add_mesh(parent, _box(Vector3(0.14, 0.32, 0.42)), dark_wood, Vector3(0.34, -0.20, -0.28), Vector3(-28.0, 0.0, 0.0))
			var spear_xs: Array[float] = [-0.34, -0.11, 0.11, 0.34]
			var spear_pitches: Array[float] = [66.0, 76.0, 76.0, 66.0]
			for i: int in range(4):
				var sx: float = spear_xs[i]
				var pitch: float = spear_pitches[i]
				var y_off: float = 0.06 if (i == 0 or i == 3) else 0.14
				_add_mesh(parent, _cyl(0.048, 0.058, 1.04, 6), oak_mat, Vector3(sx, y_off, 0.24), Vector3(pitch, 0.0, 0.0))
				_add_mesh(parent, _cyl(0.075, 0.075, 0.08, 6), gold_mat, Vector3(sx, y_off + 0.10, 0.54), Vector3(pitch, 0.0, 0.0))
				_add_mesh(parent, _prism(Vector3(0.16, 0.34, 0.12)), steel_mat, Vector3(sx, y_off + 0.22, 0.78), Vector3(pitch, 0.0, 0.0))
			return parent

		PartData.MeshType.PITCH_CAULDRON:
			_add_mesh(parent, _cyl(0.47, 0.32, 0.56, 12), iron_mat, Vector3(0.0, -0.05, 0.0))
			_add_mesh(parent, _cyl(0.44, 0.44, 0.08, 12), iron_mat, Vector3(0.0, -0.08, 0.0))
			_add_mesh(parent, _cyl(0.54, 0.50, 0.11, 12), gold_mat, Vector3(0.0, 0.21, 0.0))
			_add_mesh(parent, _cyl(0.44, 0.44, 0.13, 12), fire_mat, Vector3(0.0, 0.23, 0.0), Vector3.ZERO, Vector3.ONE, "", false)
			_add_mesh(parent, _sphere(0.22, 8, 6), fire_mat, Vector3(0.0, 0.28, 0.0), Vector3.ZERO, Vector3(1.0, 0.55, 1.0), "", false)
			for side_x: float in [-0.48, 0.48]:
				_add_mesh(parent, _box(Vector3(0.14, 0.10, 0.14)), iron_mat, Vector3(side_x, 0.14, 0.0))
			for leg_angle: float in [0.0, 120.0, 240.0]:
				var rad: float = deg_to_rad(leg_angle)
				_add_mesh(parent, _cyl(0.055, 0.065, 0.54, 6), iron_mat, Vector3(cos(rad) * 0.38, -0.22, sin(rad) * 0.38))
			return parent

		PartData.MeshType.TREBUCHET:
			_add_mesh(parent, _box(Vector3(1.12, 0.22, 1.12)), dark_wood, Vector3(0.0, -0.32, 0.0))
			_add_mesh(parent, _box(Vector3(1.16, 0.08, 0.20)), iron_mat, Vector3(0.0, -0.28, 0.46))
			_add_mesh(parent, _box(Vector3(1.16, 0.08, 0.20)), iron_mat, Vector3(0.0, -0.28, -0.46))
			var pivot_treb: Node3D = Node3D.new()
			pivot_treb.name = "TurretPivot"
			parent.add_child(pivot_treb)
			_add_mesh(pivot_treb, _box(Vector3(0.16, 1.10, 0.22)), dark_wood, Vector3(-0.34, 0.26, 0.0), Vector3(0.0, 0.0, -10.0))
			_add_mesh(pivot_treb, _box(Vector3(0.16, 1.10, 0.22)), dark_wood, Vector3(0.34, 0.26, 0.0), Vector3(0.0, 0.0, 10.0))
			_add_mesh(pivot_treb, _cyl(0.07, 0.07, 0.72, 8), iron_mat, Vector3(0.0, 0.76, 0.0), Vector3(0.0, 0.0, 90.0))
			# Langer asymmetrischer Wurfarm mit Gegengewicht vorn und Feuerkugel-Schlinge hinten
			_add_mesh(pivot_treb, _box(Vector3(0.16, 0.16, 1.56)), gold_mat, Vector3(0.0, 0.78, -0.06), Vector3(-20.0, 0.0, 0.0))
			_add_mesh(pivot_treb, _box(Vector3(0.44, 0.40, 0.40)), iron_mat, Vector3(0.0, 0.44, 0.56))
			_add_mesh(pivot_treb, _box(Vector3(0.48, 0.10, 0.44)), gold_mat, Vector3(0.0, 0.62, 0.56))
			_add_mesh(pivot_treb, _box(Vector3(0.05, 0.24, 0.05)), dark_wood, Vector3(0.0, 0.92, -0.68))
			_add_mesh(pivot_treb, _sphere(0.25, 10, 8), fire_mat, Vector3(0.0, 1.02, -0.68), Vector3.ZERO, Vector3.ONE, "", false)
			return pivot_treb

		PartData.MeshType.WINDMILL_BLADE:
			_add_mesh(parent, _cyl(0.28, 0.36, 0.42, 8), dark_wood, Vector3(0.0, -0.15, -0.10))
			_add_mesh(parent, _cyl(0.38, 0.38, 0.08, 8), iron_mat, Vector3(0.0, -0.32, -0.10))
			var spin_hub: Node3D = Node3D.new()
			spin_hub.name = "TurretPivot"
			spin_hub.position = Vector3(0.0, 0.15, 0.16)
			parent.add_child(spin_hub)
			_add_mesh(spin_hub, _cyl(0.16, 0.16, 0.30, 8), iron_mat, Vector3.ZERO, Vector3(90.0, 0.0, 0.0))
			_add_mesh(spin_hub, _sphere(0.15, 8, 6), gold_mat, Vector3(0.0, 0.0, 0.16))
			for rot_z: float in [0.0, 90.0, 180.0, 270.0]:
				var blade_arm: Node3D = Node3D.new()
				blade_arm.rotation_degrees = Vector3(0.0, 0.0, rot_z)
				spin_hub.add_child(blade_arm)
				_add_mesh(blade_arm, _box(Vector3(0.09, 0.78, 0.07)), dark_wood, Vector3(0.0, 0.42, 0.0))
				_add_mesh(blade_arm, _box(Vector3(0.25, 0.56, 0.035)), cloth_mat, Vector3(0.15, 0.45, 0.015))
				# Gitter-Sprossen ueber dem Segel fuer klare Draufsicht-Silhouette
				for rung_y: float in [0.24, 0.46, 0.68]:
					_add_mesh(blade_arm, _box(Vector3(0.30, 0.045, 0.055)), dark_wood, Vector3(0.14, rung_y, 0.025))
				_add_mesh(blade_arm, _box(Vector3(0.11, 0.08, 0.08)), gold_mat, Vector3(0.0, 0.80, 0.0))
			return spin_hub

		PartData.MeshType.IRON_RAM:
			_add_mesh(parent, _box(Vector3(0.78, 0.56, 0.80)), dark_wood, Vector3(0.0, -0.05, -0.14))
			_add_mesh(parent, _box(Vector3(0.86, 0.62, 0.54)), iron_mat, Vector3(0.0, 0.0, 0.16))
			_add_mesh(parent, _prism(Vector3(0.84, 0.66, 0.58)), iron_mat, Vector3(0.0, 0.0, 0.62), Vector3(90.0, 0.0, 0.0))
			# Zentraler Stahl-Stossdorn + seitliche Flanken-Spitzen + Gold-Kragen
			_add_mesh(parent, _prism(Vector3(0.26, 0.48, 0.26)), steel_mat, Vector3(0.0, 0.0, 0.96), Vector3(90.0, 0.0, 0.0))
			_add_mesh(parent, _prism(Vector3(0.16, 0.30, 0.16)), steel_mat, Vector3(-0.38, 0.02, 0.56), Vector3(90.0, 20.0, 0.0))
			_add_mesh(parent, _prism(Vector3(0.16, 0.30, 0.16)), steel_mat, Vector3(0.38, 0.02, 0.56), Vector3(90.0, -20.0, 0.0))
			_add_mesh(parent, _box(Vector3(0.94, 0.15, 0.40)), gold_mat, Vector3(0.0, 0.20, 0.20))
			return parent

		PartData.MeshType.RUNE_CRYSTAL:
			_add_mesh(parent, _cyl(0.46, 0.54, 0.24, 8), stone_mat, Vector3(0.0, -0.32, 0.0))
			_add_mesh(parent, _cyl(0.50, 0.50, 0.09, 8), gold_mat, Vector3(0.0, -0.17, 0.0))
			# 4 Eisen-Klauen fassen den leuchtenden Facetten-Kristall ein
			for claw_ang: float in [45.0, 135.0, 225.0, 315.0]:
				var rad: float = deg_to_rad(claw_ang)
				_add_mesh(parent, _box(Vector3(0.10, 0.48, 0.10)), iron_mat, Vector3(cos(rad) * 0.34, 0.06, sin(rad) * 0.34), Vector3(sin(rad) * 16.0, 0.0, -cos(rad) * 16.0))
			_add_mesh(parent, _box(Vector3(0.38, 0.58, 0.38)), rune_mat, Vector3(0.0, 0.28, 0.0), Vector3(0.0, 45.0, 0.0), Vector3.ONE, "", false)
			_add_mesh(parent, _prism(Vector3(0.44, 0.36, 0.44)), beacon_mat, Vector3(0.0, 0.68, 0.0), Vector3(0.0, 45.0, 0.0), Vector3.ONE, "", false)
			_add_mesh(parent, _cyl(0.42, 0.42, 0.05, 8), gold_mat, Vector3(0.0, 0.14, 0.0))
			return parent

		PartData.MeshType.POWDER_BARREL:
			_add_mesh(parent, _cyl(0.36, 0.35, 0.84, 10), oak_mat, Vector3.ZERO)
			_add_mesh(parent, _cyl(0.41, 0.41, 0.38, 10), oak_mat, Vector3.ZERO)
			_add_mesh(parent, _cyl(0.43, 0.43, 0.09, 10), iron_mat, Vector3(0.0, 0.27, 0.0))
			_add_mesh(parent, _cyl(0.43, 0.43, 0.09, 10), iron_mat, Vector3(0.0, -0.27, 0.0))
			_add_mesh(parent, _cyl(0.435, 0.435, 0.22, 10), MedievalMaterials.get_material(MedievalMaterials.MatType.CRIMSON_CLOTH), Vector3.ZERO)
			_add_mesh(parent, _cyl(0.08, 0.08, 0.06, 8), gold_mat, Vector3(0.0, 0.43, 0.0))
			_add_mesh(parent, _box(Vector3(0.05, 0.22, 0.05)), dark_wood, Vector3(0.05, 0.52, 0.0), Vector3(0.0, 0.0, -24.0))
			_add_mesh(parent, _sphere(0.13, 8, 6), fire_mat, Vector3(0.11, 0.62, 0.0), Vector3.ZERO, Vector3.ONE, "", false)
			return parent

	return parent


static func build_enemy_visual(parent: Node3D, data: EnemyData) -> void:
	var primary_mat: StandardMaterial3D = MedievalMaterials.make_tinted_pbr(MedievalMaterials.MatType.CRIMSON_CLOTH, data.primary_color)
	var iron_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FORGED_IRON)
	var oak_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var gold_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.BURNISHED_GOLD)
	var skin_mat: StandardMaterial3D = make_material(Color(0.88, 0.73, 0.6, 1.0), 0.0, 0.0, 0.78)
	var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)

	match data.enemy_type:
		EnemyData.EnemyType.FOOTMAN:
			_add_mesh(parent, _cyl(0.28, 0.38, 0.85, 8), primary_mat, Vector3(0.0, 0.45, 0.0))
			_add_mesh(parent, _sphere(0.24, 10, 6), iron_mat, Vector3(0.0, 1.05, 0.0))
			_add_mesh(parent, _box(Vector3(0.10, 0.68, 0.10)), iron_mat, Vector3(0.37, 0.72, 0.28), Vector3(38.0, 0.0, 0.0))
			_add_mesh(parent, _box(Vector3(0.12, 0.56, 0.46)), oak_mat, Vector3(-0.37, 0.58, 0.16))
			_add_mesh(parent, _sphere(0.10, 6, 4), gold_mat, Vector3(-0.42, 0.58, 0.16))

		EnemyData.EnemyType.ARCHER:
			var hood_mat: StandardMaterial3D = MedievalMaterials.make_tinted_pbr(MedievalMaterials.MatType.MOSS_GROUND, Color(0.26, 0.42, 0.24, 1.0))
			_add_mesh(parent, _cyl(0.24, 0.32, 0.82, 8), hood_mat, Vector3(0.0, 0.42, 0.0))
			_add_mesh(parent, _sphere(0.21, 8, 6), skin_mat, Vector3(0.0, 0.98, 0.0))
			_add_mesh(parent, _prism(Vector3(0.48, 0.36, 0.48)), primary_mat, Vector3(0.0, 1.18, 0.0))
			_add_mesh(parent, _box(Vector3(0.08, 0.78, 0.12)), oak_mat, Vector3(0.28, 0.68, 0.32))

		EnemyData.EnemyType.LANCER:
			_add_mesh(parent, _box(Vector3(0.64, 0.58, 1.32)), oak_mat, Vector3(0.0, 0.56, 0.0))
			_add_mesh(parent, _box(Vector3(0.36, 0.56, 0.44)), oak_mat, Vector3(0.0, 0.96, 0.52), Vector3(-25.0, 0.0, 0.0))
			_add_mesh(parent, _cyl(0.26, 0.30, 0.76, 8), primary_mat, Vector3(0.0, 1.15, -0.05))
			_add_mesh(parent, _sphere(0.23, 8, 6), iron_mat, Vector3(0.0, 1.68, -0.05))
			_add_mesh(parent, _prism(Vector3(0.18, 0.28, 0.18)), gold_mat, Vector3(0.0, 1.92, -0.05))
			_add_mesh(parent, _cyl(0.05, 0.08, 2.1, 6), iron_mat, Vector3(0.38, 1.05, 0.65), Vector3(84.0, 0.0, 0.0))

		EnemyData.EnemyType.SIEGE_CATAPULT:
			_add_mesh(parent, _box(Vector3(1.55, 0.36, 1.90)), oak_mat, Vector3(0.0, 0.42, 0.0))
			for wx: float in [-0.84, 0.84]:
				for wz: float in [-0.64, 0.64]:
					_add_mesh(parent, _cyl(0.36, 0.36, 0.20, 12), iron_mat, Vector3(wx, 0.36, wz), Vector3(0.0, 0.0, 90.0))
			_add_mesh(parent, _box(Vector3(0.20, 0.92, 0.26)), oak_mat, Vector3(-0.52, 0.88, 0.1))
			_add_mesh(parent, _box(Vector3(0.20, 0.92, 0.26)), oak_mat, Vector3(0.52, 0.88, 0.1))
			_add_mesh(parent, _box(Vector3(0.22, 0.16, 1.72)), primary_mat, Vector3(0.0, 1.06, -0.15), Vector3(28.0, 0.0, 0.0))
			_add_mesh(parent, _sphere(0.34, 10, 6), stone_mat, Vector3(0.0, 1.48, -0.76))


static func build_camp_visual(parent: Node3D) -> void:
	var tent_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.CRIMSON_CLOTH)
	var cream_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.PLASTER_HALF_TIMBER)
	var oak_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.LIGHT_TIMBER)
	var dark_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var iron_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FORGED_IRON)
	var gold_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.BURNISHED_GOLD)

	_add_mesh(parent, _box(Vector3(2.12, 0.14, 2.12)), dark_mat, Vector3(0.0, 0.07, 0.0))
	_add_mesh(parent, _box(Vector3(1.95, 0.92, 1.95)), cream_mat, Vector3(0.0, 0.52, 0.0))
	_add_mesh(parent, _prism(Vector3(2.30, 1.22, 2.30)), tent_mat, Vector3(0.0, 1.54, 0.0))
	# Zelteingang-Flügel & Firstbalken
	_add_mesh(parent, _box(Vector3(0.16, 0.14, 2.34)), dark_mat, Vector3(0.0, 2.14, 0.0))
	_add_mesh(parent, _box(Vector3(0.68, 0.84, 0.10)), dark_mat, Vector3(0.0, 0.50, 0.98))
	_add_wall_lantern(parent, Vector3(0.56, 0.92, 1.12), Vector3(0.0, 0.0, 0.16))
	_add_pennant_flag(parent, Vector3(0.0, 1.95, 0.0), 0.95, gold_mat, 1.0)
	# Eisenbeschlagene Vorratskisten & Fass
	_add_mesh(parent, _box(Vector3(0.68, 0.56, 0.68)), oak_mat, Vector3(1.26, 0.28, 0.72), Vector3(0.0, 18.0, 0.0))
	_add_mesh(parent, _box(Vector3(0.72, 0.10, 0.72)), iron_mat, Vector3(1.26, 0.44, 0.72), Vector3(0.0, 18.0, 0.0))
	_add_mesh(parent, _cyl(0.28, 0.26, 0.62, 8), oak_mat, Vector3(-1.20, 0.31, -0.68))
	_add_mesh(parent, _cyl(0.30, 0.30, 0.07, 8), iron_mat, Vector3(-1.20, 0.48, -0.68))


static func build_half_timber_house(parent: Node3D, slate_roof: bool = false, scale_factor: float = 1.0) -> void:
	var plaster_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.PLASTER_HALF_TIMBER)
	var beam_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)
	var iron_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FORGED_IRON)
	var roof_mat: StandardMaterial3D = MedievalMaterials.get_material(
		MedievalMaterials.MatType.SLATE_ROOF if slate_roof else MedievalMaterials.MatType.THATCH_ROOF
	)

	var root: Node3D = Node3D.new()
	root.scale = Vector3(scale_factor, scale_factor, scale_factor)
	parent.add_child(root)

	_add_mesh(root, _box(Vector3(3.06, 0.44, 2.66)), stone_mat, Vector3(0.0, 0.22, 0.0))
	_add_mesh(root, _box(Vector3(2.8, 1.88, 2.4)), plaster_mat, Vector3(0.0, 1.34, 0.0))

	# Fachwerk-Vertikal-, Horizontal- und Diagonalstreben
	for bx: float in [-1.41, 0.0, 1.41]:
		_add_mesh(root, _box(Vector3(0.16, 1.92, 2.48)), beam_mat, Vector3(bx, 1.34, 0.0))
	for bz: float in [-1.21, 1.21]:
		_add_mesh(root, _box(Vector3(2.90, 0.16, 0.16)), beam_mat, Vector3(0.0, 2.24, bz))
		_add_mesh(root, _box(Vector3(2.90, 0.16, 0.16)), beam_mat, Vector3(0.0, 1.32, bz))
		for sx: float in [-1.0, 1.0]:
			_add_mesh(root, _box(Vector3(0.11, 0.96, 0.12)), beam_mat, Vector3(sx * 0.72, 1.78, bz), Vector3(0.0, 0.0, 38.0 * sx))

	# Satteldach + Firstbalken + Ortgangbalken + gestufter Schornstein
	_add_mesh(root, _prism(Vector3(3.40, 1.60, 2.90)), roof_mat, Vector3(0.0, 3.04, 0.0))
	_add_mesh(root, _box(Vector3(0.20, 0.18, 3.06)), beam_mat, Vector3(0.0, 3.84, 0.0))
	for gz: float in [-1.46, 1.46]:
		_add_mesh(root, _box(Vector3(2.10, 0.12, 0.12)), beam_mat, Vector3(-0.84, 3.04, gz), Vector3(0.0, 0.0, 44.0))
		_add_mesh(root, _box(Vector3(2.10, 0.12, 0.12)), beam_mat, Vector3(0.84, 3.04, gz), Vector3(0.0, 0.0, -44.0))
	_add_mesh(root, _box(Vector3(0.48, 1.38, 0.48)), stone_mat, Vector3(0.85, 3.30, -0.55))
	_add_mesh(root, _box(Vector3(0.60, 0.14, 0.60)), iron_mat, Vector3(0.85, 4.00, -0.55))

	# Tuer mit Eisenbeschlag + Wandlaterne + Fenster mit Laeden
	_add_mesh(root, _box(Vector3(0.74, 1.16, 0.16)), beam_mat, Vector3(0.0, 0.86, 1.22))
	_add_mesh(root, _box(Vector3(0.62, 0.09, 0.19)), iron_mat, Vector3(0.0, 1.12, 1.23))
	_add_mesh(root, _box(Vector3(0.62, 0.09, 0.19)), iron_mat, Vector3(0.0, 0.64, 1.23))
	_add_wall_lantern(root, Vector3(0.56, 1.24, 1.42), Vector3(0.0, 0.0, 0.20))

	_add_shuttered_window(root, Vector3(-0.76, 1.76, 1.23), 0.0, Vector2(0.85, 0.85))
	_add_shuttered_window(root, Vector3(0.76, 1.76, 1.23), 0.0, Vector2(0.85, 0.85))
	_add_shuttered_window(root, Vector3(1.44, 1.56, 0.0), 90.0, Vector2(0.95, 0.95))
	_add_shuttered_window(root, Vector3(-1.44, 1.56, 0.0), -90.0, Vector2(0.95, 0.95))


static func build_barn(parent: Node3D) -> void:
	var timber_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.LIGHT_TIMBER)
	var dark_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var thatch_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.THATCH_ROOF)
	var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)
	var iron_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FORGED_IRON)

	_add_mesh(parent, _box(Vector3(3.86, 0.36, 3.06)), stone_mat, Vector3(0.0, 0.18, 0.0))
	_add_mesh(parent, _box(Vector3(3.6, 1.92, 2.8)), timber_mat, Vector3(0.0, 1.26, 0.0))
	_add_iron_corner_brackets(parent, 1.82, 1.42, [0.56, 2.04], iron_mat)

	# Strohdach + dunkler Firstbalken + gekreuzte Giebelhoelzer
	_add_mesh(parent, _prism(Vector3(4.06, 1.64, 3.24)), thatch_mat, Vector3(0.0, 2.98, 0.0))
	_add_mesh(parent, _box(Vector3(0.22, 0.18, 3.36)), dark_mat, Vector3(0.0, 3.80, 0.0))
	_add_mesh(parent, _box(Vector3(0.14, 0.82, 0.14)), dark_mat, Vector3(0.0, 3.92, 1.56), Vector3(0.0, 0.0, 36.0))
	_add_mesh(parent, _box(Vector3(0.14, 0.82, 0.14)), dark_mat, Vector3(0.0, 3.92, 1.56), Vector3(0.0, 0.0, -36.0))

	# Doppeltor mit Z-Streben & Eisenbaendern + beleuchtete Heubodenluke
	_add_mesh(parent, _box(Vector3(1.44, 1.48, 0.18)), dark_mat, Vector3(0.0, 0.96, 1.42))
	_add_mesh(parent, _box(Vector3(0.12, 1.40, 0.22)), iron_mat, Vector3(0.0, 0.96, 1.43))
	_add_mesh(parent, _box(Vector3(1.36, 0.10, 0.22)), iron_mat, Vector3(0.0, 1.38, 1.43))
	_add_mesh(parent, _box(Vector3(1.36, 0.10, 0.22)), iron_mat, Vector3(0.0, 0.56, 1.43))
	_add_shuttered_window(parent, Vector3(0.0, 2.58, 1.48), 0.0, Vector2(0.95, 0.85))
	_add_shuttered_window(parent, Vector3(1.83, 1.42, 0.0), 90.0, Vector2(0.90, 0.80))

	# Heuballen mit Holzlatte
	_add_mesh(parent, _box(Vector3(0.84, 0.56, 0.62)), thatch_mat, Vector3(2.18, 0.45, 0.8), Vector3(0.0, 25.0, 0.0))
	_add_mesh(parent, _box(Vector3(0.88, 0.08, 0.66)), dark_mat, Vector3(2.18, 0.46, 0.8), Vector3(0.0, 25.0, 0.0))


static func build_windmill(parent: Node3D) -> Node3D:
	var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)
	var plaster_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.PLASTER_HALF_TIMBER)
	var oak_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var slate_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.SLATE_ROOF)
	var sail_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.PLASTER_HALF_TIMBER)
	var iron_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FORGED_IRON)
	var gold_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.BURNISHED_GOLD)

	_add_mesh(parent, _cyl(1.48, 1.56, 0.24, 10), stone_mat, Vector3(0.0, 0.12, 0.0))
	_add_mesh(parent, _cyl(1.15, 1.45, 1.2, 10), stone_mat, Vector3(0.0, 0.65, 0.0))
	_add_mesh(parent, _cyl(1.18, 1.18, 0.14, 10), oak_mat, Vector3(0.0, 1.25, 0.0))
	_add_mesh(parent, _cyl(0.85, 1.15, 2.8, 10), plaster_mat, Vector3(0.0, 2.6, 0.0))
	_add_mesh(parent, _cyl(0.98, 0.98, 0.12, 10), oak_mat, Vector3(0.0, 2.65, 0.0))
	_add_mesh(parent, _cyl(0.15, 1.10, 1.30, 10), slate_mat, Vector3(0.0, 4.58, 0.0))
	_add_mesh(parent, _cyl(0.04, 0.05, 0.55, 6), iron_mat, Vector3(0.0, 5.40, 0.0))
	_add_mesh(parent, _sphere(0.12, 8, 6), gold_mat, Vector3(0.0, 5.66, 0.0))

	# Tuer + Laterne + warm beleuchtete Turmfenster
	_add_mesh(parent, _box(Vector3(0.68, 1.05, 0.22)), oak_mat, Vector3(0.0, 0.62, 1.26))
	_add_wall_lantern(parent, Vector3(0.52, 1.10, 1.40), Vector3(0.0, 0.0, 0.18))
	_add_shuttered_window(parent, Vector3(0.95, 2.15, 0.45), 65.0, Vector2(0.75, 0.75))
	_add_shuttered_window(parent, Vector3(-0.95, 2.15, 0.45), -65.0, Vector2(0.75, 0.75))

	var hub: Node3D = Node3D.new()
	hub.name = "SailHub"
	hub.position = Vector3(0.0, 3.45, 1.05)
	parent.add_child(hub)
	_add_mesh(hub, _cyl(0.17, 0.17, 0.48, 8), iron_mat, Vector3.ZERO, Vector3(90.0, 0.0, 0.0))
	_add_mesh(hub, _sphere(0.16, 8, 6), gold_mat, Vector3(0.0, 0.0, 0.22))
	for rot_z: float in [0.0, 90.0, 180.0, 270.0]:
		var arm_pivot: Node3D = Node3D.new()
		arm_pivot.rotation_degrees = Vector3(0.0, 0.0, rot_z)
		hub.add_child(arm_pivot)
		_add_mesh(arm_pivot, _box(Vector3(0.12, 2.18, 0.10)), oak_mat, Vector3(0.0, 1.12, 0.0))
		_add_mesh(arm_pivot, _box(Vector3(0.56, 1.56, 0.045)), sail_mat, Vector3(0.32, 1.26, 0.025))
		for rung_y: float in [0.64, 1.05, 1.46, 1.88]:
			_add_mesh(arm_pivot, _box(Vector3(0.62, 0.06, 0.07)), oak_mat, Vector3(0.30, rung_y, 0.04))
	return hub


static func build_market_stall(parent: Node3D) -> void:
	var oak_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.LIGHT_TIMBER)
	var dark_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var cloth_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.CRIMSON_CLOTH)
	var cream_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.PLASTER_HALF_TIMBER)
	var blue_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.BANNER_BLUE)
	var gold_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.BURNISHED_GOLD)

	_add_mesh(parent, _box(Vector3(2.24, 0.72, 1.18)), oak_mat, Vector3(0.0, 0.36, 0.0))
	_add_mesh(parent, _box(Vector3(2.36, 0.10, 1.28)), dark_mat, Vector3(0.0, 0.73, 0.0))
	for px: float in [-0.98, 0.98]:
		for pz: float in [-0.48, 0.48]:
			_add_mesh(parent, _cyl(0.06, 0.065, 1.94, 6), dark_mat, Vector3(px, 0.97, pz))
	# Gestreifte Markise + Stirnvolant + Wimpel
	_add_mesh(parent, _box(Vector3(2.48, 0.13, 1.48)), cloth_mat, Vector3(0.0, 1.94, 0.0), Vector3(12.0, 0.0, 0.0))
	for stripe_x: float in [-0.72, 0.0, 0.72]:
		_add_mesh(parent, _box(Vector3(0.32, 0.15, 1.50)), cream_mat, Vector3(stripe_x, 1.95, 0.0), Vector3(12.0, 0.0, 0.0))
	_add_mesh(parent, _box(Vector3(2.48, 0.22, 0.06)), cloth_mat, Vector3(0.0, 1.72, 0.72))
	_add_pennant_flag(parent, Vector3(0.98, 1.92, 0.48), 0.75, blue_mat, 1.0)
	_add_wall_lantern(parent, Vector3(-1.02, 1.42, 0.62), Vector3(0.0, 0.0, 0.14))

	# Waren auf dem Tresen
	_add_mesh(parent, _box(Vector3(0.55, 0.36, 0.55)), blue_mat, Vector3(-0.55, 0.94, 0.0))
	_add_mesh(parent, _cyl(0.22, 0.24, 0.44, 8), gold_mat, Vector3(0.45, 0.96, 0.0))
	_add_mesh(parent, _cyl(0.14, 0.14, 0.58, 8), cloth_mat, Vector3(0.0, 0.90, 0.12), Vector3(0.0, 0.0, 90.0))


static func build_stone_well(parent: Node3D) -> void:
	var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.COBBLESTONE)
	var water_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WATER_STREAM)
	var oak_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var slate_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.SLATE_ROOF)
	var iron_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FORGED_IRON)
	var gold_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.BURNISHED_GOLD)

	_add_mesh(parent, _cyl(1.22, 1.28, 0.14, 12), stone_mat, Vector3(0.0, 0.07, 0.0))
	_add_mesh(parent, _cyl(0.94, 1.04, 0.78, 12), stone_mat, Vector3(0.0, 0.44, 0.0))
	_add_mesh(parent, _cyl(1.04, 1.00, 0.14, 12), stone_mat, Vector3(0.0, 0.80, 0.0))
	_add_mesh(parent, _cyl(0.99, 0.99, 0.08, 12), iron_mat, Vector3(0.0, 0.54, 0.0))
	_add_mesh(parent, _cyl(0.75, 0.75, 0.12, 12), water_mat, Vector3(0.0, 0.76, 0.0))

	_add_mesh(parent, _box(Vector3(0.13, 1.48, 0.13)), oak_mat, Vector3(-0.78, 1.40, 0.0))
	_add_mesh(parent, _box(Vector3(0.13, 1.48, 0.13)), oak_mat, Vector3(0.78, 1.40, 0.0))
	# Winde mit Kurbel und haengendem Holzeimer
	_add_mesh(parent, _cyl(0.10, 0.10, 1.62, 8), oak_mat, Vector3(0.0, 1.44, 0.0), Vector3(0.0, 0.0, 90.0))
	_add_mesh(parent, _box(Vector3(0.22, 0.07, 0.07)), iron_mat, Vector3(0.92, 1.44, 0.08))
	_add_mesh(parent, _cyl(0.18, 0.14, 0.28, 8), oak_mat, Vector3(0.0, 1.08, 0.0))
	_add_mesh(parent, _cyl(0.19, 0.19, 0.05, 8), iron_mat, Vector3(0.0, 1.18, 0.0))

	_add_mesh(parent, _prism(Vector3(2.10, 0.84, 1.50)), slate_mat, Vector3(0.0, 2.32, 0.0))
	_add_mesh(parent, _box(Vector3(0.14, 0.12, 1.60)), oak_mat, Vector3(0.0, 2.74, 0.0))
	_add_mesh(parent, _sphere(0.11, 8, 6), gold_mat, Vector3(0.0, 2.86, 0.0))


static func build_wooden_cart(parent: Node3D) -> void:
	var oak_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.LIGHT_TIMBER)
	var dark_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var iron_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FORGED_IRON)
	var thatch_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.THATCH_ROOF)

	_add_mesh(parent, _box(Vector3(1.25, 0.55, 1.85)), oak_mat, Vector3(0.0, 0.62, 0.0))
	_add_mesh(parent, _box(Vector3(1.32, 0.10, 1.92)), dark_mat, Vector3(0.0, 0.88, 0.0))
	_add_mesh(parent, _box(Vector3(0.96, 0.45, 1.25)), thatch_mat, Vector3(0.0, 1.00, 0.0))
	_add_mesh(parent, _box(Vector3(0.10, 0.10, 1.1)), dark_mat, Vector3(-0.35, 0.45, 1.35))
	_add_mesh(parent, _box(Vector3(0.10, 0.10, 1.1)), dark_mat, Vector3(0.35, 0.45, 1.35))
	_add_mesh(parent, _box(Vector3(0.86, 0.09, 0.10)), iron_mat, Vector3(0.0, 0.45, 1.84))
	for wx: float in [-0.72, 0.72]:
		for wz: float in [-0.55, 0.55]:
			_add_mesh(parent, _cyl(0.36, 0.36, 0.14, 10), iron_mat, Vector3(wx, 0.36, wz), Vector3(0.0, 0.0, 90.0))
			_add_mesh(parent, _cyl(0.24, 0.24, 0.16, 8), dark_mat, Vector3(wx, 0.36, wz), Vector3(0.0, 0.0, 90.0))


static func build_watchtower(parent: Node3D) -> void:
	var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)
	var oak_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var banner_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.BANNER_BLUE)
	var iron_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FORGED_IRON)

	_add_mesh(parent, _box(Vector3(2.40, 0.40, 2.40)), stone_mat, Vector3(0.0, 0.20, 0.0))
	_add_mesh(parent, _box(Vector3(2.10, 3.20, 2.10)), stone_mat, Vector3(0.0, 1.65, 0.0))
	_add_iron_corner_brackets(parent, 1.06, 1.06, [0.55, 2.85], iron_mat)

	# Schiessscharten / beleuchtete Wachtfenster + Wandlaterne
	_add_shuttered_window(parent, Vector3(0.0, 2.25, 1.07), 0.0, Vector2(0.70, 0.90))
	_add_shuttered_window(parent, Vector3(1.07, 2.25, 0.0), 90.0, Vector2(0.70, 0.90))
	_add_wall_lantern(parent, Vector3(0.0, 1.35, 1.24), Vector3(0.0, 0.0, 0.18))

	# Auskragende Hoelzerne Wehrgang-Galerie mit Strebepfeilern & Zinnen
	_add_mesh(parent, _box(Vector3(2.54, 0.44, 2.54)), oak_mat, Vector3(0.0, 3.38, 0.0))
	for sx: float in [-0.75, 0.75]:
		_add_mesh(parent, _box(Vector3(0.18, 0.48, 0.24)), oak_mat, Vector3(sx, 3.04, 1.12), Vector3(28.0, 0.0, 0.0))
		_add_mesh(parent, _box(Vector3(0.18, 0.48, 0.24)), oak_mat, Vector3(sx, 3.04, -1.12), Vector3(-28.0, 0.0, 0.0))

	for cx: float in [-1.04, 0.0, 1.04]:
		for cz: float in [-1.04, 0.0, 1.04]:
			if cx == 0.0 and cz == 0.0:
				continue
			var is_corner: bool = (cx != 0.0 and cz != 0.0)
			var m_size: Vector3 = Vector3(0.46, 0.58, 0.46) if is_corner else Vector3(0.36, 0.44, 0.36)
			_add_mesh(parent, _box(m_size), stone_mat, Vector3(cx, 3.84, cz))

	_add_pennant_flag(parent, Vector3(0.0, 3.55, 0.0), 1.65, banner_mat, 1.0)


static func build_stone_wall(parent: Node3D, length: float = 2.8) -> void:
	var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)
	var iron_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FORGED_IRON)
	var banner_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.CRIMSON_CLOTH)

	_add_mesh(parent, _box(Vector3(length + 0.18, 0.34, 0.88)), stone_mat, Vector3(0.0, 0.17, 0.0))
	_add_mesh(parent, _box(Vector3(length, 1.35, 0.72)), stone_mat, Vector3(0.0, 0.96, 0.0))
	_add_iron_corner_brackets(parent, length * 0.49, 0.37, [0.45, 1.48], iron_mat)

	var merlon_count: int = maxi(int(length / 0.85), 2)
	for i: int in range(merlon_count):
		var t: float = (float(i) + 0.5) / float(merlon_count)
		var mx: float = lerpf(-length * 0.42, length * 0.42, t)
		_add_mesh(parent, _box(Vector3(0.42, 0.38, 0.76)), stone_mat, Vector3(mx, 1.82, 0.0))
		_add_mesh(parent, _box(Vector3(0.48, 0.09, 0.82)), iron_mat, Vector3(mx, 2.02, 0.0))

	_add_pennant_flag(parent, Vector3(0.0, 1.60, 0.0), 1.25, banner_mat, 1.0)


static func build_wood_fence(parent: Node3D) -> void:
	var oak_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.LIGHT_TIMBER)
	var dark_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var iron_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FORGED_IRON)
	for x_pos: float in [-0.9, 0.0, 0.9]:
		_add_mesh(parent, _box(Vector3(0.17, 0.98, 0.17)), oak_mat, Vector3(x_pos, 0.49, 0.0))
		_add_mesh(parent, _prism(Vector3(0.20, 0.16, 0.20)), dark_mat, Vector3(x_pos, 1.05, 0.0))
	_add_mesh(parent, _box(Vector3(2.24, 0.12, 0.09)), oak_mat, Vector3(0.0, 0.74, 0.0))
	_add_mesh(parent, _box(Vector3(2.24, 0.12, 0.09)), oak_mat, Vector3(0.0, 0.36, 0.0))
	_add_mesh(parent, _box(Vector3(1.10, 0.09, 0.08)), dark_mat, Vector3(0.0, 0.55, 0.02), Vector3(0.0, 0.0, 22.0))
	_add_mesh(parent, _box(Vector3(0.22, 0.15, 0.13)), iron_mat, Vector3(0.0, 0.74, 0.0))


static func build_barricade(parent: Node3D) -> void:
	var oak_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var iron_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FORGED_IRON)
	var steel_mat: StandardMaterial3D = _get_steel_edge_mat()
	_add_mesh(parent, _box(Vector3(2.35, 0.72, 0.46)), oak_mat, Vector3(0.0, 0.36, 0.0))
	_add_mesh(parent, _box(Vector3(2.40, 0.12, 0.50)), iron_mat, Vector3(0.0, 0.66, 0.0))
	for x_pos: float in [-0.75, -0.25, 0.25, 0.75]:
		_add_mesh(parent, _cyl(0.06, 0.085, 1.30, 6), oak_mat, Vector3(x_pos, 0.65, 0.32), Vector3(58.0, 0.0, 0.0))
		_add_mesh(parent, _prism(Vector3(0.16, 0.30, 0.16)), steel_mat, Vector3(x_pos, 1.00, 0.80), Vector3(58.0, 0.0, 0.0))


static func build_torch_post(parent: Node3D, with_light: bool = true) -> void:
	var oak_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var iron_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FORGED_IRON)
	var fire_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FIRE_GLOW)

	_add_mesh(parent, _cyl(0.08, 0.11, 2.2, 7), oak_mat, Vector3(0.0, 1.1, 0.0))
	_add_mesh(parent, _cyl(0.18, 0.12, 0.22, 8), iron_mat, Vector3(0.0, 2.2, 0.0))
	_add_mesh(parent, _sphere(0.16, 8, 6), fire_mat, Vector3(0.0, 2.38, 0.0), Vector3.ZERO, Vector3.ONE, "", false)

	if with_light:
		var torch_light: OmniLight3D = OmniLight3D.new()
		torch_light.light_color = Color(1.0, 0.62, 0.24, 1.0)
		torch_light.light_energy = 2.0
		torch_light.omni_range = 10.5
		torch_light.position = Vector3(0.0, 2.65, 0.0)
		parent.add_child(torch_light)

	var flames: CPUParticles3D = CPUParticles3D.new()
	flames.amount = 8
	flames.lifetime = 0.45
	flames.direction = Vector3.UP
	flames.spread = 20.0
	flames.initial_velocity_min = 1.4
	flames.initial_velocity_max = 2.8
	flames.gravity = Vector3(0.0, 1.8, 0.0)
	flames.scale_amount_min = 0.10
	flames.scale_amount_max = 0.20
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3.ONE
	box.material = fire_mat
	flames.mesh = box
	flames.position = Vector3(0.0, 2.42, 0.0)
	parent.add_child(flames)


static func build_pine_tree(parent: Node3D, scale_factor: float = 1.0) -> void:
	var trunk_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var leaf_mat: StandardMaterial3D = MedievalMaterials.make_tinted_pbr(MedievalMaterials.MatType.MOSS_GROUND, Color(0.19, 0.34, 0.18, 1.0))

	var root: Node3D = Node3D.new()
	root.scale = Vector3(scale_factor, scale_factor, scale_factor)
	parent.add_child(root)

	_add_mesh(root, _cyl(0.22, 0.32, 1.8, 7), trunk_mat, Vector3(0.0, 0.9, 0.0))
	_add_mesh(root, _cyl(0.15, 1.55, 2.2, 8), leaf_mat, Vector3(0.0, 2.5, 0.0))
	_add_mesh(root, _cyl(0.12, 1.25, 1.9, 8), leaf_mat, Vector3(0.0, 3.7, 0.0))
	_add_mesh(root, _cyl(0.06, 0.85, 1.5, 8), leaf_mat, Vector3(0.0, 4.7, 0.0))


static func build_oak_tree(parent: Node3D, scale_factor: float = 1.0) -> void:
	var trunk_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var leaf_mat: StandardMaterial3D = MedievalMaterials.make_tinted_pbr(MedievalMaterials.MatType.MOSS_GROUND, Color(0.29, 0.44, 0.22, 1.0))

	var root: Node3D = Node3D.new()
	root.scale = Vector3(scale_factor, scale_factor, scale_factor)
	parent.add_child(root)

	_add_mesh(root, _cyl(0.26, 0.40, 2.1, 8), trunk_mat, Vector3(0.0, 1.05, 0.0))
	_add_mesh(root, _sphere(1.25, 10, 6), leaf_mat, Vector3(0.0, 2.8, 0.0))
	_add_mesh(root, _sphere(0.95, 9, 6), leaf_mat, Vector3(0.75, 2.55, 0.4))
	_add_mesh(root, _sphere(0.90, 9, 6), leaf_mat, Vector3(-0.72, 2.6, -0.35))


static func build_rock_cluster(parent: Node3D, scale_factor: float = 1.0) -> void:
	var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)
	var root: Node3D = Node3D.new()
	root.scale = Vector3(scale_factor, scale_factor, scale_factor)
	parent.add_child(root)
	_add_mesh(root, _box(Vector3(1.5, 1.05, 1.3)), stone_mat, Vector3(0.0, 0.5, 0.0), Vector3(8.0, 18.0, 5.0))
	_add_mesh(root, _box(Vector3(0.95, 0.72, 0.90)), stone_mat, Vector3(0.85, 0.34, 0.45), Vector3(-6.0, 42.0, 12.0))


static func build_boss_visual(parent: Node3D, data: BossData) -> Dictionary:
	var result: Dictionary = {"spin": null, "beams": null, "pods": [], "orbit": null}
	var iron_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FORGED_IRON)
	var gold_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.BURNISHED_GOLD)
	var wood_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)
	var fire_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FIRE_GLOW)
	var rune_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.RUNE_GLOW)
	var primary_mat: StandardMaterial3D = MedievalMaterials.make_tinted_pbr(MedievalMaterials.MatType.CRIMSON_CLOTH, data.primary_color)

	match data.archetype:
		BossData.BossArchetype.HARVEST_WAGON:
			_add_mesh(parent, _box(Vector3(2.2, 1.1, 3.2)), wood_mat, Vector3(0.0, 0.9, 0.0))
			_add_mesh(parent, _box(Vector3(2.4, 0.45, 2.8)), iron_mat, Vector3(0.0, 1.55, -0.1))
			_add_mesh(parent, _prism(Vector3(2.4, 1.1, 1.4)), iron_mat, Vector3(0.0, 0.9, 1.95), Vector3(90.0, 0.0, 0.0))
			for wx: float in [-1.25, 1.25]:
				for wz: float in [-1.0, 1.0]:
					_add_mesh(parent, _cyl(0.55, 0.55, 0.25, 12), iron_mat, Vector3(wx, 0.55, wz), Vector3(0.0, 0.0, 90.0))

		BossData.BossArchetype.PYRO_CART:
			_add_mesh(parent, _box(Vector3(2.1, 0.85, 2.8)), wood_mat, Vector3(0.0, 0.85, 0.0))
			_add_mesh(parent, _cyl(0.85, 0.85, 2.1, 12), iron_mat, Vector3(0.0, 1.65, -0.1), Vector3(90.0, 0.0, 0.0))
			_add_mesh(parent, _sphere(0.65, 10, 8), fire_mat, Vector3(0.0, 2.35, 0.0))
			for wx: float in [-1.15, 1.15]:
				for wz: float in [-0.9, 0.9]:
					_add_mesh(parent, _cyl(0.48, 0.48, 0.22, 10), gold_mat, Vector3(wx, 0.48, wz), Vector3(0.0, 0.0, 90.0))

		BossData.BossArchetype.SHIELD_COLOSSUS:
			_add_mesh(parent, _box(Vector3(2.2, 2.6, 1.6)), iron_mat, Vector3(0.0, 1.4, -0.2))
			_add_mesh(parent, _sphere(0.62, 10, 6), gold_mat, Vector3(0.0, 2.95, -0.1))
			_add_mesh(parent, _box(Vector3(3.1, 2.8, 0.35)), gold_mat, Vector3(0.0, 1.45, 1.05))
			_add_mesh(parent, _box(Vector3(2.6, 2.3, 0.42)), iron_mat, Vector3(0.0, 1.45, 1.12))

		BossData.BossArchetype.FOREST_SAW:
			_add_mesh(parent, _box(Vector3(2.4, 1.2, 2.8)), wood_mat, Vector3(0.0, 0.95, 0.0))
			var saw_pivot: Node3D = Node3D.new()
			saw_pivot.name = "SawPivot"
			saw_pivot.position = Vector3(0.0, 1.0, 0.4)
			parent.add_child(saw_pivot)
			_add_mesh(saw_pivot, _cyl(1.85, 1.85, 0.14, 16), iron_mat, Vector3.ZERO)
			for i: int in range(8):
				var ang: float = (float(i) / 8.0) * TAU
				_add_mesh(saw_pivot, _prism(Vector3(0.45, 0.55, 0.16)), gold_mat, Vector3(cos(ang) * 1.95, 0.0, sin(ang) * 1.95), Vector3(0.0, -rad_to_deg(ang), 90.0))
			result["spin"] = saw_pivot

		BossData.BossArchetype.GRANITE_BREAKER:
			_add_mesh(parent, _box(Vector3(2.4, 2.8, 2.0)), stone_mat, Vector3(0.0, 1.5, 0.0))
			_add_mesh(parent, _box(Vector3(0.9, 1.8, 0.9)), stone_mat, Vector3(-1.65, 1.35, 0.3))
			_add_mesh(parent, _box(Vector3(0.9, 1.8, 0.9)), stone_mat, Vector3(1.65, 1.35, 0.3))
			_add_mesh(parent, _box(Vector3(0.85, 0.85, 0.85)), rune_mat, Vector3(0.0, 3.15, 0.0), Vector3(45.0, 45.0, 0.0))

		BossData.BossArchetype.BELL_SHRINE:
			_add_mesh(parent, _box(Vector3(2.5, 3.4, 2.5)), stone_mat, Vector3(0.0, 1.7, 0.0))
			_add_mesh(parent, _prism(Vector3(2.9, 1.6, 2.9)), primary_mat, Vector3(0.0, 4.2, 0.0))
			_add_mesh(parent, _cyl(0.55, 0.78, 1.1, 12), gold_mat, Vector3(0.0, 2.5, 0.0))
			var beam_pivot: Node3D = Node3D.new()
			beam_pivot.position = Vector3(0.0, 1.05, 0.0)
			parent.add_child(beam_pivot)
			_add_mesh(beam_pivot, _box(Vector3(17.0, 0.28, 0.42)), fire_mat, Vector3.ZERO)
			result["beams"] = beam_pivot

		BossData.BossArchetype.IRON_TRAIN:
			_add_mesh(parent, _box(Vector3(2.2, 1.5, 3.8)), iron_mat, Vector3(0.0, 1.0, 0.0))
			_add_mesh(parent, _prism(Vector3(2.3, 1.3, 1.4)), gold_mat, Vector3(0.0, 0.95, 2.35), Vector3(90.0, 0.0, 0.0))
			var pod_list: Array[Node3D] = []
			for px: float in [-1.65, 1.65]:
				var pod: Node3D = Node3D.new()
				pod.position = Vector3(px, 1.25, 0.0)
				parent.add_child(pod)
				_add_mesh(pod, _box(Vector3(0.85, 0.75, 1.25)), wood_mat, Vector3.ZERO)
				_add_mesh(pod, _box(Vector3(1.1, 0.14, 0.2)), gold_mat, Vector3(0.0, 0.2, 0.4))
				pod_list.append(pod)
			result["pods"] = pod_list

		BossData.BossArchetype.FIRE_TREBUCHET:
			_add_mesh(parent, _box(Vector3(3.0, 0.65, 3.0)), wood_mat, Vector3(0.0, 0.4, 0.0))
			_add_mesh(parent, _box(Vector3(0.35, 3.4, 0.45)), wood_mat, Vector3(-1.0, 2.1, 0.0))
			_add_mesh(parent, _box(Vector3(0.35, 3.4, 0.45)), wood_mat, Vector3(1.0, 2.1, 0.0))
			_add_mesh(parent, _box(Vector3(0.35, 0.35, 3.6)), gold_mat, Vector3(0.0, 3.65, 0.0), Vector3(-22.0, 0.0, 0.0))
			_add_mesh(parent, _sphere(0.65, 10, 8), fire_mat, Vector3(0.0, 4.2, -1.35))

		BossData.BossArchetype.TWIN_TOWERS:
			_add_mesh(parent, _box(Vector3(2.4, 4.0, 2.4)), stone_mat, Vector3(0.0, 2.0, 0.0))
			_add_mesh(parent, _box(Vector3(2.7, 0.6, 2.7)), iron_mat, Vector3(0.0, 4.2, 0.0))
			_add_mesh(parent, _sphere(0.62, 10, 8), gold_mat, Vector3(0.0, 4.9, 0.0))

		BossData.BossArchetype.RUNE_TITAN:
			_add_mesh(parent, _sphere(1.55, 16, 10), stone_mat, Vector3(0.0, 1.85, 0.0))
			_add_mesh(parent, _cyl(1.68, 1.68, 0.32, 14), gold_mat, Vector3(0.0, 1.85, 0.0))
			_add_mesh(parent, _cyl(1.68, 1.68, 0.28, 14), iron_mat, Vector3(0.0, 1.85, 0.0), Vector3(90.0, 0.0, 0.0))
			_add_mesh(parent, _box(Vector3(0.65, 0.65, 0.65)), rune_mat, Vector3(0.0, 3.65, 0.0), Vector3(45.0, 45.0, 0.0))
			var orbit_node: Node3D = Node3D.new()
			orbit_node.position = Vector3(0.0, 1.4, 0.0)
			parent.add_child(orbit_node)
			for i: int in range(6):
				var ang: float = (float(i) / 6.0) * TAU
				_add_mesh(orbit_node, _box(Vector3(0.65, 0.65, 0.65)), rune_mat if (i % 2 == 0) else iron_mat, Vector3(cos(ang) * 2.7, 0.0, sin(ang) * 2.7))
			result["orbit"] = orbit_node

	return result


static func _make_scale_curve(points: Array[Vector2]) -> Curve:
	var curve: Curve = Curve.new()
	for pt: Vector2 in points:
		curve.add_point(pt)
	return curve


static func _get_debris_scale_curve() -> Curve:
	if _debris_scale_curve == null:
		var pts: Array[Vector2] = [
			Vector2(0.0, 0.55),
			Vector2(0.08, 1.0),
			Vector2(0.68, 0.86),
			Vector2(1.0, 0.0)
		]
		_debris_scale_curve = _make_scale_curve(pts)
	return _debris_scale_curve


static func _get_debris_profile(mat_type: MedievalMaterials.MatType) -> int:
	match mat_type:
		MedievalMaterials.MatType.DARK_OAK, MedievalMaterials.MatType.LIGHT_TIMBER, MedievalMaterials.MatType.THATCH_ROOF, MedievalMaterials.MatType.GOLDEN_WHEAT:
			return 0
		MedievalMaterials.MatType.WEATHERED_STONE, MedievalMaterials.MatType.COBBLESTONE, MedievalMaterials.MatType.SLATE_ROOF, MedievalMaterials.MatType.PLASTER_HALF_TIMBER, MedievalMaterials.MatType.MUD_ROAD, MedievalMaterials.MatType.MOSS_GROUND:
			return 1
		MedievalMaterials.MatType.FORGED_IRON, MedievalMaterials.MatType.BURNISHED_GOLD:
			return 2
		_:
			return 3


static func _get_debris_mesh(profile: int) -> Mesh:
	match profile:
		0:
			if _debris_wood_mesh == null:
				_debris_wood_mesh = _box(Vector3(0.36, 0.24, 1.75))
			return _debris_wood_mesh
		1:
			if _debris_stone_mesh == null:
				_debris_stone_mesh = _prism(Vector3(1.05, 0.78, 0.92))
			return _debris_stone_mesh
		2:
			if _debris_metal_mesh == null:
				_debris_metal_mesh = _box(Vector3(0.54, 0.24, 1.35))
			return _debris_metal_mesh
		_:
			if _debris_generic_mesh == null:
				_debris_generic_mesh = _box(Vector3(0.95, 0.6, 1.2))
			return _debris_generic_mesh


static func _get_burst_profile(color: Color) -> int:
	if color.r >= 0.85 and color.g >= 0.20 and color.g <= 0.62 and color.b <= 0.32:
		return 0
	if color.s >= 0.42 and color.v >= 0.74:
		return 1
	return 2


static func _get_burst_mesh(profile: int) -> Mesh:
	match profile:
		0:
			if _burst_ember_mesh == null:
				_burst_ember_mesh = _sphere(0.55, 6, 3)
			return _burst_ember_mesh
		1:
			if _burst_spark_mesh == null:
				_burst_spark_mesh = _box(Vector3(0.42, 1.55, 0.42))
			return _burst_spark_mesh
		_:
			if _burst_dust_mesh == null:
				_burst_dust_mesh = _box(Vector3(1.0, 0.85, 1.0))
			return _burst_dust_mesh


static func _get_burst_scale_curve(profile: int) -> Curve:
	match profile:
		0:
			if _burst_ember_scale_curve == null:
				var ember_pts: Array[Vector2] = [
					Vector2(0.0, 0.50),
					Vector2(0.16, 1.15),
					Vector2(0.65, 0.85),
					Vector2(1.0, 0.0)
				]
				_burst_ember_scale_curve = _make_scale_curve(ember_pts)
			return _burst_ember_scale_curve
		1:
			if _burst_spark_scale_curve == null:
				var spark_pts: Array[Vector2] = [
					Vector2(0.0, 0.55),
					Vector2(0.10, 1.05),
					Vector2(0.55, 0.70),
					Vector2(1.0, 0.0)
				]
				_burst_spark_scale_curve = _make_scale_curve(spark_pts)
			return _burst_spark_scale_curve
		_:
			if _burst_dust_scale_curve == null:
				var dust_pts: Array[Vector2] = [
					Vector2(0.0, 0.45),
					Vector2(0.14, 1.05),
					Vector2(0.62, 0.80),
					Vector2(1.0, 0.0)
				]
				_burst_dust_scale_curve = _make_scale_curve(dust_pts)
			return _burst_dust_scale_curve


static func _get_burst_material(is_emissive: bool) -> StandardMaterial3D:
	if is_emissive:
		if _burst_spark_mat == null:
			_burst_spark_mat = StandardMaterial3D.new()
			_burst_spark_mat.albedo_color = Color(1.45, 1.45, 1.45, 1.0)
			_burst_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_burst_spark_mat.vertex_color_use_as_albedo = true
			_burst_spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		return _burst_spark_mat
	if _burst_dust_mat == null:
		_burst_dust_mat = StandardMaterial3D.new()
		_burst_dust_mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
		_burst_dust_mat.roughness = 0.78
		_burst_dust_mat.metallic = 0.05
		_burst_dust_mat.vertex_color_use_as_albedo = true
		_burst_dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return _burst_dust_mat


static func _get_burst_gradient(profile: int, color: Color) -> Gradient:
	var key: String = "%d_%s" % [profile, color.to_html(true)]
	if _burst_gradient_cache.has(key):
		var raw_grad: Variant = _burst_gradient_cache[key]
		if is_instance_valid(raw_grad):
			var cached_grad: Gradient = raw_grad as Gradient
			if cached_grad != null:
				return cached_grad
	if _burst_gradient_cache.size() >= 128:
		_burst_gradient_cache.clear()
	var grad: Gradient = Gradient.new()
	var base: Color = Color(color.r, color.g, color.b, 1.0)
	match profile:
		0:
			grad.offsets = PackedFloat32Array([0.0, 0.24, 0.72, 1.0])
			grad.colors = PackedColorArray([
				Color(1.0, 0.94, 0.62, 1.0),
				base,
				Color(base.r * 0.85, base.g * 0.35, 0.04, 0.72),
				Color(0.25, 0.05, 0.02, 0.0)
			])
		1:
			grad.offsets = PackedFloat32Array([0.0, 0.20, 0.74, 1.0])
			grad.colors = PackedColorArray([
				Color(1.0, 0.98, 0.92, 1.0),
				base,
				Color(base.r, base.g, base.b, 0.68),
				Color(base.r * 0.6, base.g * 0.6, base.b * 0.6, 0.0)
			])
		_:
			var bright: Color = base.lightened(0.22)
			grad.offsets = PackedFloat32Array([0.0, 0.24, 0.74, 1.0])
			grad.colors = PackedColorArray([
				Color(bright.r, bright.g, bright.b, 1.0),
				base,
				Color(base.r * 0.82, base.g * 0.82, base.b * 0.82, 0.65),
				Color(base.r * 0.6, base.g * 0.6, base.b * 0.6, 0.0)
			])
	_burst_gradient_cache[key] = grad
	return grad


static func _get_shockwave_outer_mesh() -> TorusMesh:
	if _shockwave_outer_mesh == null:
		_shockwave_outer_mesh = TorusMesh.new()
		_shockwave_outer_mesh.outer_radius = 1.0
		_shockwave_outer_mesh.inner_radius = 0.86
		_shockwave_outer_mesh.rings = 32
		_shockwave_outer_mesh.ring_segments = 10
	return _shockwave_outer_mesh


static func _get_shockwave_inner_mesh() -> TorusMesh:
	if _shockwave_inner_mesh == null:
		_shockwave_inner_mesh = TorusMesh.new()
		_shockwave_inner_mesh.outer_radius = 1.0
		_shockwave_inner_mesh.inner_radius = 0.93
		_shockwave_inner_mesh.rings = 28
		_shockwave_inner_mesh.ring_segments = 8
	return _shockwave_inner_mesh


static func spawn_debris_chunks(
	parent: Node,
	world_pos: Vector3,
	mat_type: MedievalMaterials.MatType,
	amount: int = 18,
	speed: float = 8.0
) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var profile: int = _get_debris_profile(mat_type)
	var particles: CPUParticles3D = CPUParticles3D.new()
	particles.amount = maxi(1, amount)
	particles.one_shot = true
	particles.explosiveness = 0.94
	particles.direction = Vector3(0.0, 1.0, 0.0)
	particles.angle_min = -180.0
	particles.angle_max = 180.0
	particles.scale_amount_curve = _get_debris_scale_curve()
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.mesh = _get_debris_mesh(profile)
	particles.material_override = MedievalMaterials.get_material(mat_type)

	match profile:
		0:
			particles.lifetime = 0.82
			particles.spread = 86.0
			particles.initial_velocity_min = speed * 0.52
			particles.initial_velocity_max = speed * 1.32
			particles.angular_velocity_min = -480.0
			particles.angular_velocity_max = 480.0
			particles.damping_min = 1.4
			particles.damping_max = 3.0
			particles.gravity = Vector3(0.0, -17.5, 0.0)
			particles.scale_amount_min = 0.16
			particles.scale_amount_max = 0.36
		1:
			particles.lifetime = 0.74
			particles.spread = 76.0
			particles.initial_velocity_min = speed * 0.45
			particles.initial_velocity_max = speed * 1.18
			particles.angular_velocity_min = -340.0
			particles.angular_velocity_max = 340.0
			particles.damping_min = 0.8
			particles.damping_max = 1.8
			particles.gravity = Vector3(0.0, -24.0, 0.0)
			particles.scale_amount_min = 0.15
			particles.scale_amount_max = 0.34
		2:
			particles.lifetime = 0.68
			particles.spread = 92.0
			particles.initial_velocity_min = speed * 0.62
			particles.initial_velocity_max = speed * 1.38
			particles.angular_velocity_min = -540.0
			particles.angular_velocity_max = 540.0
			particles.damping_min = 0.6
			particles.damping_max = 1.4
			particles.gravity = Vector3(0.0, -25.0, 0.0)
			particles.scale_amount_min = 0.14
			particles.scale_amount_max = 0.30
		_:
			particles.lifetime = 0.75
			particles.spread = 80.0
			particles.initial_velocity_min = speed * 0.50
			particles.initial_velocity_max = speed * 1.25
			particles.angular_velocity_min = -320.0
			particles.angular_velocity_max = 320.0
			particles.damping_min = 1.0
			particles.damping_max = 2.2
			particles.gravity = Vector3(0.0, -20.0, 0.0)
			particles.scale_amount_min = 0.16
			particles.scale_amount_max = 0.34

	parent.add_child(particles)
	particles.global_position = world_pos
	particles.emitting = true
	particles.finished.connect(particles.queue_free)


static func spawn_burst_particles(
	parent: Node,
	world_pos: Vector3,
	color: Color,
	amount: int = 16,
	speed: float = 7.0,
	scale_size: float = 0.22
) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var profile: int = _get_burst_profile(color)
	var is_emissive: bool = (profile == 0 or profile == 1)
	var particles: CPUParticles3D = CPUParticles3D.new()
	particles.amount = maxi(1, amount)
	particles.one_shot = true
	particles.explosiveness = 0.94
	particles.direction = Vector3(0.0, 1.0, 0.0)
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.mesh = _get_burst_mesh(profile)
	particles.material_override = _get_burst_material(is_emissive)
	particles.scale_amount_curve = _get_burst_scale_curve(profile)
	particles.color_ramp = _get_burst_gradient(profile, color)

	match profile:
		0:
			particles.lifetime = 0.64
			particles.spread = 92.0
			particles.initial_velocity_min = speed * 0.48
			particles.initial_velocity_max = speed * 1.18
			particles.damping_min = 2.2
			particles.damping_max = 4.6
			particles.gravity = Vector3(0.0, -7.5, 0.0)
			particles.angular_velocity_min = -240.0
			particles.angular_velocity_max = 240.0
			particles.scale_amount_min = scale_size * 0.55
			particles.scale_amount_max = scale_size * 1.30
		1:
			particles.particle_flag_align_y = true
			particles.lifetime = 0.46
			particles.spread = 104.0
			particles.initial_velocity_min = speed * 0.65
			particles.initial_velocity_max = speed * 1.40
			particles.damping_min = 2.8
			particles.damping_max = 5.4
			particles.gravity = Vector3(0.0, -14.5, 0.0)
			particles.scale_amount_min = scale_size * 0.50
			particles.scale_amount_max = scale_size * 1.25
		_:
			particles.lifetime = 0.56
			particles.spread = 86.0
			particles.initial_velocity_min = speed * 0.48
			particles.initial_velocity_max = speed * 1.15
			particles.damping_min = 1.6
			particles.damping_max = 3.2
			particles.gravity = Vector3(0.0, -16.5, 0.0)
			particles.angle_min = -180.0
			particles.angle_max = 180.0
			particles.angular_velocity_min = -280.0
			particles.angular_velocity_max = 280.0
			particles.scale_amount_min = scale_size * 0.58
			particles.scale_amount_max = scale_size * 1.35

	parent.add_child(particles)
	particles.global_position = world_pos
	particles.emitting = true
	particles.finished.connect(particles.queue_free)


static func spawn_shockwave_ring(
	parent: Node,
	world_pos: Vector3,
	max_radius: float,
	color: Color,
	duration: float = 0.45
) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var safe_radius: float = maxf(max_radius, 0.5)
	var safe_duration: float = maxf(duration, 0.05)

	var outer_ring: MeshInstance3D = MeshInstance3D.new()
	var outer_mat: StandardMaterial3D = make_material(color, 2.2, 0.0, 0.35, 0.82)
	outer_ring.mesh = _get_shockwave_outer_mesh()
	outer_ring.material_override = outer_mat
	outer_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var inner_ring: MeshInstance3D = MeshInstance3D.new()
	var bevel_color: Color = color.lerp(Color(1.0, 0.98, 0.94, 1.0), 0.52)
	var inner_mat: StandardMaterial3D = make_material(bevel_color, 3.0, 0.0, 0.25, 0.90)
	inner_ring.mesh = _get_shockwave_inner_mesh()
	inner_ring.material_override = inner_mat
	inner_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inner_ring.position = Vector3(0.0, 0.03, 0.0)
	inner_ring.scale = Vector3(0.58, 1.25, 0.58)
	outer_ring.add_child(inner_ring)

	parent.add_child(outer_ring)
	outer_ring.global_position = Vector3(world_pos.x, world_pos.y + 0.16, world_pos.z)
	outer_ring.scale = Vector3(0.32, 1.40, 0.32)

	var inner_dur: float = safe_duration * 0.85
	var tween: Tween = outer_ring.create_tween()
	tween.set_parallel(true)
	tween.tween_property(outer_ring, "scale", Vector3(safe_radius, 0.32, safe_radius), safe_duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(outer_mat, "albedo_color:a", 0.0, safe_duration).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(outer_mat, "emission_energy_multiplier", 0.0, safe_duration).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(inner_ring, "scale", Vector3(0.92, 0.35, 0.92), inner_dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tween.tween_property(inner_mat, "albedo_color:a", 0.0, inner_dur).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(inner_mat, "emission_energy_multiplier", 0.0, inner_dur).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.chain().tween_callback(outer_ring.queue_free)


static func flash_node_meshes(root: Node3D, duration: float = 0.08) -> void:
	if root == null or not is_instance_valid(root) or not root.is_inside_tree():
		return
	var entries: Array[Dictionary] = []
	_collect_meshes(root, entries)
	if entries.is_empty():
		return
	var flash_mat: StandardMaterial3D = get_flash_material()
	for entry: Dictionary in entries:
		var raw_mesh: Variant = entry["mesh"]
		if not is_instance_valid(raw_mesh):
			continue
		var mi: MeshInstance3D = raw_mesh as MeshInstance3D
		if mi != null:
			mi.material_override = flash_mat
	var timer: SceneTreeTimer = root.get_tree().create_timer(duration)
	timer.timeout.connect(func() -> void:
		for entry: Dictionary in entries:
			var raw_mesh: Variant = entry["mesh"]
			if not is_instance_valid(raw_mesh):
				continue
			var mi: MeshInstance3D = raw_mesh as MeshInstance3D
			if mi != null:
				var raw_prev: Variant = entry["prev"]
				mi.material_override = (raw_prev as Material) if (raw_prev != null and is_instance_valid(raw_prev)) else null
	)


static func _collect_meshes(node: Node, out: Array[Dictionary]) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		out.append({"mesh": mi, "prev": mi.material_override})
	for child: Node in node.get_children():
		_collect_meshes(child, out)


static func build_rune_shrine(parent: Node3D) -> MeshInstance3D:
	var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)
	var gold_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.BURNISHED_GOLD)
	var rune_mat: ShaderMaterial = MedievalMaterials.get_rune_shader_material(COL_RUNE_BLUE, Color(0.68, 0.98, 1.0, 1.0), 3.0)
	_add_mesh(parent, _cyl(2.2, 2.5, 0.35, 8), stone_mat, Vector3(0.0, 0.17, 0.0))
	_add_mesh(parent, _cyl(1.4, 1.7, 0.28, 8), stone_mat, Vector3(0.0, 0.45, 0.0))
	_add_mesh(parent, _box(Vector3(1.1, 2.9, 1.1)), stone_mat, Vector3(0.0, 1.9, 0.0))
	_add_mesh(parent, _box(Vector3(1.25, 0.18, 1.25)), gold_mat, Vector3(0.0, 3.3, 0.0))
	var crystal: MeshInstance3D = _add_mesh(parent, _box(Vector3(0.75, 1.15, 0.75)), rune_mat, Vector3(0.0, 4.15, 0.0), Vector3(15.0, 45.0, 15.0), Vector3.ONE, "ShrineCrystal", false)
	var ring_mat: StandardMaterial3D = make_material(COL_RUNE_BLUE, 1.4, 0.0, 0.3, 0.32)
	_add_mesh(parent, _cyl(4.4, 4.4, 0.04, 24), ring_mat, Vector3(0.0, 0.05, 0.0), Vector3.ZERO, Vector3.ONE, "TriggerRing", false)
	return crystal


static func build_forge_altar(parent: Node3D) -> MeshInstance3D:
	var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.COBBLESTONE)
	var iron_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FORGED_IRON)
	var gold_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.BURNISHED_GOLD)
	var ember_mat: ShaderMaterial = MedievalMaterials.get_rune_shader_material(COL_FIRE_ORANGE, Color(1.0, 0.88, 0.38, 1.0), 3.1)
	_add_mesh(parent, _cyl(2.4, 2.7, 0.32, 8), stone_mat, Vector3(0.0, 0.16, 0.0))
	_add_mesh(parent, _box(Vector3(1.6, 1.1, 1.2)), stone_mat, Vector3(0.0, 0.82, 0.0))
	var anvil: MeshInstance3D = _add_mesh(parent, _box(Vector3(1.2, 0.52, 0.65)), iron_mat, Vector3(0.0, 1.62, 0.0), Vector3.ZERO, Vector3.ONE, "ForgeAnvil")
	_add_mesh(parent, _prism(Vector3(0.55, 0.42, 0.55)), gold_mat, Vector3(0.75, 1.72, 0.0), Vector3(0.0, 0.0, -90.0))
	_add_mesh(parent, _sphere(0.45, 10, 8), ember_mat, Vector3(0.0, 2.25, 0.0), Vector3.ZERO, Vector3.ONE, "ForgeCore", false)
	var ring_mat: StandardMaterial3D = make_material(COL_GOLD, 1.3, 0.0, 0.35, 0.28)
	_add_mesh(parent, _cyl(4.4, 4.4, 0.04, 24), ring_mat, Vector3(0.0, 0.05, 0.0), Vector3.ZERO, Vector3.ONE, "ForgeRing", false)
	return anvil


static func build_supply_wagon(parent: Node3D) -> void:
	var oak_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var light_oak: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.LIGHT_TIMBER)
	var iron_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FORGED_IRON)
	var cloth_mat: ShaderMaterial = MedievalMaterials.get_banner_shader_material(Color(0.24, 0.46, 0.72, 1.0), COL_GOLD)
	_add_mesh(parent, _box(Vector3(2.2, 0.55, 3.6)), oak_mat, Vector3(0.0, 0.82, 0.0))
	_add_mesh(parent, _box(Vector3(2.05, 1.35, 3.2)), cloth_mat, Vector3(0.0, 1.68, 0.0))
	_add_mesh(parent, _box(Vector3(2.28, 0.14, 3.66)), iron_mat, Vector3(0.0, 1.05, 0.0))
	for sx: float in [-1.25, 1.25]:
		for sz: float in [-1.15, 1.15]:
			_add_mesh(parent, _cyl(0.54, 0.54, 0.24, 12), light_oak, Vector3(sx, 0.54, sz), Vector3(0.0, 0.0, 90.0))
			_add_mesh(parent, _cyl(0.22, 0.22, 0.28, 8), iron_mat, Vector3(sx, 0.54, sz), Vector3(0.0, 0.0, 90.0))
	_add_pennant_flag(parent, Vector3(0.85, 1.8, -1.3), 1.4, MedievalMaterials.get_material(MedievalMaterials.MatType.BANNER_BLUE), 1.0)


static func build_stronghold_keep(parent: Node3D) -> void:
	var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.COBBLESTONE)
	var dark_stone: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)
	var iron_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FORGED_IRON)
	var slate_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.SLATE_ROOF)
	var crimson_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.CRIMSON_CLOTH)
	_add_mesh(parent, _box(Vector3(5.6, 0.6, 5.6)), dark_stone, Vector3(0.0, 0.3, 0.0))
	_add_mesh(parent, _box(Vector3(4.2, 4.4, 4.2)), stone_mat, Vector3(0.0, 2.5, 0.0))
	_add_mesh(parent, _box(Vector3(4.7, 0.55, 4.7)), iron_mat, Vector3(0.0, 4.7, 0.0))
	for mx: float in [-1.9, 0.0, 1.9]:
		for mz: float in [-1.9, 1.9]:
			_add_mesh(parent, _box(Vector3(0.75, 0.72, 0.75)), dark_stone, Vector3(mx, 5.2, mz))
	_add_mesh(parent, _prism(Vector3(3.4, 2.2, 3.4)), slate_mat, Vector3(0.0, 5.8, 0.0))
	_add_pennant_flag(parent, Vector3(0.0, 6.8, 0.0), 1.9, crimson_mat, 1.0)
	_add_iron_corner_brackets(parent, 2.15, 2.15, [1.2, 3.4], iron_mat)


static func build_rubble_mound(parent: Node3D, is_stone_heavy: bool) -> void:
	var base_mat: StandardMaterial3D = MedievalMaterials.get_material(
		MedievalMaterials.MatType.WEATHERED_STONE if is_stone_heavy else MedievalMaterials.MatType.DARK_OAK
	)
	var ash_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.COBBLESTONE)
	_add_mesh(parent, _cyl(1.4, 1.85, 0.22, 8), ash_mat, Vector3(0.0, 0.11, 0.0), Vector3.ZERO, Vector3.ONE, "RubbleBase", false)
	for i: int in range(4):
		var ang: float = float(i) * 1.57 + 0.4
		var pos: Vector3 = Vector3(cos(ang) * 0.65, 0.24, sin(ang) * 0.65)
		_add_mesh(parent, _box(Vector3(0.72, 0.28, 0.42)), base_mat, pos, Vector3(randf_range(-18.0, 18.0), rad_to_deg(ang), randf_range(-18.0, 18.0)), Vector3.ONE, "", false)


static func clear_cache() -> void:
	_flash_mat = null
	_warm_window_mat = null
	_core_beacon_mat = null
	_steel_edge_mat = null
	_debris_wood_mesh = null
	_debris_stone_mesh = null
	_debris_metal_mesh = null
	_debris_generic_mesh = null
	_debris_scale_curve = null
	_burst_spark_mesh = null
	_burst_ember_mesh = null
	_burst_dust_mesh = null
	_burst_spark_scale_curve = null
	_burst_ember_scale_curve = null
	_burst_dust_scale_curve = null
	_burst_spark_mat = null
	_burst_dust_mat = null
	_burst_gradient_cache.clear()
	_shockwave_outer_mesh = null
	_shockwave_inner_mesh = null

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


static func apply_lighting_preset(world_env: WorldEnvironment, sun: DirectionalLight3D, preset: int) -> void:
	if world_env == null or sun == null:
		return
	var env: Environment = world_env.environment
	if env == null:
		env = Environment.new()
		world_env.environment = env

	var sky: Sky = env.sky
	var sky_mat: ProceduralSkyMaterial = sky.sky_material as ProceduralSkyMaterial if sky != null else null
	if sky_mat == null:
		sky_mat = ProceduralSkyMaterial.new()
		sky = Sky.new()
		sky.sky_material = sky_mat
		env.sky = sky

	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.15
	env.fog_enabled = true
	env.fog_sky_affect = 0.25
	sun.shadow_enabled = true
	sun.shadow_blur = 1.6

	match preset:
		LightingPreset.SUNNY_MEADOW:
			sky_mat.sky_top_color = Color(0.24, 0.46, 0.72, 1.0)
			sky_mat.sky_horizon_color = Color(0.76, 0.84, 0.88, 1.0)
			sky_mat.ground_horizon_color = Color(0.42, 0.52, 0.36, 1.0)
			sun.light_color = Color(1.0, 0.96, 0.88, 1.0)
			sun.light_energy = 1.45
			sun.rotation_degrees = Vector3(-52.0, 35.0, 0.0)
			env.ambient_light_energy = 0.62
			env.fog_light_color = Color(0.74, 0.80, 0.82, 1.0)
			env.fog_density = 0.0055

		LightingPreset.OVERCAST_MIST:
			sky_mat.sky_top_color = Color(0.32, 0.37, 0.42, 1.0)
			sky_mat.sky_horizon_color = Color(0.56, 0.60, 0.62, 1.0)
			sky_mat.ground_horizon_color = Color(0.30, 0.36, 0.32, 1.0)
			sun.light_color = Color(0.84, 0.89, 0.94, 1.0)
			sun.light_energy = 0.92
			sun.rotation_degrees = Vector3(-48.0, 22.0, 0.0)
			env.ambient_light_energy = 0.58
			env.fog_light_color = Color(0.52, 0.57, 0.59, 1.0)
			env.fog_density = 0.0155

		LightingPreset.DUSK_RUINS:
			sky_mat.sky_top_color = Color(0.26, 0.22, 0.38, 1.0)
			sky_mat.sky_horizon_color = Color(0.78, 0.44, 0.36, 1.0)
			sky_mat.ground_horizon_color = Color(0.32, 0.26, 0.26, 1.0)
			sun.light_color = Color(1.0, 0.64, 0.45, 1.0)
			sun.light_energy = 1.15
			sun.rotation_degrees = Vector3(-34.0, -45.0, 0.0)
			env.ambient_light_energy = 0.48
			env.fog_light_color = Color(0.58, 0.40, 0.38, 1.0)
			env.fog_density = 0.0095

		LightingPreset.HARVEST_SUNSET:
			sky_mat.sky_top_color = Color(0.34, 0.32, 0.52, 1.0)
			sky_mat.sky_horizon_color = Color(0.95, 0.60, 0.28, 1.0)
			sky_mat.ground_horizon_color = Color(0.55, 0.42, 0.22, 1.0)
			sun.light_color = Color(1.0, 0.74, 0.38, 1.0)
			sun.light_energy = 1.42
			sun.rotation_degrees = Vector3(-30.0, 58.0, 0.0)
			env.ambient_light_energy = 0.55
			env.fog_light_color = Color(0.84, 0.56, 0.30, 1.0)
			env.fog_density = 0.0085

		LightingPreset.NIGHT_TORCHLIGHT:
			sky_mat.sky_top_color = Color(0.05, 0.07, 0.14, 1.0)
			sky_mat.sky_horizon_color = Color(0.16, 0.20, 0.30, 1.0)
			sky_mat.ground_horizon_color = Color(0.10, 0.12, 0.16, 1.0)
			sun.light_color = Color(0.56, 0.66, 0.90, 1.0)
			sun.light_energy = 0.58
			sun.rotation_degrees = Vector3(-56.0, -30.0, 0.0)
			env.ambient_light_energy = 0.32
			env.fog_light_color = Color(0.12, 0.15, 0.22, 1.0)
			env.fog_density = 0.011

		_:
			# GOLDEN_HOUR default
			sky_mat.sky_top_color = Color(0.28, 0.44, 0.62, 1.0)
			sky_mat.sky_horizon_color = Color(0.86, 0.78, 0.64, 1.0)
			sky_mat.ground_horizon_color = Color(0.45, 0.48, 0.34, 1.0)
			sun.light_color = Color(1.0, 0.89, 0.72, 1.0)
			sun.light_energy = 1.48
			sun.rotation_degrees = Vector3(-44.0, 40.0, 0.0)
			env.ambient_light_energy = 0.58
			env.fog_light_color = Color(0.78, 0.74, 0.64, 1.0)
			env.fog_density = 0.0065


static func _add_mesh(
	parent: Node3D,
	mesh: Mesh,
	mat: Material,
	pos: Vector3 = Vector3.ZERO,
	rot_deg: Vector3 = Vector3.ZERO,
	scale_vec: Vector3 = Vector3.ONE,
	node_name: String = ""
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	if not node_name.is_empty():
		mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scale_vec
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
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


static func build_core_visual(parent: Node3D) -> void:
	var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)
	var iron_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FORGED_IRON)
	var gold_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.BURNISHED_GOLD)
	var rune_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.RUNE_GLOW)

	_add_mesh(parent, _sphere(0.76, 16, 10), stone_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, "CoreBody")
	_add_mesh(parent, _cyl(0.80, 0.80, 0.22, 14), iron_mat, Vector3.ZERO, Vector3.ZERO)
	_add_mesh(parent, _cyl(0.83, 0.83, 0.10, 14), gold_mat, Vector3.ZERO, Vector3.ZERO)
	_add_mesh(parent, _cyl(0.80, 0.80, 0.18, 14), iron_mat, Vector3.ZERO, Vector3(90.0, 0.0, 0.0))
	_add_mesh(parent, _cyl(0.83, 0.83, 0.09, 14), gold_mat, Vector3.ZERO, Vector3(90.0, 0.0, 0.0))
	_add_mesh(parent, _cyl(0.80, 0.80, 0.18, 14), iron_mat, Vector3.ZERO, Vector3(0.0, 0.0, 90.0))

	var stud_offsets: Array[Vector3] = [
		Vector3(0.0, 0.77, 0.0),
		Vector3(0.0, -0.77, 0.0),
		Vector3(0.77, 0.0, 0.0),
		Vector3(-0.77, 0.0, 0.0),
		Vector3(0.0, 0.0, 0.77),
		Vector3(0.0, 0.0, -0.77)
	]
	for offset: Vector3 in stud_offsets:
		_add_mesh(parent, _box(Vector3(0.24, 0.24, 0.24)), rune_mat, offset, Vector3(45.0, 45.0, 0.0))

	var core_light: OmniLight3D = OmniLight3D.new()
	core_light.light_color = COL_RUNE_BLUE
	core_light.light_energy = 1.35
	core_light.omni_range = 6.5
	core_light.position = Vector3(0.0, 0.6, 0.0)
	parent.add_child(core_light)


static func build_magnet_aura(parent: Node3D) -> MeshInstance3D:
	var aura_mat: StandardMaterial3D = make_material(COL_RUNE_BLUE, 1.6, 0.0, 0.45, 0.24)
	var mesh: CylinderMesh = _cyl(1.0, 1.0, 0.05, 32)
	var mi: MeshInstance3D = _add_mesh(parent, mesh, aura_mat, Vector3(0.0, -0.45, 0.0), Vector3.ZERO, Vector3.ONE, "AuraDisc")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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

	match data.mesh_type:
		PartData.MeshType.PALISADE:
			for x_off: float in [-0.30, 0.0, 0.30]:
				_add_mesh(parent, _cyl(0.11, 0.13, 0.88, 8), oak_mat, Vector3(x_off, 0.0, 0.0))
				_add_mesh(parent, _prism(Vector3(0.22, 0.28, 0.22)), oak_mat, Vector3(x_off, 0.56, 0.0))
			_add_mesh(parent, _box(Vector3(0.92, 0.14, 0.16)), dark_wood, Vector3(0.0, 0.18, 0.08))
			_add_mesh(parent, _box(Vector3(0.92, 0.14, 0.16)), dark_wood, Vector3(0.0, -0.18, 0.08))
			_add_mesh(parent, _box(Vector3(0.96, 0.07, 0.19)), iron_mat, Vector3(0.0, 0.18, 0.09))
			return parent

		PartData.MeshType.WOOD_SHIELD:
			_add_mesh(parent, _box(Vector3(0.94, 0.98, 0.15)), oak_mat, Vector3(0.0, 0.05, 0.0))
			_add_mesh(parent, _box(Vector3(1.0, 0.11, 0.19)), iron_mat, Vector3(0.0, 0.49, 0.0))
			_add_mesh(parent, _box(Vector3(1.0, 0.11, 0.19)), iron_mat, Vector3(0.0, -0.39, 0.0))
			_add_mesh(parent, _box(Vector3(0.12, 0.98, 0.18)), iron_mat, Vector3(0.0, 0.05, 0.01))
			_add_mesh(parent, _sphere(0.18, 10, 6), gold_mat, Vector3(0.0, 0.05, 0.11))
			return parent

		PartData.MeshType.CASTLE_MERLON:
			_add_mesh(parent, _box(Vector3(0.98, 0.74, 0.68)), stone_mat, Vector3(0.0, -0.04, 0.0))
			_add_mesh(parent, _box(Vector3(0.34, 0.36, 0.72)), stone_mat, Vector3(-0.32, 0.48, 0.0))
			_add_mesh(parent, _box(Vector3(0.34, 0.36, 0.72)), stone_mat, Vector3(0.32, 0.48, 0.0))
			_add_mesh(parent, _box(Vector3(1.04, 0.10, 0.74)), iron_mat, Vector3(0.0, -0.34, 0.0))
			_add_mesh(parent, _box(Vector3(0.22, 0.22, 0.72)), rune_mat, Vector3(0.0, -0.02, 0.0))
			return parent

		PartData.MeshType.MILLSTONE:
			_add_mesh(parent, _cyl(0.58, 0.58, 0.36, 14), stone_mat, Vector3.ZERO, Vector3(90.0, 0.0, 0.0))
			_add_mesh(parent, _cyl(0.62, 0.62, 0.14, 14), iron_mat, Vector3.ZERO, Vector3(90.0, 0.0, 0.0))
			_add_mesh(parent, _cyl(0.18, 0.18, 0.44, 8), dark_wood, Vector3.ZERO, Vector3(90.0, 0.0, 0.0))
			_add_mesh(parent, _box(Vector3(0.86, 0.10, 0.40)), iron_mat, Vector3.ZERO)
			return parent

		PartData.MeshType.BALLISTA:
			_add_mesh(parent, _cyl(0.46, 0.54, 0.22, 10), dark_wood, Vector3(0.0, -0.28, 0.0))
			_add_mesh(parent, _cyl(0.50, 0.50, 0.08, 10), iron_mat, Vector3(0.0, -0.18, 0.0))
			var pivot: Node3D = Node3D.new()
			pivot.name = "TurretPivot"
			pivot.position = Vector3(0.0, 0.04, 0.0)
			parent.add_child(pivot)
			_add_mesh(pivot, _box(Vector3(0.22, 0.18, 1.02)), oak_mat, Vector3(0.0, 0.0, 0.12))
			_add_mesh(pivot, _box(Vector3(1.06, 0.10, 0.14)), dark_wood, Vector3(0.0, 0.05, 0.46))
			_add_mesh(pivot, _box(Vector3(0.98, 0.03, 0.03)), cloth_mat, Vector3(0.0, 0.08, 0.12))
			_add_mesh(pivot, _box(Vector3(0.09, 0.09, 0.98)), iron_mat, Vector3(0.0, 0.12, 0.28))
			_add_mesh(pivot, _prism(Vector3(0.16, 0.22, 0.16)), gold_mat, Vector3(0.0, 0.12, 0.80), Vector3(90.0, 0.0, 0.0))
			return pivot

		PartData.MeshType.CATAPULT:
			_add_mesh(parent, _box(Vector3(0.88, 0.22, 0.92)), dark_wood, Vector3(0.0, -0.26, 0.0))
			var pivot_cat: Node3D = Node3D.new()
			pivot_cat.name = "TurretPivot"
			parent.add_child(pivot_cat)
			_add_mesh(pivot_cat, _box(Vector3(0.13, 0.52, 0.16)), oak_mat, Vector3(-0.30, 0.06, 0.0))
			_add_mesh(pivot_cat, _box(Vector3(0.13, 0.52, 0.16)), oak_mat, Vector3(0.30, 0.06, 0.0))
			_add_mesh(pivot_cat, _cyl(0.07, 0.07, 0.72, 8), iron_mat, Vector3(0.0, 0.24, 0.0), Vector3(0.0, 0.0, 90.0))
			_add_mesh(pivot_cat, _box(Vector3(0.14, 0.12, 0.92)), oak_mat, Vector3(0.0, 0.22, -0.15), Vector3(32.0, 0.0, 0.0))
			_add_mesh(pivot_cat, _cyl(0.24, 0.16, 0.20, 10), iron_mat, Vector3(0.0, 0.44, -0.46))
			_add_mesh(pivot_cat, _sphere(0.18, 8, 6), stone_mat, Vector3(0.0, 0.55, -0.46))
			return pivot_cat

		PartData.MeshType.SPEAR_BARRICADE:
			_add_mesh(parent, _box(Vector3(0.88, 0.34, 0.48)), dark_wood, Vector3(0.0, -0.18, -0.08))
			_add_mesh(parent, _box(Vector3(0.92, 0.10, 0.52)), iron_mat, Vector3(0.0, -0.02, -0.08))
			for x_pos: float in [-0.28, 0.0, 0.28]:
				_add_mesh(parent, _cyl(0.05, 0.06, 0.98, 6), oak_mat, Vector3(x_pos, 0.08, 0.26), Vector3(72.0, 0.0, 0.0))
				_add_mesh(parent, _prism(Vector3(0.15, 0.30, 0.15)), iron_mat, Vector3(x_pos, 0.26, 0.75), Vector3(72.0, 0.0, 0.0))
			return parent

		PartData.MeshType.PITCH_CAULDRON:
			_add_mesh(parent, _cyl(0.46, 0.33, 0.56, 12), iron_mat, Vector3(0.0, -0.05, 0.0))
			_add_mesh(parent, _cyl(0.52, 0.52, 0.10, 12), gold_mat, Vector3(0.0, 0.20, 0.0))
			_add_mesh(parent, _cyl(0.42, 0.42, 0.12, 12), fire_mat, Vector3(0.0, 0.22, 0.0))
			for leg_angle: float in [0.0, 120.0, 240.0]:
				var rad: float = deg_to_rad(leg_angle)
				_add_mesh(parent, _cyl(0.05, 0.06, 0.52, 6), iron_mat, Vector3(cos(rad) * 0.38, -0.22, sin(rad) * 0.38))
			return parent

		PartData.MeshType.TREBUCHET:
			_add_mesh(parent, _box(Vector3(1.10, 0.26, 1.10)), dark_wood, Vector3(0.0, -0.32, 0.0))
			var pivot_treb: Node3D = Node3D.new()
			pivot_treb.name = "TurretPivot"
			parent.add_child(pivot_treb)
			_add_mesh(pivot_treb, _box(Vector3(0.16, 1.08, 0.24)), dark_wood, Vector3(-0.35, 0.26, 0.0), Vector3(0.0, 0.0, -10.0))
			_add_mesh(pivot_treb, _box(Vector3(0.16, 1.08, 0.24)), dark_wood, Vector3(0.35, 0.26, 0.0), Vector3(0.0, 0.0, 10.0))
			_add_mesh(pivot_treb, _box(Vector3(0.18, 0.16, 1.42)), gold_mat, Vector3(0.0, 0.78, 0.05), Vector3(-18.0, 0.0, 0.0))
			_add_mesh(pivot_treb, _box(Vector3(0.42, 0.38, 0.38)), iron_mat, Vector3(0.0, 0.48, 0.54))
			_add_mesh(pivot_treb, _sphere(0.25, 10, 8), fire_mat, Vector3(0.0, 0.94, -0.48))
			return pivot_treb

		PartData.MeshType.WINDMILL_BLADE:
			_add_mesh(parent, _cyl(0.26, 0.34, 0.42, 8), dark_wood, Vector3(0.0, -0.15, -0.10))
			var spin_hub: Node3D = Node3D.new()
			spin_hub.name = "TurretPivot"
			spin_hub.position = Vector3(0.0, 0.15, 0.16)
			parent.add_child(spin_hub)
			_add_mesh(spin_hub, _cyl(0.14, 0.14, 0.28, 8), iron_mat, Vector3.ZERO, Vector3(90.0, 0.0, 0.0))
			for rot_z: float in [0.0, 90.0, 180.0, 270.0]:
				var blade_arm: Node3D = Node3D.new()
				blade_arm.rotation_degrees = Vector3(0.0, 0.0, rot_z)
				spin_hub.add_child(blade_arm)
				_add_mesh(blade_arm, _box(Vector3(0.09, 0.72, 0.07)), dark_wood, Vector3(0.0, 0.38, 0.0))
				_add_mesh(blade_arm, _box(Vector3(0.24, 0.52, 0.04)), cloth_mat, Vector3(0.14, 0.42, 0.02))
			return spin_hub

		PartData.MeshType.IRON_RAM:
			_add_mesh(parent, _box(Vector3(0.76, 0.58, 0.82)), dark_wood, Vector3(0.0, -0.05, -0.12))
			_add_mesh(parent, _box(Vector3(0.84, 0.64, 0.58)), iron_mat, Vector3(0.0, 0.0, 0.18))
			_add_mesh(parent, _prism(Vector3(0.82, 0.72, 0.58)), iron_mat, Vector3(0.0, 0.0, 0.64), Vector3(90.0, 0.0, 0.0))
			_add_mesh(parent, _box(Vector3(0.90, 0.14, 0.44)), gold_mat, Vector3(0.0, 0.18, 0.22))
			return parent

		PartData.MeshType.RUNE_CRYSTAL:
			_add_mesh(parent, _cyl(0.44, 0.52, 0.24, 8), stone_mat, Vector3(0.0, -0.32, 0.0))
			_add_mesh(parent, _cyl(0.48, 0.48, 0.08, 8), gold_mat, Vector3(0.0, -0.18, 0.0))
			_add_mesh(parent, _box(Vector3(0.42, 0.68, 0.42)), rune_mat, Vector3(0.0, 0.25, 0.0), Vector3(18.0, 45.0, 12.0))
			_add_mesh(parent, _box(Vector3(0.56, 0.10, 0.56)), gold_mat, Vector3(0.0, 0.12, 0.0))
			return parent

		PartData.MeshType.POWDER_BARREL:
			_add_mesh(parent, _cyl(0.38, 0.36, 0.86, 10), oak_mat, Vector3(0.0, 0.0, 0.0))
			_add_mesh(parent, _cyl(0.41, 0.41, 0.10, 10), iron_mat, Vector3(0.0, 0.28, 0.0))
			_add_mesh(parent, _cyl(0.41, 0.41, 0.10, 10), iron_mat, Vector3(0.0, -0.28, 0.0))
			_add_mesh(parent, _box(Vector3(0.48, 0.22, 0.48)), MedievalMaterials.get_material(MedievalMaterials.MatType.CRIMSON_CLOTH), Vector3(0.0, 0.0, 0.0))
			_add_mesh(parent, _sphere(0.11, 6, 4), fire_mat, Vector3(0.0, 0.50, 0.0))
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
	var gold_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.BURNISHED_GOLD)

	_add_mesh(parent, _box(Vector3(1.95, 0.92, 1.95)), cream_mat, Vector3(0.0, 0.46, 0.0))
	_add_mesh(parent, _prism(Vector3(2.25, 1.18, 2.25)), tent_mat, Vector3(0.0, 1.48, 0.0))
	_add_mesh(parent, _cyl(0.07, 0.07, 2.7, 6), oak_mat, Vector3(0.0, 1.35, 0.0))
	_add_mesh(parent, _box(Vector3(0.68, 0.36, 0.06)), gold_mat, Vector3(0.34, 2.45, 0.0))
	_add_mesh(parent, _box(Vector3(0.68, 0.56, 0.68)), oak_mat, Vector3(1.26, 0.28, 0.72), Vector3(0.0, 18.0, 0.0))
	_add_mesh(parent, _box(Vector3(0.56, 0.48, 0.56)), oak_mat, Vector3(-1.20, 0.24, -0.68), Vector3(0.0, -24.0, 0.0))


static func build_half_timber_house(parent: Node3D, slate_roof: bool = false, scale_factor: float = 1.0) -> void:
	var plaster_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.PLASTER_HALF_TIMBER)
	var beam_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)
	var roof_mat: StandardMaterial3D = MedievalMaterials.get_material(
		MedievalMaterials.MatType.SLATE_ROOF if slate_roof else MedievalMaterials.MatType.THATCH_ROOF
	)

	var root: Node3D = Node3D.new()
	root.scale = Vector3(scale_factor, scale_factor, scale_factor)
	parent.add_child(root)

	_add_mesh(root, _box(Vector3(3.0, 0.42, 2.6)), stone_mat, Vector3(0.0, 0.21, 0.0))
	_add_mesh(root, _box(Vector3(2.8, 1.85, 2.4)), plaster_mat, Vector3(0.0, 1.32, 0.0))
	# Fachwerk-Balken
	for bx: float in [-1.41, 0.0, 1.41]:
		_add_mesh(root, _box(Vector3(0.16, 1.9, 2.48)), beam_mat, Vector3(bx, 1.32, 0.0))
	for bz: float in [-1.21, 1.21]:
		_add_mesh(root, _box(Vector3(2.88, 0.16, 0.16)), beam_mat, Vector3(0.0, 2.22, bz))
		_add_mesh(root, _box(Vector3(2.88, 0.16, 0.16)), beam_mat, Vector3(0.0, 1.32, bz))
	# Satteldach + Schornstein + Tuer
	_add_mesh(root, _prism(Vector3(3.35, 1.55, 2.85)), roof_mat, Vector3(0.0, 3.0, 0.0))
	_add_mesh(root, _box(Vector3(0.48, 1.3, 0.48)), stone_mat, Vector3(0.85, 3.25, -0.55))
	_add_mesh(root, _box(Vector3(0.72, 1.15, 0.16)), beam_mat, Vector3(0.0, 0.85, 1.22))


static func build_barn(parent: Node3D) -> void:
	var timber_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.LIGHT_TIMBER)
	var dark_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var thatch_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.THATCH_ROOF)
	var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)

	_add_mesh(parent, _box(Vector3(3.8, 0.35, 3.0)), stone_mat, Vector3(0.0, 0.18, 0.0))
	_add_mesh(parent, _box(Vector3(3.6, 1.9, 2.8)), timber_mat, Vector3(0.0, 1.25, 0.0))
	_add_mesh(parent, _prism(Vector3(4.0, 1.6, 3.2)), thatch_mat, Vector3(0.0, 2.95, 0.0))
	_add_mesh(parent, _box(Vector3(1.4, 1.45, 0.18)), dark_mat, Vector3(0.0, 0.95, 1.42))
	_add_mesh(parent, _box(Vector3(0.8, 0.55, 0.6)), thatch_mat, Vector3(2.15, 0.45, 0.8), Vector3(0.0, 25.0, 0.0))


static func build_windmill(parent: Node3D) -> Node3D:
	var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)
	var plaster_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.PLASTER_HALF_TIMBER)
	var oak_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var slate_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.SLATE_ROOF)
	var sail_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.PLASTER_HALF_TIMBER)

	_add_mesh(parent, _cyl(1.15, 1.45, 1.2, 10), stone_mat, Vector3(0.0, 0.6, 0.0))
	_add_mesh(parent, _cyl(0.85, 1.15, 2.8, 10), plaster_mat, Vector3(0.0, 2.6, 0.0))
	_add_mesh(parent, _cyl(0.15, 1.05, 1.25, 10), slate_mat, Vector3(0.0, 4.55, 0.0))

	var hub: Node3D = Node3D.new()
	hub.name = "SailHub"
	hub.position = Vector3(0.0, 3.45, 1.05)
	parent.add_child(hub)
	_add_mesh(hub, _cyl(0.16, 0.16, 0.45, 8), oak_mat, Vector3.ZERO, Vector3(90.0, 0.0, 0.0))
	for rot_z: float in [0.0, 90.0, 180.0, 270.0]:
		var arm_pivot: Node3D = Node3D.new()
		arm_pivot.rotation_degrees = Vector3(0.0, 0.0, rot_z)
		hub.add_child(arm_pivot)
		_add_mesh(arm_pivot, _box(Vector3(0.12, 2.15, 0.10)), oak_mat, Vector3(0.0, 1.1, 0.0))
		_add_mesh(arm_pivot, _box(Vector3(0.55, 1.55, 0.05)), sail_mat, Vector3(0.32, 1.25, 0.03))
	return hub


static func build_market_stall(parent: Node3D) -> void:
	var oak_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.LIGHT_TIMBER)
	var cloth_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.CRIMSON_CLOTH)
	var blue_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.BANNER_BLUE)
	var gold_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.BURNISHED_GOLD)

	_add_mesh(parent, _box(Vector3(2.2, 0.72, 1.15)), oak_mat, Vector3(0.0, 0.36, 0.0))
	for px: float in [-0.98, 0.98]:
		for pz: float in [-0.48, 0.48]:
			_add_mesh(parent, _cyl(0.06, 0.06, 1.9, 6), oak_mat, Vector3(px, 0.95, pz))
	_add_mesh(parent, _box(Vector3(2.45, 0.14, 1.45)), cloth_mat, Vector3(0.0, 1.92, 0.0), Vector3(12.0, 0.0, 0.0))
	_add_mesh(parent, _box(Vector3(0.55, 0.36, 0.55)), blue_mat, Vector3(-0.55, 0.9, 0.0))
	_add_mesh(parent, _cyl(0.22, 0.24, 0.44, 8), gold_mat, Vector3(0.45, 0.92, 0.0))


static func build_stone_well(parent: Node3D) -> void:
	var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.COBBLESTONE)
	var water_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WATER_STREAM)
	var oak_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var slate_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.SLATE_ROOF)

	_add_mesh(parent, _cyl(0.95, 1.05, 0.78, 12), stone_mat, Vector3(0.0, 0.39, 0.0))
	_add_mesh(parent, _cyl(0.75, 0.75, 0.12, 12), water_mat, Vector3(0.0, 0.74, 0.0))
	_add_mesh(parent, _box(Vector3(0.12, 1.45, 0.12)), oak_mat, Vector3(-0.78, 1.35, 0.0))
	_add_mesh(parent, _box(Vector3(0.12, 1.45, 0.12)), oak_mat, Vector3(0.78, 1.35, 0.0))
	_add_mesh(parent, _prism(Vector3(2.05, 0.82, 1.45)), slate_mat, Vector3(0.0, 2.25, 0.0))


static func build_wooden_cart(parent: Node3D) -> void:
	var oak_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.LIGHT_TIMBER)
	var dark_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var iron_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FORGED_IRON)
	var thatch_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.THATCH_ROOF)

	_add_mesh(parent, _box(Vector3(1.25, 0.55, 1.85)), oak_mat, Vector3(0.0, 0.62, 0.0))
	_add_mesh(parent, _box(Vector3(0.95, 0.45, 1.25)), thatch_mat, Vector3(0.0, 0.98, 0.0))
	_add_mesh(parent, _box(Vector3(0.10, 0.10, 1.1)), dark_mat, Vector3(-0.35, 0.45, 1.35))
	_add_mesh(parent, _box(Vector3(0.10, 0.10, 1.1)), dark_mat, Vector3(0.35, 0.45, 1.35))
	for wx: float in [-0.70, 0.70]:
		for wz: float in [-0.55, 0.55]:
			_add_mesh(parent, _cyl(0.34, 0.34, 0.14, 10), iron_mat, Vector3(wx, 0.34, wz), Vector3(0.0, 0.0, 90.0))


static func build_watchtower(parent: Node3D) -> void:
	var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)
	var oak_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var banner_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.BANNER_BLUE)

	_add_mesh(parent, _box(Vector3(2.1, 3.2, 2.1)), stone_mat, Vector3(0.0, 1.6, 0.0))
	_add_mesh(parent, _box(Vector3(2.45, 0.42, 2.45)), oak_mat, Vector3(0.0, 3.35, 0.0))
	for cx: float in [-1.02, 1.02]:
		for cz: float in [-1.02, 1.02]:
			_add_mesh(parent, _box(Vector3(0.44, 0.55, 0.44)), stone_mat, Vector3(cx, 3.82, cz))
	_add_mesh(parent, _cyl(0.06, 0.06, 1.5, 6), oak_mat, Vector3(0.0, 4.3, 0.0))
	_add_mesh(parent, _box(Vector3(0.75, 0.42, 0.06)), banner_mat, Vector3(0.38, 4.75, 0.0))


static func build_wood_fence(parent: Node3D) -> void:
	var oak_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.LIGHT_TIMBER)
	for x_pos: float in [-0.9, 0.0, 0.9]:
		_add_mesh(parent, _box(Vector3(0.16, 0.95, 0.16)), oak_mat, Vector3(x_pos, 0.48, 0.0))
	_add_mesh(parent, _box(Vector3(2.2, 0.12, 0.09)), oak_mat, Vector3(0.0, 0.72, 0.0))
	_add_mesh(parent, _box(Vector3(2.2, 0.12, 0.09)), oak_mat, Vector3(0.0, 0.36, 0.0))


static func build_barricade(parent: Node3D) -> void:
	var oak_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var iron_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FORGED_IRON)
	_add_mesh(parent, _box(Vector3(2.3, 0.72, 0.45)), oak_mat, Vector3(0.0, 0.36, 0.0))
	for x_pos: float in [-0.75, -0.25, 0.25, 0.75]:
		_add_mesh(parent, _cyl(0.06, 0.08, 1.25, 6), oak_mat, Vector3(x_pos, 0.65, 0.32), Vector3(58.0, 0.0, 0.0))
		_add_mesh(parent, _prism(Vector3(0.14, 0.26, 0.14)), iron_mat, Vector3(x_pos, 0.98, 0.78), Vector3(58.0, 0.0, 0.0))


static func build_torch_post(parent: Node3D, with_light: bool = true) -> void:
	var oak_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.DARK_OAK)
	var iron_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FORGED_IRON)
	var fire_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.FIRE_GLOW)

	_add_mesh(parent, _cyl(0.08, 0.11, 2.2, 7), oak_mat, Vector3(0.0, 1.1, 0.0))
	_add_mesh(parent, _cyl(0.18, 0.12, 0.22, 8), iron_mat, Vector3(0.0, 2.2, 0.0))
	_add_mesh(parent, _sphere(0.16, 8, 6), fire_mat, Vector3(0.0, 2.38, 0.0))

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


static func spawn_debris_chunks(
	parent: Node,
	world_pos: Vector3,
	mat_type: MedievalMaterials.MatType,
	amount: int = 18,
	speed: float = 8.0
) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var particles: CPUParticles3D = CPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = 0.75
	particles.one_shot = true
	particles.explosiveness = 0.92
	particles.emitting = true
	particles.direction = Vector3(0.0, 1.0, 0.0)
	particles.spread = 80.0
	particles.initial_velocity_min = speed * 0.5
	particles.initial_velocity_max = speed * 1.25
	particles.gravity = Vector3(0.0, -20.0, 0.0)
	particles.scale_amount_min = 0.16
	particles.scale_amount_max = 0.34

	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(1.0, 0.65, 1.3)
	particles.mesh = mesh
	mesh.material = MedievalMaterials.get_material(mat_type)

	parent.add_child(particles)
	particles.global_position = world_pos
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
	var particles: CPUParticles3D = CPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = 0.55
	particles.one_shot = true
	particles.explosiveness = 0.92
	particles.emitting = true
	particles.direction = Vector3(0.0, 1.0, 0.0)
	particles.spread = 85.0
	particles.initial_velocity_min = speed * 0.55
	particles.initial_velocity_max = speed * 1.15
	particles.gravity = Vector3(0.0, -18.0, 0.0)
	particles.scale_amount_min = scale_size * 0.6
	particles.scale_amount_max = scale_size * 1.35

	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(1.0, 1.0, 1.0)
	particles.mesh = mesh
	var mat: StandardMaterial3D = make_material(color, 0.4, 0.0, 0.7)
	mesh.material = mat

	parent.add_child(particles)
	particles.global_position = world_pos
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
	var ring: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = _cyl(1.0, 1.0, 0.14, 28)
	var mat: StandardMaterial3D = make_material(color, 2.0, 0.0, 0.4, 0.72)
	ring.mesh = cyl
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ring)
	ring.global_position = Vector3(world_pos.x, world_pos.y + 0.16, world_pos.z)
	ring.scale = Vector3(0.4, 1.0, 0.4)

	var tween: Tween = ring.create_tween()
	tween.set_parallel(true)
	tween.tween_property(ring, "scale", Vector3(max_radius, 1.0, max_radius), duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(mat, "albedo_color:a", 0.0, duration).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(ring.queue_free)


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
